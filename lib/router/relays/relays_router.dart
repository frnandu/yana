import 'package:ndk_core/domain_layer/entities/read_write_marker.dart';
import 'package:ndk_core/domain_layer/entities/relay.dart';
import 'package:ndk/domain_layer/entities/user_relay_list.dart';
import 'package:ndk_core/shared/helpers/relay_helper.dart';
import 'package:ndk_core/shared/nips/nip01/helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:yana/utils/when_stop_function.dart';

import '../../i18n/i18n.dart';
import '../../main.dart';
import '../../provider/relay_provider.dart';
import 'package:go_router/go_router.dart';

import '../../ui/confirm_dialog.dart';
import '../../ui/cust_state.dart';
import '../../utils/base.dart';
import '../../utils/router_path.dart';
import '../user/search_relay_component.dart';
import 'relays_item_component.dart';
import '../user/followed_router.dart';
import 'package:yana/nostr/relay_connections.dart';

class RelaysRouter extends StatefulWidget {
  const RelaysRouter({super.key});

  @override
  State<StatefulWidget> createState() {
    return _RelaysRouter();
  }
}

class _RelaysRouter extends CustState<RelaysRouter> with WhenStopFunction {
  TextEditingController controller = TextEditingController();
  UserRelayList? userRelayList;
  List<String> searchResults = [];
  ItemScrollController itemScrollController = ItemScrollController();
  bool disposed = false;

  @override
  void initState() {
    controller.addListener(() {
      onEditingComplete();
    });
    loadRelayInfos();
  }

  loadRelayInfos() async {
    // Set<String> set = {};
    // set.addAll(myInboxRelaySet!.urls);
    // set.addAll(myOutboxRelaySet!.urls);

    userRelayList =
        await cacheManager.loadUserRelayList(loggedUserSigner!.getPublicKey());
    userRelayList ??= await ndk.userRelayLists.getSingleUserRelayList(
        loggedUserSigner!.getPublicKey(),
        forceRefresh: true);
    userRelayList ??= UserRelayList(
        pubKey: loggedUserSigner!.getPublicKey(),
        relays: {
          for (String url in ndk.config.bootstrapRelays)
            url: ReadWriteMarker.readWrite
        },
        createdAt: Helpers.now,
        refreshedTimestamp: Helpers.now);
    await Future.wait(userRelayList!.urls
        .map((url) => ndk.relays.getRelayInfo(cleanRelayUrl(url)!)));

    /// TODO check if widget is not disposed already...

    if (!disposed) {
      setState(() {
        print("loaded relay infos");
      });
    }
  }

  @override
  Widget doBuild(BuildContext context) {
    var s = I18n.of(context);
    var _relayProvider = Provider.of<RelayProvider>(context);
    var themeData = Theme.of(context);
    var titleFontSize = themeData.textTheme.bodyLarge!.fontSize;

    return Scaffold(
      appBar: AppBar(
        leading: GestureDetector(
          onTap: () {
            context.go(RouterPath.INDEX);
          },
          child: Icon(
            Icons.arrow_back_ios,
            color: themeData.appBarTheme.titleTextStyle!.color,
          ),
        ),
        title: Text(
          s.Relays,
          style: TextStyle(
            fontSize: titleFontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(children: [
        Expanded(
          child: Container(
              margin: const EdgeInsets.only(
                top: Base.BASE_PADDING,
              ),
              child: RefreshIndicator(
                  onRefresh: () async {
                    UserRelayList? oldRelayList = await cacheManager
                        .loadUserRelayList(loggedUserSigner!.getPublicKey());
                    UserRelayList? userRelayList = await ndk.userRelayLists
                        .getSingleUserRelayList(
                            loggedUserSigner!.getPublicKey(),
                            forceRefresh: true);
                    if (userRelayList != null &&
                        (oldRelayList == null ||
                            oldRelayList.createdAt < userRelayList.createdAt)) {
                      createMyRelaySets(userRelayList);
                    }
                    await loadRelayInfos();
                    // try {
                    //   await Future.wait(userRelayList!.urls.map((url) =>ndk.relays.webSockets[url]!,).map((webSocket) => webSocket.disconnect("reconnect")).toList());
                    // } catch (e) {
                    //   print(e);
                    // }

                    await RelayConnections.reconnect(userRelayList!.urls);

                    // await ndk.relays.reconnectRelays(userRelayList!.urls);
                    setState(() {});
                  },
                  child: userRelayList == null
                      ? Container()
                      : ListView(
                          children: [
                            ..._myRelays(context),
                            ..._usedRelays(context),
                          ],
                        ))),
        ),
        // loggedUserSigner!.canSign()
        //     ? TextField(
        //         controller: controller,
        //         decoration: InputDecoration(
        //           prefixIcon: const Icon(Icons.lan),
        //           hintText: s.Input_relay_address,
        //           suffixIcon: IconButton(
        //             icon: const Icon(Icons.add),
        //             onPressed: () {
        //               addRelay(controller.text);
        //             }
        //           ),
        //         ),
        //       )
        //     : Container(),
      ]),
    );
  }

  Widget _sectionTitle(BuildContext context, String title, String subtitle) {
    var themeData = Theme.of(context);
    return Container(
      padding: const EdgeInsets.only(
        left: Base.BASE_PADDING,
        right: Base.BASE_PADDING,
        top: Base.BASE_PADDING,
        bottom: Base.BASE_PADDING_HALF,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  color: themeData.colorScheme.primary,
                  fontWeight: FontWeight.bold)),
          Text(subtitle,
              style: TextStyle(
                  color: themeData.disabledColor,
                  fontSize: themeData.textTheme.labelSmall!.fontSize)),
        ],
      ),
    );
  }

  /// The relays of the NIP-65 list of the logged in user, with their read and
  /// write markers, and the field to add one.
  List<Widget> _myRelays(BuildContext context) {
    return [
      _sectionTitle(context, "My relays",
          "Your relay list: where you read (inbox) and publish (outbox)"),
      for (final MapEntry(key: url, value: marker)
          in userRelayList!.relays.entries)
        RelaysItemComponent(
          url: url,
          relay: RelayConnections.of(url),
          marker: marker,
          showConnection: true,
          showStats: true,
          onRemove: () async {
            await loadRelayInfos();
          },
        ),
      if (loggedUserSigner!.canSign()) ...[
        TextField(
          controller: controller,
          onEditingComplete: onEditingComplete,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.lan),
            hintText: "start typing relay name or URL",
            suffixIcon: cleanRelayUrl(controller.text) != null
                ? IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      addRelay(controller.text);
                    },
                  )
                : null,
          ),
        ),
        if (searchResults.isNotEmpty)
          SizedBox(
              height: 300,
              child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  shrinkWrap: true,
                  itemBuilder: (context, index) {
                    return SearchRelayItemComponent(
                      url: searchResults[index],
                      width: 400,
                      onTap: (url) {
                        addRelay(url);
                      },
                    );
                  },
                  itemCount: searchResults.length)),
      ],
    ];
  }

  /// The relays the feed reads the people followed from, then the other relays
  /// in use, each with how many people it is used for.
  List<Widget> _usedRelays(BuildContext context) {
    final feed = relayProvider.feedRelays();
    final other = relayProvider.otherRelays();
    return [
      _sectionTitle(
          context,
          "Feed (saved) ${_connectedOf(feed)}/${feed.length}",
          "Picked by the outbox model to read the people you follow. Saved, "
              "and used again after a restart"),
      for (final MapEntry(key: url, value: pubkeys) in feed)
        _usedRelay(context, url, pubkeys),
      _sectionTitle(
          context,
          "Other requests this session ${_connectedOf(other)}/${other.length}",
          "Profiles, threads, reactions and other relays connected since the "
              "app started. Not saved"),
      for (final MapEntry(key: url, value: pubkeys) in other)
        _usedRelay(context, url, pubkeys),
    ];
  }

  int _connectedOf(List<MapEntry<String, Set<String>>> relays) =>
      relays.where((e) => RelayConnections.isConnected(e.key)).length;

  Widget _usedRelay(BuildContext context, String url, Set<String> pubkeys) {
    var themeData = Theme.of(context);
    return RelaysItemComponent(
      url: url,
      relay: RelayConnections.of(url),
      showConnection: true,
      showStats: true,
      trailing: pubkeys.isEmpty
          ? null
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                context.push(RouterPath.FOLLOWED,
                    extra: FollowedRouterArgs(
                        pubkeys: pubkeys.toList(),
                        title:
                            "${pubkeys.length} ${pubkeys.length == 1 ? "person" : "people"} on ${url.replaceAll("wss://", "")}"));
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: Base.BASE_PADDING_HALF, vertical: 4),
                margin: const EdgeInsets.only(right: Base.BASE_PADDING_HALF),
                decoration: BoxDecoration(
                  color: themeData.colorScheme.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.people_outline,
                      size: 16, color: themeData.colorScheme.primary),
                  const SizedBox(width: 4),
                  Text("${pubkeys.length}",
                      style: TextStyle(
                          color: themeData.colorScheme.primary,
                          fontWeight: FontWeight.bold)),
                ]),
              ),
            ),
    );
  }

  void onEditingComplete() async {
    // itemScrollController.jumpTo(index: userRelayList!.relays.length-1);
    List<String> result = await relayProvider.findRelays(controller.text);
    for (var url in result) {
      if (relayInfoCache.get(url) == null) {
        relayInfoCache.fetch(url).then((value) {
          if (!disposed) {
            setState(() {});
          }
        });
      }
    }

    setState(() {
      searchResults = result;
    });
  }

  @override
  void dispose() {
    super.dispose();
    disposed = true;
  }

  // Future<void> add(String url) async {
  //   String? cleanUrl = cleanRelayUrl(url);
  //   if (cleanUrl==null) {
  //     EasyLoading.showError("Invalid address wss://<host>:<port> or ws://<host>:<port>", dismissOnTap: true, duration: const Duration(seconds: 5));
  //     return;
  //   }
  //   if (relaySet!.relays.contains(cleanUrl)) {
  //     EasyLoading.showError("Relay already on list", dismissOnTap: true, duration: const Duration(seconds: 5));
  //     return;
  //   }
  //   bool? result = await ConfirmDialog.show(context, "Confirm add ${url} to list");
  //   if (result != null && result) {
  //     EasyLoading.show(status: 'Broadcasting relay list...', maskType: EasyLoadingMaskType.black, dismissOnTap: true);
  //     relaySet = await ndk.relays.broadcastAddNip51Relay(url, relaySet!.name, myOutboxRelaySet!.urls, loggedUserSigner!);
  //     if (relaySet!.name == "search") {
  //       searchRelays = relaySet!.relays;
  //     } else if (relaySet!.name == "blocked") {
  //      ndk.relays.blockedRelays = relaySet!.relays;
  //     }
  //     relayProvider.notifyListeners();
  //     EasyLoading.dismiss();
  //     setState(() {
  //       controller.text="";
  //     });
  //   }
  // }

  Future<void> addRelay(String url) async {
    String? cleanUrl = cleanRelayUrl(url);
    if (cleanUrl == null) {
      EasyLoading.showError(
        "Invalid address wss://<host>:<port> or ws://<host>:<port>",
        dismissOnTap: true,
        duration: const Duration(seconds: 5),
        maskType: EasyLoadingMaskType.black,
      );
      return;
    }
    if (userRelayList!.relays.keys!
        .any((element) => cleanRelayUrl(element) == cleanUrl)) {
      EasyLoading.showError("Relay already on list",
          maskType: EasyLoadingMaskType.black,
          dismissOnTap: true,
          duration: const Duration(seconds: 5));
      return;
    }
    url = cleanUrl;
    // if (StringUtil.isBlank(url)) {
    //   EasyLoading.showError(I18n.of(context).Address_can_t_be_null, dismissOnTap: true);
    //   return;
    // }
    bool? result =
        await ConfirmDialog.show(context, "Confirm add ${url} to list");
    if (result != null && result) {
      bool finished = false;
      Future.delayed(const Duration(seconds: 1), () {
        if (!finished) {
          EasyLoading.showInfo("Refreshing relay list before adding...",
              maskType: EasyLoadingMaskType.black,
              dismissOnTap: true,
              duration: const Duration(seconds: 5));
        }
      });
      await relayProvider.addRelay(url);
      await loadRelayInfos();
      finished = true;
      EasyLoading.dismiss();
      controller.clear();
      FocusScope.of(context).unfocus();
      setState(() {});
    }
  }

  @override
  Future<void> onReady(BuildContext context) async {}
}
