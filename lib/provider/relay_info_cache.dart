import 'package:flutter/foundation.dart';
import 'package:ndk_core/domain_layer/entities/relay_info.dart';
import 'package:ndk_core/shared/helpers/relay_helper.dart';

import '../main.dart';

/// Synchronous view over NDK's on-demand NIP-11 relay info.
///
/// NDK fetches relay info lazily and only exposes it as a Future
/// ([Ndk.relays.getRelayInfo], which caches per relay). Widgets call [get]
/// during build: it returns what is known so far and starts a fetch, notifying
/// listeners once the info arrives.
class RelayInfoCache extends ChangeNotifier {
  final Map<String, RelayInfo> _infos = {};
  final Set<String> _loading = {};

  /// Relays that had no info, so a rebuild does not refetch them every frame.
  final Map<String, DateTime> _missingSince = {};
  static const Duration _retryMissingAfter = Duration(minutes: 10);

  static String _key(String url) => cleanRelayUrl(url) ?? url;

  /// Known info for [url], or null while it loads (or if the relay has none).
  /// Cached info for [url], without fetching it when missing.
  RelayInfo? peek(String url) => _infos[_key(url)];

  RelayInfo? get(String url) {
    final key = _key(url);
    final info = _infos[key];
    if (info == null) {
      final missingSince = _missingSince[key];
      if (missingSince == null ||
          DateTime.now().difference(missingSince) > _retryMissingAfter) {
        fetch(key);
      }
    }
    return info;
  }

  /// Fetches the info for [url], completing with null if the relay has none.
  Future<RelayInfo?> fetch(String url) async {
    final key = _key(url);
    final known = _infos[key];
    if (known != null) return known;
    if (!_loading.add(key)) return ndk.relays.getRelayInfo(key);
    try {
      final info = await ndk.relays.getRelayInfo(key);
      if (info != null) {
        _infos[key] = info;
        _missingSince.remove(key);
        notifyListeners();
      } else {
        _missingSince[key] = DateTime.now();
      }
      return info;
    } catch (_) {
      _missingSince[key] = DateTime.now();
      return null;
    } finally {
      _loading.remove(key);
    }
  }

  void clear() {
    _infos.clear();
    _missingSince.clear();
  }
}
