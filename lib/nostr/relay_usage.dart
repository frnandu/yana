import 'dart:async';
import 'dart:collection';

import 'package:ndk/domain_layer/usecases/gossip/gossip_request_routing_policy.dart';
import 'package:ndk/ndk.dart';
import 'package:ndk_core/config/request_defaults.dart';
import 'package:ndk_core/shared/helpers/relay_helper.dart';

/// Which relays gossip reads which people from, and from how many.
///
/// Wraps the request routing of gossip and looks at the plans it makes: each
/// relay a plan sends a filter to is asked for the authors (and the `#p`
/// pubkeys) of that filter. Routing itself is left to the wrapped policy,
/// except for [coverage].
///
/// The picks of the precomputed strategy are not public, so they are rebuilt
/// here from the plans: a person's relays are the ones of the latest request
/// for them, and like the picks they are forgotten after [maxAge]. After a
/// restart they are known again as soon as requests are planned.
///
/// The feed (requests named `feed…`) is kept apart from other requests: its
/// relays are the picks for the people followed, which NDK saves and starts
/// with after a restart. Other requests, for profiles, threads or reactions,
/// add relays only for as long as the app runs.
class RelayUsage extends RequestRoutingPolicy {
  /// the routing that decides
  RequestRoutingPolicy _routing;

  /// From how many relays to read each person, for requests that leave it to
  /// the default. Null keeps NDK's default.
  ///
  /// NDK has no setting for all requests, only `desiredCoverage` per request,
  /// so it is put into the requests here, on their way to the routing.
  int? coverage;

  /// how long a person is counted for a relay after the last request
  final Duration maxAge;

  final Map<String, _Use> _feedRelaysOf = {};
  final Map<String, _Use> _otherRelaysOf = {};

  /// ids of the latest feed requests, to tell their plans from the others
  final LinkedHashSet<String> _feedRequests = LinkedHashSet();
  static const _maxFeedRequests = 200;
  final StreamController<void> _changes = StreamController.broadcast();

  /// Wraps [routing], reading each person from [coverage] relays.
  RelayUsage(RequestRoutingPolicy routing,
      {this.coverage, this.maxAge = const Duration(days: 1)})
      : _routing = routing;

  /// The names under which [PrecomputedStrategy] saves its picks in the cache,
  /// one relay set per direction, with no owner. Not public in NDK.
  static const _savedPicks = ['gossip-picks-outbox', 'gossip-picks-inbox'];

  /// Forgets the relays picked for each person, so that requests from now on
  /// pick them anew, by the current [coverage].
  ///
  /// The precomputed strategy already picks anew for a higher coverage, but
  /// keeps a pick made for a higher one when it is lowered. Requests made so
  /// far keep their relays.
  ///
  /// The saved picks are removed from [cache] first: a new strategy starts
  /// with them otherwise.
  Future<void> recalculate(CacheManager cache) async {
    final routing = _routing;
    if (routing is GossipRequestRoutingPolicy) {
      final strategy = routing.strategy;
      // ignore: experimental_member_use
      if (strategy is PrecomputedStrategy && strategy.isPersistent) {
        for (final name in _savedPicks) {
          await cache.removeRelaySet(name, '');
        }
      }
      _routing = GossipRequestRoutingPolicy(
        context: routing.context,
        // ignore: experimental_member_use
        strategy: strategy is PrecomputedStrategy
            // ignore: experimental_member_use
            ? PrecomputedStrategy(
                maxAge: strategy.maxAge,
                maxEntries: strategy.maxEntries,
                isPersistent: strategy.isPersistent)
            : strategy,
        maxRelays: routing.maxRelays,
        lookupTimeout: routing.lookupTimeout,
      );
    }
    _feedRelaysOf.clear();
    _otherRelaysOf.clear();
    _changes.add(null);
  }

  /// Fires after a plan changed whom relays are used for.
  Stream<void> get changes => _changes.stream;

  @override
  Stream<PlanningOutput> route(Stream<PlanningInput> inputs) =>
      _routing.route(inputs.map((input) {
        _noteFeed(input.request);
        return _withCoverage(input);
      })).map((output) {
        if (output is PlanProduced) _record(output.plan);
        return output;
      });

  void _noteFeed(RequestDescriptor request) {
    if (!(request.name?.startsWith('feed') ?? false)) return;
    _feedRequests
      ..remove(request.requestId)
      ..add(request.requestId);
    if (_feedRequests.length > _maxFeedRequests) {
      _feedRequests.remove(_feedRequests.first);
    }
  }

  /// [input] with [coverage] in its request, unless the request asks for a
  /// coverage of its own (NDK asks for 1 for some lookups).
  PlanningInput _withCoverage(PlanningInput input) {
    final coverage = this.coverage;
    final request = input.request;
    if (coverage == null ||
        request.desiredCoverage != RequestDefaults.DEFAULT_BEST_RELAYS_MIN_COUNT ||
        coverage == request.desiredCoverage) {
      return input;
    }
    final covered = RequestDescriptor(
      requestId: request.requestId,
      name: request.name,
      kind: request.kind,
      filters: request.filters,
      explicitRelays: request.explicitRelays,
      hintedRelays: request.hintedRelays,
      relaySet: request.relaySet,
      cacheRead: request.cacheRead,
      cacheWrite: request.cacheWrite,
      closeOnEOSE: request.closeOnEOSE,
      timeoutDuration: request.timeoutDuration,
      desiredCoverage: coverage,
      auth: request.auth,
    );
    return switch (input) {
      InitialPlanningInput() => InitialPlanningInput(
          request: covered, cache: input.cache, trace: input.trace),
      ReplanPlanningInput() => ReplanPlanningInput(
          request: covered, replan: input.replan, trace: input.trace),
    };
  }

  void _record(ExecutionPlan plan) {
    final relaysOf = <String, Set<String>>{};
    for (final subrequest in plan.subrequests) {
      final url = cleanRelayUrl(subrequest.targetRelay);
      if (url == null) continue;
      for (final filter in subrequest.filters) {
        for (final pubkey in [...?filter.authors, ...?filter.pTags]) {
          relaysOf.putIfAbsent(pubkey, () => {}).add(url);
        }
      }
    }
    if (relaysOf.isEmpty) return;
    final uses = _feedRequests.contains(plan.requestId)
        ? _feedRelaysOf
        : _otherRelaysOf;
    final now = DateTime.now();
    // a follow-up plan replaces a relay that failed: it adds to the relays of
    // the request instead of standing for all of them, and the failed relay is
    // dropped, as NDK drops it from its picks
    final followUp = plan.followUpTo;
    final failed =
        followUp?.relayUrl == null ? null : cleanRelayUrl(followUp!.relayUrl!);
    relaysOf.forEach((pubkey, relays) {
      final known = uses[pubkey];
      final kept = followUp != null && known != null
          ? known.relays.where((url) => url != failed)
          : const <String>[];
      uses[pubkey] = _Use({...kept, ...relays}, now);
    });
    _changes.add(null);
  }

  /// The people each relay is used for, by normalized relay url: by the feed
  /// with [feed], by the other requests without.
  Map<String, Set<String>> pubkeysByRelay({required bool feed}) {
    final uses = feed ? _feedRelaysOf : _otherRelaysOf;
    final now = DateTime.now();
    uses.removeWhere((_, use) => now.difference(use.at) > maxAge);
    final byRelay = <String, Set<String>>{};
    uses.forEach((pubkey, use) {
      for (final url in use.relays) {
        byRelay.putIfAbsent(url, () => {}).add(pubkey);
      }
    });
    return byRelay;
  }
}

class _Use {
  final Set<String> relays;
  final DateTime at;

  _Use(this.relays, this.at);
}
