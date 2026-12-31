import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

import '../main.dart';
import '../utils/image_decode_size.dart';

/// A network image painted as a circle of [size], e.g. an avatar.
///
/// Painted as a decoration image: unlike clipping an image widget, it adds
/// no clip layer, which the raster thread had to redo for every avatar on
/// every scroll frame. Decoded at its display size.
class CircleNetworkImage extends StatelessWidget {
  const CircleNetworkImage({
    super.key,
    required this.url,
    required this.size,
    this.color = const Color(0xFF9E9E9E),
  });

  final String? url;
  final double size;

  /// Shown while loading, on error and without [url].
  final Color color;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          image: url == null || url.isEmpty
              ? null
              : DecorationImage(
                  image: ResizeImage(
                    CachedNetworkImageProvider(
                      url,
                      cacheManager: localCacheManager,
                    ),
                    width: decodeWidth(context, size),
                    allowUpscaling: false,
                  ),
                  fit: BoxFit.cover,
                  // a broken avatar stays a grey circle
                  onError: (error, stackTrace) {},
                ),
        ),
      ),
    );
  }
}
