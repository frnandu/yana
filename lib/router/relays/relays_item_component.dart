import 'package:provider/provider.dart';
import 'package:yana/provider/relay_info_cache.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:ndk_core/domain_layer/entities/read_write_marker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:ndk_core/domain_layer/entities/relay.dart';
import 'package:ndk_core/domain_layer/entities/relay_connectivity.dart';
import 'package:go_router/go_router.dart';
import 'package:yana/main.dart';
import 'package:yana/utils/router_path.dart';

import '../../ui/confirm_dialog.dart';
import '../../utils/base.dart';
import '../../utils/hash_util.dart';
import '../../utils/store_util.dart';
import '../../utils/string_util.dart';
import 'package:yana/nostr/relay_connections.dart';

class RelaysItemComponent extends StatelessWidget {
  RelayConnectivity? relay;
  String url;
  bool showConnection;
  bool showStats;
  ReadWriteMarker? marker;
  PopupMenuButton? popupMenuButton;

  /// shown at the end of the row, before the buttons
  Widget? trailing;

  Function(String)? onAdd;
  Function? onRemove;

  RelaysItemComponent(
      {super.key,
      required this.url,
      this.relay,
      this.marker,
      required this.showConnection,
      required this.showStats,
      this.onAdd,
      this.popupMenuButton,
      this.trailing,
      this.onRemove});

  @override
  Widget build(BuildContext context) {
    var themeData = Theme.of(context);
    var cardColor = themeData.cardColor;
    Color? borderLeftColor;
    if (showConnection) {
      // no connection yet is shown as not connected: the pipelines connect
      // to a relay only once a request or broadcast needs it
      borderLeftColor = Colors.red;
      if (RelayConnections.isConnected(url)) {
        borderLeftColor = Colors.green;
      } else if (RelayConnections.isConnecting(url)) {
        borderLeftColor = Colors.yellow;
      }
    }

    Widget imageWidget;

    String iconUrl;

    if (url.startsWith("wss://relay.damus.io")) {
      iconUrl = "https://damus.io/img/logo.png";
    } else if (url.startsWith("wss://relay.snort.social")) {
      iconUrl = "https://snort.social/favicon.ico";
    } else {
      var relayInfo = context.watch<RelayInfoCache>().get(url);
      iconUrl = StringUtil.isNotBlank(relayInfo?.icon)
          ? relayInfo!.icon!
          : StringUtil.robohash(HashUtil.md5(url));
    }

    imageWidget = Container(
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          // color: themeData.cardColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: CachedNetworkImage(
          imageUrl: iconUrl,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          placeholder: (context, url) => const CircularProgressIndicator(
            strokeWidth: 2,
          ),
          errorWidget: (context, url, error) => CachedNetworkImage(
              imageUrl: StringUtil.robohash(HashUtil.md5(url))),
          cacheManager: localCacheManager,
        ));

    Widget rightButton1 = Container();
    if (loggedUserSigner!.canSign()) {
      if (popupMenuButton != null) {
        rightButton1 = popupMenuButton!;
      } else if (onAdd != null) {
        rightButton1 = GestureDetector(
            onTap: () async {
              onAdd!(url);
            },
            child: Container(
              padding: const EdgeInsets.only(
                right: Base.BASE_PADDING_HALF,
              ),
              child: Icon(
                Icons.add,
                color: themeData.disabledColor,
              ),
            ));
      }
    }

    return GestureDetector(
        onTap: () {
          context.push(RouterPath.RELAY_INFO, extra: url);
        },
        child: Container(
          margin: const EdgeInsets.only(
            bottom: Base.BASE_PADDING_HALF,
            left: Base.BASE_PADDING_HALF,
            right: Base.BASE_PADDING_HALF,
          ),
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              borderLeftColor != null
                  ? Container(
                      padding: const EdgeInsets.only(
                        left: Base.BASE_PADDING_HALF / 2,
                        right: Base.BASE_PADDING_HALF / 2,
                      ),
                      color: borderLeftColor,
                      height: 50,
                      child: const Icon(
                        Icons.lan,
                      ),
                    )
                  : Container(),
              Expanded(
                  child: Row(
                children: [
                  Container(
                      padding: const EdgeInsets.only(
                        left: Base.BASE_PADDING,
                        top: Base.BASE_PADDING_HALF,
                        bottom: Base.BASE_PADDING_HALF,
                        right: Base.BASE_PADDING_HALF,
                      ),
                      child: imageWidget),
                  // takes the room left, so long urls are cut short with an
                  // ellipsis instead of overflowing the row
                  Expanded(
                      child: Container(
                      padding: const EdgeInsets.only(
                        left: Base.BASE_PADDING_HALF,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 2),
                            child: Text(
                                url
                                    .replaceAll("wss://", "")
                                    .replaceAll("ws://", ""),
                                style: themeData.textTheme.titleLarge,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis),
                          ),
                          relay != null && showStats
                              ? FittedBox(
                                  // the stats shrink on narrow rows
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.only(
                                          right: Base.BASE_PADDING_HALF),
                                      child: RelaysItemNumComponent(
                                          iconData: Icons.mail,
                                          textColor: themeData.disabledColor,
                                          iconColor: themeData.disabledColor,
                                          num:
                                              "${relay!.stats.getTotalEventsRead()}"),
                                    ),
                                    Container(
                                        margin: const EdgeInsets.only(
                                            right: Base.BASE_PADDING_HALF),
                                        child: RelaysItemNumComponent(
                                          iconColor: Colors.lightGreen,
                                          textColor: Colors.lightGreen,
                                          iconData: Icons.lan_outlined,
                                          num: "${relay!.stats.activeRequests}",
                                        )),
                                    Container(
                                        margin: const EdgeInsets.only(
                                            right: Base.BASE_PADDING_HALF),
                                        child: RelaysItemNumComponent(
                                          iconColor:
                                              relay!.stats.connectionErrors > 0
                                                  ? Colors.red
                                                  : themeData.disabledColor,
                                          textColor:
                                              relay!.stats.connectionErrors > 0
                                                  ? Colors.red
                                                  : themeData.disabledColor,
                                          iconData: Icons.error_outline,
                                          num:
                                              "${relay!.stats.connectionErrors}",
                                        )),
                                    Container(
                                        margin: const EdgeInsets.only(
                                            right: Base.BASE_PADDING_HALF),
                                        child: RelaysItemNumComponent(
                                          iconColor: themeData.disabledColor,
                                          textColor: themeData.disabledColor,
                                          iconData: Icons.network_check,
                                          num: StoreUtil.bytesToShowStr(
                                              relay!.stats.getTotalBytesRead()),
                                        )),
                                  ],
                                ))
                              : Container(),
                        ],
                      )))
                ],
              )),
              ?trailing,
              loggedUserSigner!.canSign() && marker != null
                  ? GestureDetector(
                      onTap: () async {
                        bool canSwitch = marker!.isWrite;
                        bool? result = await ConfirmDialog.show(
                            context,
                            canSwitch
                                ? "Broadcast setting relay to ${marker!.isRead ? "NOT " : ""}read?"
                                : "Relay must either read or write!",
                            onlyCancel: !canSwitch);

                        if (result != null && result) {
                          marker = ReadWriteMarker.from(
                              read: !marker!.isRead, write: marker!.isWrite);
                          bool finished = false;
                          Future.delayed(const Duration(seconds: 1), () {
                            if (!finished) {
                              EasyLoading.show(
                                  status:
                                      "Refreshing relay list before changing...",
                                  maskType: EasyLoadingMaskType.black,
                                  dismissOnTap: true);
                            }
                          });
                          await relayProvider.updateMarker(url, marker!);
                          EasyLoading.dismiss();
                          finished = true;
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.only(
                          right: Base.BASE_PADDING_HALF,
                        ),
                        child: Icon(
                          Icons.inbox_sharp,
                          color: marker!.isRead
                              ? themeData.indicatorColor
                              : themeData.focusColor,
                        ),
                      ),
                    )
                  : Container(),
              loggedUserSigner!.canSign() && marker != null
                  ? GestureDetector(
                      onTap: () async {
                        bool canSwitch = marker!.isRead;
                        bool? result = await ConfirmDialog.show(
                            context,
                            canSwitch
                                ? "Broadcast setting relay to ${marker!.isWrite ? "NOT " : ""}write?"
                                : "Relay must either read or write!",
                            onlyCancel: !canSwitch);

                        if (result != null && result) {
                          marker = ReadWriteMarker.from(
                              read: marker!.isRead, write: !marker!.isWrite);
                          bool finished = false;
                          Future.delayed(const Duration(seconds: 1), () {
                            if (!finished) {
                              EasyLoading.show(
                                  status:
                                      "Refreshing relay list before changing...",
                                  maskType: EasyLoadingMaskType.black,
                                  dismissOnTap: true);
                            }
                          });
                          await relayProvider.updateMarker(url, marker!);
                          finished = true;
                          EasyLoading.dismiss();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.only(
                          right: Base.BASE_PADDING_HALF,
                        ),
                        child: Icon(
                          Icons.send,
                          color: marker!.isWrite
                              ? themeData.indicatorColor
                              : themeData.focusColor,
                        ),
                      ),
                    )
                  : Container(),
              rightButton1,
              loggedUserSigner!.canSign() && onRemove != null
                  ? GestureDetector(
                      onTap: () async {
                        bool? result = await ConfirmDialog.show(
                            context, "Broadcast removal of relay?");

                        if (result != null && result) {
                          bool finished = false;
                          Future.delayed(const Duration(seconds: 1), () {
                            if (!finished) {
                              EasyLoading.show(
                                  status:
                                      "Refreshing relay list before removing...",
                                  maskType: EasyLoadingMaskType.black,
                                  dismissOnTap: true);
                            }
                          });
                          await relayProvider.removeRelay(url);
                          finished = true;
                          EasyLoading.dismiss();
                          onRemove!();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.only(
                          right: Base.BASE_PADDING_HALF,
                        ),
                        child: Icon(
                          Icons.close,
                          color: themeData.disabledColor,
                        ),
                      ))
                  : Container(),
            ],
          ),
        ));
  }
}

class RelaysItemNumComponent extends StatelessWidget {
  Color? iconColor;
  Color? textColor;

  IconData iconData;

  String? num;

  RelaysItemNumComponent({
    super.key,
    this.iconColor,
    this.textColor,
    required this.iconData,
    this.num,
  });

  @override
  Widget build(BuildContext context) {
    var themeData = Theme.of(context);
    var smallFontSize = themeData.textTheme.bodySmall!.fontSize! - 1.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          iconData,
          color: iconColor,
          size: smallFontSize,
        ),
        num != null
            ? Container(
                margin: const EdgeInsets.only(left: Base.BASE_PADDING_HALF),
                child: Text(
                  num!,
                  style: TextStyle(fontSize: smallFontSize, color: textColor),
                ))
            : Container(),
      ],
    );
  }
}
