import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_image_viewer/easy_image_viewer.dart';
import 'package:flutter/material.dart';
import 'package:yana/main.dart';

import '../../utils/base.dart';
import '../../utils/image_aspect_cache.dart';
import '../../utils/image_decode_size.dart';
import '../image_preview_dialog.dart';

/// An image of a note.
///
/// Its box has its final size before the image loads (from NIP-92 `imeta`
/// dimensions, or the size seen when it loaded before), so that loading
/// images never move the notes around them while scrolling.
class ContentImageComponent extends StatefulWidget {
  final String imageUrl;

  final List<String>? imageList;

  final int imageIndex;

  final double? width;

  final double? height;

  final BoxFit imageBoxFix;

  const ContentImageComponent({
    super.key,
    required this.imageUrl,
    this.imageList,
    this.imageIndex = 0,
    this.width,
    this.height,
    this.imageBoxFix = BoxFit.cover,
  });

  /// Box proportions shown before an image of unknown size has loaded.
  static const double defaultAspect = 1.0;

  /// Very tall or very wide images are cropped to these proportions (the
  /// preview shows them whole).
  static const double minAspect = 0.5;
  static const double maxAspect = 3.0;

  static const Color _placeholderColor = Color(0x14FFFFFF);

  @override
  State<ContentImageComponent> createState() => _ContentImageComponentState();
}

class _ContentImageComponentState extends State<ContentImageComponent> {
  ImageStream? _stream;
  ImageInfo? _imageInfo;
  bool _failed = false;
  late final ImageStreamListener _listener = ImageStreamListener(
    _onImage,
    onError: _onError,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(ContentImageComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.width != widget.width) {
      _imageInfo?.dispose();
      _imageInfo = null;
      _failed = false;
      _resolve();
    }
  }

  ImageProvider _provider() {
    return ResizeImage(
      CachedNetworkImageProvider(
        widget.imageUrl,
        cacheManager: localCacheManager,
      ),
      width: decodeWidth(context, widget.width),
      allowUpscaling: false,
    );
  }

  /// Resolved here, before build: an image already in memory is delivered
  /// synchronously and painted on the first frame, with no placeholder flash.
  void _resolve() {
    final stream = _provider().resolve(createLocalImageConfiguration(context));
    final previous = _stream;
    if (previous != null && stream.key != null && stream.key == previous.key) {
      return;
    }
    _stream?.removeListener(_listener);
    _stream = stream;
    stream.addListener(_listener);
  }

  void _onImage(ImageInfo info, bool synchronousCall) {
    final image = info.image;
    ImageAspectCache.put(widget.imageUrl, image.width / image.height);
    if (!mounted) {
      info.dispose();
      return;
    }
    setState(() {
      _imageInfo?.dispose();
      _imageInfo = info;
      _failed = false;
    });
  }

  void _onError(Object error, StackTrace? stackTrace) {
    if (mounted) setState(() => _failed = true);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _imageInfo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = _imageInfo;
    Widget content;
    if (info != null) {
      content = RawImage(
        image: info.image,
        scale: info.scale,
        fit: widget.imageBoxFix,
        filterQuality: FilterQuality.medium,
      );
    } else if (_failed) {
      content = const ColoredBox(
        color: ContentImageComponent._placeholderColor,
        child: Center(child: Icon(Icons.broken_image)),
      );
    } else {
      content = const ColoredBox(
        color: ContentImageComponent._placeholderColor,
      );
    }

    // ClipRRect, not a Container clip: that one becomes a ClipPath, much
    // slower to raster
    content = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: content,
    );

    if (widget.width != null || widget.height != null) {
      content = SizedBox(
        width: widget.width,
        height: widget.height,
        child: content,
      );
    } else {
      final aspect = (ImageAspectCache.get(widget.imageUrl) ??
              ContentImageComponent.defaultAspect)
          .clamp(ContentImageComponent.minAspect,
              ContentImageComponent.maxAspect)
          .toDouble();
      // takes the full available width
      content = AspectRatio(aspectRatio: aspect, child: content);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Base.BASE_PADDING_HALF),
      child: GestureDetector(
        onTap: previewImages,
        child: content,
      ),
    );
  }

  void previewImages() {
    var imageList = widget.imageList;
    if (imageList == null || imageList.isEmpty) {
      imageList = [widget.imageUrl];
    }

    List<ImageProvider> imageProviders = [];
    for (var imageUrl in imageList) {
      imageProviders.add(CachedNetworkImageProvider(imageUrl));
    }

    MultiImageProvider multiImageProvider = MultiImageProvider(
      imageProviders,
      initialIndex: widget.imageIndex,
    );

    ImagePreviewDialog.show(
      context,
      multiImageProvider,
      doubleTapZoomable: true,
      swipeDismissible: true,
    );
  }
}
