import 'dart:async';

import 'package:ndk/ndk.dart';
import 'package:ndk_core/domain_layer/entities/connection_source.dart';
import 'package:ndk_core/domain_layer/entities/relay_connectivity.dart';
import 'package:ndk_core/shared/helpers/relay_helper.dart';

import '../main.dart';

/// Relay connection state across the engine and the request and broadcast
/// pipelines of [ndk].
///
/// With the pipelines on, [Ndk.relays] holds few connections: the pipelines
/// open their own when a request or broadcast needs them, and only
/// [Ndk.connectivity] lists those. Read connection state here, not from
/// [Ndk.relays].
class RelayConnections {
  RelayConnections._();

  static Map<String, RelayConnectivity>? _byUrl;
  static StreamSubscription<List<RelayConnectivity>>? _changes;

  /// Whether requests and broadcasts open the connections they need
  /// themselves, so relays need not be connected ahead of them.
  static bool get pipelinesOn =>
      ndk.config.useRequestPipeline && ndk.config.useBroadcastPipeline;

  /// One connection per relay url, connected ones preferred. Rebuilt after a
  /// connection opens or goes away, so lookups stay cheap enough for builds.
  static Map<String, RelayConnectivity> get _connections {
    _changes ??= ndk.connectivity.relayConnectivityChanges
        .listen((_) => _byUrl = null);
    return _byUrl ??= _index(ndk.connectivity.connections);
  }

  static Map<String, RelayConnectivity> _index(
      List<RelayConnectivity> connections) {
    final byUrl = <String, RelayConnectivity>{};
    for (final connection in connections) {
      final known = byUrl[connection.url];
      if (known == null || (!known.isConnected && connection.isConnected)) {
        byUrl[connection.url] = connection;
      }
    }
    return byUrl;
  }

  /// The connection to [url], if there is or was one.
  static RelayConnectivity? of(String url) {
    final connections = _connections;
    return connections[url] ?? connections[cleanRelayUrl(url) ?? url];
  }

  static bool isConnected(String url) => of(url)?.isConnected ?? false;

  static bool isConnecting(String url) =>
      of(url)?.relayTransport?.isConnecting() ?? false;

  /// The urls of the relays connected now.
  static Set<String> get connectedUrls => {
        for (final connection in _connections.values)
          if (connection.isConnected) connection.url,
      };

  /// Connects [urls] ahead of requests and broadcasts. Only the engine needs
  /// this: with the pipelines it would open a second, unused connection to
  /// each relay.
  static Future<void> preconnect(Iterable<String> urls) async {
    if (pipelinesOn) return;
    await ndk.relays.reconnectRelays(urls);
  }

  /// Reconnects dropped connections, for a refresh by the user. With the
  /// pipelines these are their own connections, not those to [urls].
  static Future<void> reconnect(Iterable<String> urls) async {
    if (pipelinesOn) return ndk.connectivity.tryReconnect();
    await ndk.relays.reconnectRelays(urls);
  }

  /// Like [preconnect], for one relay. Whether it is connected.
  static Future<bool> preconnectOne(
    String url, {
    required ConnectionSource connectionSource,
  }) async {
    if (pipelinesOn) return isConnected(url);
    return ndk.relays.reconnectRelay(url, connectionSource: connectionSource);
  }
}
