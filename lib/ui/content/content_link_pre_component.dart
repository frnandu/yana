import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:yana/main.dart';
import 'package:yana/provider/link_preview_data_provider.dart';

import '../../utils/base.dart';
import '../../utils/image_decode_size.dart';
import '../../utils/link_meta.dart';

/// Preview card of a link: image, site, title and description.
///
/// The metadata is fetched on a background isolate; the card has a fixed
/// layout (no size animation) and no blurred shadow, so it is cheap to
/// build, lay out and paint while scrolling.
class ContentLinkPreComponent extends StatefulWidget {
  final String link;

  const ContentLinkPreComponent({super.key, required this.link});

  @override
  State<StatefulWidget> createState() {
    return _ContentLinkPreComponent();
  }
}

class _ContentLinkPreComponent extends State<ContentLinkPreComponent> {
  /// Open Graph's recommended image ratio (1200x630).
  static const double _imageAspectRatio = 1.91;

  @override
  void initState() {
    super.initState();
    linkPreviewDataProvider.load(widget.link);
  }

  @override
  void didUpdateWidget(covariant ContentLinkPreComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.link != widget.link) {
      linkPreviewDataProvider.load(widget.link);
    }
  }

  void _open() {
    launchUrl(Uri.parse(widget.link), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final (loaded, meta) =
        context.select<LinkPreviewDataProvider, (bool, LinkMeta?)>(
      (provider) => (
        provider.isLoaded(widget.link),
        provider.getPreviewData(widget.link),
      ),
    );
    final themeData = Theme.of(context);

    if (!loaded) {
      // The card's shell while loading, so the note keeps (nearly) the same
      // height when the preview arrives instead of growing under the reader.
      return _card(
        themeData,
        image: const ColoredBox(color: Color(0x14FFFFFF)),
        host: Uri.tryParse(widget.link)?.host ?? '',
        title: widget.link,
        description: null,
      );
    }

    if (meta == null) {
      // no metadata: the link itself
      return GestureDetector(
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Base.BASE_PADDING_HALF),
          child: Text(
            widget.link,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: themeData.primaryColor,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      );
    }

    return _card(
      themeData,
      image: meta.image == null
          ? null
          : CachedNetworkImage(
              imageUrl: meta.image!,
              fit: BoxFit.cover,
              memCacheWidth: decodeWidth(context),
              cacheManager: localCacheManager,
              fadeInDuration: Duration.zero,
              placeholder: (context, url) =>
                  const ColoredBox(color: Color(0x14FFFFFF)),
              errorWidget: (context, url, error) =>
                  const ColoredBox(color: Color(0x14FFFFFF)),
            ),
      host: meta.siteName ?? Uri.tryParse(meta.url)?.host ?? meta.url,
      title: meta.title,
      description: meta.description,
    );
  }

  Widget _card(
    ThemeData themeData, {
    required Widget? image,
    required String host,
    required String? title,
    required String? description,
  }) {
    final hintColor = themeData.hintColor;
    return GestureDetector(
      onTap: _open,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Base.BASE_PADDING_HALF),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: themeData.cardColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: themeData.dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (image != null)
                  AspectRatio(aspectRatio: _imageAspectRatio, child: image),
                Padding(
                  padding: const EdgeInsets.all(Base.BASE_PADDING_HALF + 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: hintColor, fontSize: 12),
                      ),
                      if (title != null)
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      if (description != null)
                        Text(
                          description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: hintColor, fontSize: 13),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
