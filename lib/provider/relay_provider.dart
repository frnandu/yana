import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ndk_core/config/bootstrap_relays.dart';
import 'package:ndk/domain_layer/entities/nip_51_list.dart';
import 'package:ndk_core/domain_layer/entities/read_write_marker.dart';
import 'package:ndk/domain_layer/entities/user_relay_list.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:ndk_core/shared/helpers/relay_helper.dart';

import '../main.dart';
import 'package:yana/nostr/relay_connections.dart';

class RelayProvider extends ChangeNotifier {
  static RelayProvider? _relayProvider;

  static RelayProvider getInstance() {
    _relayProvider ??= RelayProvider();
    return _relayProvider!;
  }

  List<StreamSubscription>? _watching;
  Timer? _notifyLater;

  /// Rebuilds the listeners when relays connect or disconnect, or are used for
  /// other people. Started on first use, once [ndk] is set up.
  void _watch() {
    _watching ??= [
      ndk.connectivity.relayConnectivityChanges.listen((_) => _changed()),
      relayUsage.changes.listen((_) => _changed()),
    ];
  }

  /// Connections change in bursts: one rebuild a second is enough.
  void _changed() {
    _notifyLater ??= Timer(const Duration(seconds: 1), () {
      _notifyLater = null;
      notifyListeners();
    });
  }

  /// "connected/in use": how many of the relays in use (see [usedRelays]) are
  /// connected now, for the menu.
  String relayCountStr() {
    final used = usedRelays();
    final connected =
        used.where((relay) => RelayConnections.isConnected(relay.key)).length;
    return "$connected/${used.length}";
  }

  /// The relays in use now: [feedRelays] and [otherRelays] together.
  List<MapEntry<String, Set<String>>> usedRelays() =>
      [...feedRelays(), ...otherRelays()];

  /// The relays the feed reads the people followed from, each with those it
  /// reads from it, most used first. They are the picks NDK saves.
  List<MapEntry<String, Set<String>>> feedRelays() {
    _watch();
    return _sorted(relayUsage.pubkeysByRelay(feed: true));
  }

  /// The relays in use that the feed does not use: those of other requests
  /// since the app started, with the people they were used for, and the other
  /// relays connected now.
  List<MapEntry<String, Set<String>>> otherRelays() {
    _watch();
    final feed = relayUsage.pubkeysByRelay(feed: true).keys.toSet();
    final byRelay = relayUsage.pubkeysByRelay(feed: false)
      ..removeWhere((url, _) => feed.contains(url));
    for (final url in RelayConnections.connectedUrls) {
      final cleaned = cleanRelayUrl(url) ?? url;
      if (!feed.contains(cleaned)) byRelay.putIfAbsent(cleaned, () => {});
    }
    return _sorted(byRelay);
  }

  List<MapEntry<String, Set<String>>> _sorted(
          Map<String, Set<String>> byRelay) =>
      byRelay.entries.toList()
        ..sort((a, b) {
        final byCount = b.value.length.compareTo(a.value.length);
        if (byCount != 0) return byCount;
        final connected = (RelayConnections.isConnected(b.key) ? 1 : 0)
            .compareTo(RelayConnections.isConnected(a.key) ? 1 : 0);
        return connected != 0 ? connected : a.key.compareTo(b.key);
      });

  int? getFeedRelayState(String url) {
    String? cleanedUrl = cleanRelayUrl(url);
    if (cleanedUrl == null) {
      return WebSocket.closed;
    }
    return RelayConnections.isConnecting(cleanedUrl)
        ? WebSocket.connecting
        : RelayConnections.isConnected(cleanedUrl)
            ? WebSocket.open
            : WebSocket.closed;
  }

  void onRelayStatusChange() {
    notifyListeners();
  }

  Future<void> addRelay(String relayAddr) async {
    ReadWriteMarker marker = ReadWriteMarker.readWrite;
    if (myOutboxRelaySet != null &&
        !myOutboxRelaySet!.urls.contains(relayAddr) &&
        myInboxRelaySet != null &&
        !myInboxRelaySet!.urls.contains(relayAddr)) {
      UserRelayList userRelayList = await ndk.userRelayLists
          .broadcastAddNip65Relay(
              relayUrl: relayAddr,
              marker: marker,
              broadcastRelays: myOutboxRelaySet!.urls);
      createMyRelaySets(userRelayList);
      await cacheManager.saveRelaySet(myOutboxRelaySet!);
      await cacheManager.saveRelaySet(myInboxRelaySet!);
      await RelayConnections.preconnect(userRelayList.urls);
      notifyListeners();
    }
  }

  Future<void> removeRelay(String url) async {
    UserRelayList? userRelayList = await ndk.userRelayLists
        .broadcastRemoveNip65Relay(
            relayUrl: url, broadcastRelays: myOutboxRelaySet!.urls);
    if (userRelayList != null) {
      createMyRelaySets(userRelayList);
      await cacheManager.saveRelaySet(myOutboxRelaySet!);
      await cacheManager.saveRelaySet(myInboxRelaySet!);
      await RelayConnections.preconnect(userRelayList.urls);
      notifyListeners();
    }
  }

  Future<void> updateMarker(String url, ReadWriteMarker marker) async {
    Set<String> relays = {};
    relays.addAll(DEFAULT_BOOTSTRAP_RELAYS);
    relays.addAll(myOutboxRelaySet!.urls);

    UserRelayList? userRelayList = await ndk.userRelayLists
        .broadcastUpdateNip65RelayMarker(
            relayUrl: url, marker: marker, broadcastRelays: relays);

    if (userRelayList != null) {
      createMyRelaySets(userRelayList);

      await cacheManager.saveRelaySet(myOutboxRelaySet!);
      await cacheManager.saveRelaySet(myInboxRelaySet!);
      notifyListeners();
    }
  }

//   UserRelayList? getUserRelayList(String publicKey) {
//     return cacheManager.loadUserRelayList(loggedUserSigner!.getPublicKey());
// //    userRelayList ??= await ndk.relays.getSingleUserRelayList(loggedUserSigner!.getPublicKey(), forceRefresh: true);
//   }

  List<String> getSearchRelays() {
    return searchRelays;
  }

  List<String>? relaysFromApi;
  Map<int, List<String>?> relaysFromApiByNip = {};

  Uri relaysApiUri =
      Uri.parse("https://api.nostr.watch/v1/online").replace(scheme: 'https');

  Future<bool> fetchRelaysFromApi() async {
    try {
      var response = await http.get(relaysApiUri);

      if (response.body != null) {
        final data =
            jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
        if (data != null) {
          relaysFromApi = data
              .map(
                (e) => e.toString(),
              )
              .toList();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print(e);
      }
    }
    return false;
  }

  Future<List<String>?> fetchRelaysFromApiByNip(int nip) async {
    try {
      Uri relaysApiUri = Uri.parse("https://api.nostr.watch/v1/nip/${nip}")
          .replace(scheme: 'https');
      var response = await http.get(relaysApiUri);

      if (response.body != null) {
        final data =
            jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
        if (data != null) {
          return data
              .map(
                (e) => e.toString(),
              )
              .toList();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print(e);
      }
    }
    return null;
  }

  Future<List<String>> findRelays(String text, {int? nip}) async {
    if (text.trim().isNotEmpty) {
      List<String>? relays;
      if (nip == null) {
        if (relaysFromApi == null) {
          await fetchRelaysFromApi();
        }
        relays = relaysFromApi;
      } else {
        relays = relaysFromApiByNip[nip];
        if (relays == null) {
          relaysFromApiByNip[nip] = await fetchRelaysFromApiByNip(nip);
        }
        relays = relaysFromApiByNip[nip];
      }
      Set<String> set = {};
      set.addAll(relays!);
      return set
          .where((element) =>
              text.length >= 3 &&
                  element
                      .replaceAll("wss://", "")
                      .replaceAll("ws://", "")
                      .contains(text) ||
              element
                  .replaceAll("wss://", "")
                  .replaceAll("ws://", "")
                  .startsWith(text) ||
              element.startsWith(text))
          .toList();
    }
    return [];
  }

// Relay genRelay(String relayAddr) {
//   var relayStatus = relayStatusMap[relayAddr];
//   if (relayStatus == null) {
//     relayStatus = RelayStatus(relayAddr);
//     relayStatusMap[relayAddr] = relayStatus;
//   }
//
//   return Relay(
//     relayAddr,
//     relayStatus,
//     access: WriteAccess.readWrite,
//   )..relayStatusCallback = onRelayStatusChange;
// }

// Future<void> setRelayListAndUpdate(
//     List<String> addrs, String? privKey) async {
//   relayStatusMap.clear();
//
//   relayAddrs.clear();
//   relayAddrs.addAll(addrs);
//   _updateRelayToData(upload: false);
//
//   if (StringUtil.isNotBlank(privKey)) {
//     if (nostr != null) {
//       nostr!.close();
//     }
//     nostr = Nostr(privateKey: privKey);
//
//     // reconnect all client
//     for (var relayAddr in relayAddrs) {
//       var custRelay = genRelay(relayAddr);
//       try {
//         await nostr!.addRelay(custRelay, autoSubscribe: true);
//       } catch (e) {
//         log("relay $relayAddr add to pool error ${e.toString()}");
//       }
//     }
//   }
// }
}
