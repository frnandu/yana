import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ndk/entities.dart';

import '../main.dart';
import '../utils/later_function.dart';
import '../utils/string_util.dart';

class MetadataProvider extends ChangeNotifier with LaterFunction {
  static MetadataProvider? _metadataProvider;

  static Future<MetadataProvider> getInstance() async {
    if (_metadataProvider == null) {
      _metadataProvider = MetadataProvider();
      _metadataProvider!.laterTimeMS = 500;
    }

    return _metadataProvider!;
  }

  void _laterCallback() {
    if (_needUpdateMetadatas.isNotEmpty) {
      _loadNeedingUpdateMetadatas();
    }
  }

  List<String> _needUpdateMetadatas = [];

  void update(String pubkey) {
    if (!_needUpdateMetadatas.contains(pubkey)) {
      _needUpdateMetadatas.add(pubkey);
    }
    later(_laterCallback, null);
  }

  /// Metadata already read from the cache DB or relays, so widgets can get
  /// it synchronously while building instead of querying the DB every build.
  /// LRU: least recently read entries are dropped past [_memCacheSize].
  final LinkedHashMap<String, Metadata> _memCache = LinkedHashMap();
  static const int _memCacheSize = 3000;

  /// Pubkeys whose DB lookup is in flight, so concurrent callers share it.
  final Map<String, Future<Metadata?>> _pendingLoads = {};

  Timer? _notifyTimer;

  /// Metadata for [pubKey] if it is already in memory; never touches the DB.
  Metadata? getCachedMetadata(String pubKey) {
    final metadata = _memCache.remove(pubKey);
    if (metadata != null) {
      _memCache[pubKey] = metadata;
    }
    return metadata;
  }

  /// Puts [metadata] in the memory cache and tells listeners, e.g. after
  /// the user edits their profile.
  void setCachedMetadata(Metadata metadata) {
    _putCache(metadata);
    _scheduleNotify();
  }

  void _putCache(Metadata metadata) {
    _memCache.remove(metadata.pubKey);
    _memCache[metadata.pubKey] = metadata;
    if (_memCache.length > _memCacheSize) {
      _memCache.remove(_memCache.keys.first);
    }
  }

  /// Many lookups finish within a few ms of each other while a feed page
  /// builds: notify once for all of them instead of once each.
  void _scheduleNotify() {
    _notifyTimer ??= Timer(const Duration(milliseconds: 50), () {
      _notifyTimer = null;
      notifyListeners();
    });
  }

  Future<Metadata?> getMetadata(String pubKey) {
    final cached = getCachedMetadata(pubKey);
    if (cached != null) {
      return SynchronousFuture(cached);
    }
    return _pendingLoads[pubKey] ??= _loadMetadata(pubKey)
        .whenComplete(() => _pendingLoads.remove(pubKey));
  }

  /// Reads the cached metadata of [pubKeys] in one query, for those not in
  /// memory yet; those not cached are fetched from relays later.
  ///
  /// One lookup per pubkey costs a query each, on the UI isolate: for a
  /// contact list of hundreds, seconds that delay everything else at start.
  Future<void> preload(Iterable<String> pubKeys) async {
    final missing = pubKeys
        .where((pubKey) =>
            !_memCache.containsKey(pubKey) &&
            !_pendingLoads.containsKey(pubKey))
        .toSet();
    if (missing.isEmpty) return;
    final events = await cacheManager
        .loadEvents(pubKeys: missing.toList(), kinds: [Metadata.kKind]);
    final now = Nip01Event.secondsSinceEpoch();
    final newest = <String, Nip01Event>{};
    for (final event in events) {
      final known = newest[event.pubKey];
      if (known == null || event.createdAt > known.createdAt) {
        newest[event.pubKey] = event;
      }
    }
    for (final event in newest.values) {
      if (_memCache.containsKey(event.pubKey)) continue;
      _putCache(Metadata.fromEvent(event)..refreshedTimestamp = now);
    }
    final notCached =
        missing.where((pubKey) => !newest.containsKey(pubKey)).toList();
    for (final pubKey in notCached) {
      if (!_needUpdateMetadatas.contains(pubKey)) {
        _needUpdateMetadatas.add(pubKey);
      }
    }
    if (notCached.isNotEmpty) later(_laterCallback, null);
    if (newest.isNotEmpty) _scheduleNotify();
  }

  Future<Metadata?> _loadMetadata(String pubKey) async {
    var metadata = await cacheManager.loadMetadata(pubKey);
    if (metadata != null) {
      _putCache(metadata);
      _scheduleNotify();
      return metadata;
    }
    if (!_needUpdateMetadatas.contains(pubKey)) {
      _needUpdateMetadatas.add(pubKey);
    }
    later(_laterCallback, null);
    return null;
  }

  static const NIP05_NEEDS_UPDATE_DURATION = const Duration(days: 7);

  Future<bool?> isNip05Valid(Metadata metadata) async {
    if (StringUtil.isNotBlank(metadata.nip05)) {
      Nip05 nip05 = await ndk.nip05.check(
        nip05: metadata.nip05!,
        pubkey: metadata.pubKey,
      );
      return nip05.valid;
    }
    return null;
  }

  bool loading = false;

  void _loadNeedingUpdateMetadatas() async {
    if (_needUpdateMetadatas.isEmpty || loading) {
      return;
    }
    {
      loading = true;
      // no relay set: gossip reads the profiles from their authors' outboxes
      List<Metadata> loaded = await ndk.metadata.loadMetadatas(
        _needUpdateMetadatas,
        null,
        onLoad: (metadata) {
          _needUpdateMetadatas.remove(metadata.pubKey);
          _putCache(metadata);
          _scheduleNotify();
        },
      );
      for (var metadata in loaded) {
        _putCache(metadata);
      }
      // for(String pubKey in _needUpdateMetadatas) {
      //   await cacheManager.saveMetadata(Metadata(pubKey: pubKey));
      // }
      _needUpdateMetadatas.clear();
      loading = false;

      if (loaded.isNotEmpty) {
        notifyListeners();
      }
    }
  }

  void clear() {
    _memCache.clear();
    cacheManager.removeAllMetadatas();
  }

  Future<void> updateLud16IfEmpty(String? lud16) async {
    if (loggedUserSigner != null && StringUtil.isNotBlank(lud16)) {
      Metadata? metadata = await metadataProvider.getMetadata(
        loggedUserSigner!.getPublicKey(),
      );
      if (metadata != null) {
        if (StringUtil.isNotBlank(lud16) &&
            StringUtil.isBlank(metadata.lud16)) {
          metadata.lud16 = lud16;
          // gossip publishes it to the outboxes of the user
          await ndk.metadata.broadcastMetadata(metadata);
          setCachedMetadata(metadata);
        }
      } else {
        metadata ??= Metadata(
          pubKey: loggedUserSigner!.getPublicKey(),
          lud16: lud16,
        );
        metadata = await ndk.metadata.broadcastMetadata(metadata);
        await cacheManager.saveMetadata(metadata);
        _putCache(metadata);
        notifyListeners();
      }
    }
  }
}
