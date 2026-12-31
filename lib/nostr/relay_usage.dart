import 'dart:async';

import 'package:ndk/domain_layer/usecases/gossip/gossip_request_routing_policy.dart';
import 'package:ndk/ndk.dart';
import 'package:ndk_core/config/request_defaults.dart';
import 'package:ndk_core/domain_layer/entities/request_pipeline/request_descriptor.dart';
import 'package:ndk_core/domain_layer/entities/request_pipeline/execution_plan.dart';
import 'package:ndk_core/domain_layer/entities/request_pipeline/planning.dart';
import 'package:ndk_core/domain_layer/usecases/request_pipeline/routing_policy.dart';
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
/// for them, and like the picks they are forgotten after [maxAge].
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

  final Map<String, _Use> _relaysOf = {};
  final StreamController<void> _changes = StreamController.broadcast();

  RelayUsage(RequestRoutingPolicy routing,
      {this.coverage, this.maxAge = const Duration(hours: 1)})
      : _routing = routing;

  /// Forgets the relays picked for each person, so that requests from now on
  /// pick them anew, by the current [coverage].
  ///
  /// The precomputed strategy already picks anew for a higher coverage, but
  /// keeps a pick made for a higher one when it is lowered. Requests made so
  /// far keep their relays.
  void recalculate() {
    final routing = _routing;
    if (routing is GossipRequestRoutingPolicy) {
      final strategy = routing.strategy;
      _routing = GossipRequestRoutingPolicy(
        context: routing.context,
        // ignore: experimental_member_use
        strategy: strategy is PrecomputedStrategy
            // ignore: experimental_member_use
            ? PrecomputedStrategy(
                maxAge: strategy.maxAge, maxEntries: strategy.maxEntries)
            : strategy,
        maxRelays: routing.maxRelays,
        lookupTimeout: routing.lookupTimeout,
      );
    }
    _relaysOf.clear();
    _changes.add(null);
  }

  /// Fires after a plan changed whom relays are used for.
  Stream<void> get changes => _changes.stream;

  @override
  Stream<PlanningOutput> route(Stream<PlanningInput> inputs) =>
      _routing.route(inputs.map(_withCoverage)).map((output) {
        if (output is PlanProduced) _record(output.plan);
        return output;
      });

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
    final now = DateTime.now();
    // a follow-up plan replaces relays that failed: it adds to the relays of
    // the request instead of standing for all of them
    final replacing = plan.followUpTo != null;
    relaysOf.forEach((pubkey, relays) {
      final known = _relaysOf[pubkey];
      _relaysOf[pubkey] = _Use(
        replacing && known != null ? {...known.relays, ...relays} : relays,
        now,
      );
    });
    _changes.add(null);
  }

  /// The people each relay is used for, by normalized relay url.
  Map<String, Set<String>> pubkeysByRelay() {
    final now = DateTime.now();
    _relaysOf.removeWhere((_, use) => now.difference(use.at) > maxAge);
    final byRelay = <String, Set<String>>{};
    _relaysOf.forEach((pubkey, use) {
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
