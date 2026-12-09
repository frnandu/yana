import 'package:cached_network_image/cached_network_image.dart';
import 'package:ndk/domain_layer/entities/metadata.dart';
import 'package:ndk_core/domain_layer/entities/connection_source.dart';
import 'package:ndk_core/domain_layer/entities/relay.dart';
import 'package:ndk_core/domain_layer/entities/relay_connectivity.dart';
import 'package:ndk_core/domain_layer/entities/relay_info.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yana/main.dart';
import 'package:yana/provider/metadata_provider.dart';
import 'package:yana/ui/name_component.dart';
import 'package:go_router/go_router.dart';
import 'package:yana/utils/base.dart';
import 'package:yana/utils/router_path.dart';

import '../../ui/webview_router.dart';
import '../../utils/hash_util.dart';
import '../../utils/string_util.dart';

class RelayInfoRouter extends StatefulWidget {
  const RelayInfoRouter({super.key});

  @override
  State<StatefulWidget> createState() {
    return _RelayInfoRouter();
  }
}

class _RelayInfoRouter extends State<RelayInfoRouter> {
  double IMAGE_WIDTH = 45;

  RelayInfo? relayInfo;

  bool _requested = false;

  @override
  Widget build(BuildContext context) {
    var themeData = Theme.of(context);
    var titleFontSize = themeData.textTheme.bodyLarge!.fontSize;

    var routerState = GoRouterState.of(context);
    var relayItf = routerState.extra;
    String? relayUrl = switch (relayItf) {
      Relay r => r.url,
      RelayConnectivity c => c.url,
      String u => u,
      _ => routerState.uri.queryParameters['url'],
    };
    if (relayUrl == null) {
      context.pop();
      return Container();
    }

    var relay = Relay(url: relayUrl, connectionSource: ConnectionSource.explicit);

    if (relayInfo == null && !_requested) {
      _requested = true;
      relayInfoCache.fetch(relay.url).then((info) {
        if (mounted) {
          setState(() {
            relayInfo = info;
          });
        }
      });
    }
    // relayInfo = relay.info;
    if (relayInfo == null) {
      //context.pop();
      return Container();
    }

    List<Widget> list = [];
    Widget imageWidget;
    String icon;
    if (relay.url.startsWith("wss://relay.damus.io")) {
      icon = "https://damus.io/img/logo.png";
    } else if (relay.url.startsWith("wss://relay.snort.social")) {
      icon = "https://snort.social/favicon.ico";
    } else {
      icon = relayInfo != null && StringUtil.isNotBlank(relayInfo!.icon)
          ? relayInfo!.icon!
          : StringUtil.robohash(HashUtil.md5(relay!.url));
    }
    imageWidget = CachedNetworkImage(
      imageUrl: icon,
      width: 50,
      height: 50,
      fit: BoxFit.cover,
      placeholder: (context, url) => const CircularProgressIndicator(),
      errorWidget: (context, url, error) => CachedNetworkImage(
          imageUrl: StringUtil.robohash(HashUtil.md5(relay!.url))),
      cacheManager: localCacheManager,
    );

    Row iconAndNameRow = Row(children: [
      Container(
          margin: const EdgeInsets.only(
            top: Base.BASE_PADDING * 2,
            bottom: Base.BASE_PADDING * 2,
            left: Base.BASE_PADDING * 2,
            right: Base.BASE_PADDING,
          ),
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            // color: themeData.cardColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: imageWidget),
      Column(children: [
        Container(
          margin: const EdgeInsets.only(
              top: Base.BASE_PADDING,
              bottom: Base.BASE_PADDING,
              left: Base.BASE_PADDING),
          child: Text(
            relayInfo!.name ?? relay.url,
            style: TextStyle(
              fontSize: titleFontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ])
    ]);

    list.add(iconAndNameRow);

    list.add(Container(
      margin: const EdgeInsets.only(
          bottom: Base.BASE_PADDING, top: Base.BASE_PADDING),
      child: Text(
        relayInfo!.description ?? "",
        maxLines: 3,
      ),
    ));

    list.add(RelayInfoItemComponent(
      title: "Url",
      child: SelectableText(relay.url),
    ));

    if (StringUtil.isNotBlank(relayInfo!.pubKey)) {
      list.add(
        RelayInfoItemComponent(
            title: "Owner",
            child: FutureBuilder<Metadata?>(
                future: metadataProvider.getMetadata(relayInfo!.pubKey!),
                builder: (context, snapshot) {
                  var metadata = snapshot.data;
                  List<Widget> list = [];

                  Widget? imageWidget;
                  if (metadata != null) {
                    imageWidget = CachedNetworkImage(
                      imageUrl: metadata.picture!,
                      width: IMAGE_WIDTH,
                      height: IMAGE_WIDTH,
                      fit: BoxFit.cover,
                      placeholder: (context, url) =>
                          const CircularProgressIndicator(),
                      errorWidget: (context, url, error) =>
                          const Icon(Icons.error),
                      cacheManager: localCacheManager,
                    );
                  }
                  list.add(Container(
                    height: IMAGE_WIDTH,
                    width: IMAGE_WIDTH,
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(IMAGE_WIDTH),
                      color: Colors.grey,
                    ),
                    child: imageWidget,
                  ));

                  list.add(Container(
                    margin: const EdgeInsets.only(left: Base.BASE_PADDING),
                    child: NameComponent(
                      pubkey: relayInfo!.pubKey!,
                      metadata: metadata,
                    ),
                  ));

                  return GestureDetector(
                    onTap: () {
                      context.push(RouterPath.USER, extra: relayInfo!.pubKey);
                    },
                    child: Row(
                      children: list,
                    ),
                  );
                })),
      );
    }

    final contact = relayInfo!.contact;
    if (StringUtil.isNotBlank(contact)) {
      list.add(RelayInfoItemComponent(
        title: "Contact",
        child: SelectableText(contact!),
      ));
    }

    final software = relayInfo!.software;
    if (StringUtil.isNotBlank(software)) {
      list.add(RelayInfoItemComponent(
        title: "Soft",
        child: GestureDetector(
          onTap: () {
            if (software!.startsWith("http")) {
              WebViewRouter.open(context, software);
            }
          },
          child: Text(
            software!,
            style: TextStyle(
              color: software.startsWith("http")
                  ? themeData.primaryColor
                  : null,
            ),
          ),
        ),
      ));
    }

    final version = relayInfo!.version;
    if (StringUtil.isNotBlank(version)) {
      list.add(RelayInfoItemComponent(
        title: "Version",
        child: SelectableText(version!),
      ));
    }

    List<Widget> nipWidgets = [];
    for (var nip in relayInfo!.nips) {
      nipWidgets.add(NipComponent(nip: nip));
    }
    list.add(RelayInfoItemComponent(
      title: "NIPs",
      child: Wrap(
        children: nipWidgets,
        spacing: Base.BASE_PADDING,
        runSpacing: Base.BASE_PADDING,
      ),
    ));

    return Scaffold(
      appBar: AppBar(
        leading: GestureDetector(
          onTap: () {
            context.pop();
          },
          child: Icon(
            Icons.arrow_back_ios,
            color: themeData.appBarTheme.titleTextStyle!.color,
          ),
        ),
        title: Text(
          "Relay Info",
          style: TextStyle(
            fontSize: titleFontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Container(
          width: double.maxFinite,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: list,
          ),
        ),
      ),
    );
  }
}

class RelayInfoItemComponent extends StatelessWidget {
  String title;

  Widget child;

  RelayInfoItemComponent({
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    List<Widget> list = [];

    list.add(Container(
      child: Text(
        "$title :",
        style: TextStyle(
          fontWeight: FontWeight.bold,
        ),
      ),
    ));

    list.add(Container(
      padding: EdgeInsets.only(
        left: Base.BASE_PADDING,
        right: Base.BASE_PADDING,
      ),
      child: child,
    ));

    return Container(
      padding: EdgeInsets.only(
        left: Base.BASE_PADDING,
        right: Base.BASE_PADDING,
      ),
      margin: EdgeInsets.only(
        bottom: Base.BASE_PADDING,
      ),
      width: double.maxFinite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: list,
      ),
    );
  }
}

class NipComponent extends StatelessWidget {
  dynamic nip;

  NipComponent({required this.nip});

  @override
  Widget build(BuildContext context) {
    var themeData = Theme.of(context);
    var mainColor = themeData.primaryColor;

    var nipStr = nip.toString();
    if (nipStr == "1") {
      nipStr = "01";
    } else if (nipStr == "2") {
      nipStr = "02";
    } else if (nipStr == "3") {
      nipStr = "03";
    } else if (nipStr == "4") {
      nipStr = "04";
    } else if (nipStr == "5") {
      nipStr = "05";
    } else if (nipStr == "6") {
      nipStr = "06";
    } else if (nipStr == "7") {
      nipStr = "07";
    } else if (nipStr == "8") {
      nipStr = "08";
    } else if (nipStr == "9") {
      nipStr = "09";
    }

    return GestureDetector(
      onTap: () {
        var url =
            "https://github.com/nostr-protocol/nips/blob/master/$nipStr.md";
        WebViewRouter.open(context, url);
      },
      child: Text(
        nipStr,
        style: TextStyle(
          color: mainColor,
          // decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}
