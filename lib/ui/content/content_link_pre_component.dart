import 'package:flutter/material.dart';
import 'package:flutter_link_previewer/flutter_link_previewer.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart' show LinkPreviewData;
import 'package:url_launcher/url_launcher.dart';
import 'package:yana/main.dart';
import 'package:yana/provider/link_preview_data_provider.dart';
import 'package:provider/provider.dart';

import '../../utils/base.dart';
import '../webview_router.dart';

class ContentLinkPreComponent extends StatefulWidget {
  String link;

  ContentLinkPreComponent({required this.link});

  @override
  State<StatefulWidget> createState() {
    return _ContentLinkPreComponent();
  }
}

class _ContentLinkPreComponent extends State<ContentLinkPreComponent> {
  @override
  Widget build(BuildContext context) {
    var themeData = Theme.of(context);
    var cardColor = themeData.cardColor;

    return Selector<LinkPreviewDataProvider, LinkPreviewData?>(
      builder: (context, data, child) {
        return Container(
          margin: const EdgeInsets.all(Base.BASE_PADDING),
          decoration: BoxDecoration(
            color: cardColor,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                offset: const Offset(0, 0),
                blurRadius: 10,
                spreadRadius: 0,
              ),
            ],
          ),
          child: LinkPreview(
            enableAnimation: true,
            onLinkPreviewDataFetched: (data) {
              // Save preview data
              linkPreviewDataProvider.set(widget.link, data);
            },
            linkPreviewData: data,
            text: widget.link,
            maxWidth: mediaDataCache.size.width,
            onTap: (link) {
              launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
            },
          ),
        );
      },
      selector: (context, _provider) {
        return _provider.getPreviewData(widget.link);
      },
    );
  }
}
