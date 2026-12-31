import 'package:flutter/widgets.dart';

/// Width in physical pixels to decode an image shown [logicalWidth] wide
/// (the screen width when null or unbounded), for `memCacheWidth`.
///
/// Without it images are decoded at full size: one 4000x3000 photo takes
/// ~48 MB and its decode and upload stall the raster thread while scrolling.
int decodeWidth(BuildContext context, [double? logicalWidth]) {
  final width = logicalWidth == null || !logicalWidth.isFinite
      ? MediaQuery.sizeOf(context).width
      : logicalWidth;
  return (width * MediaQuery.devicePixelRatioOf(context)).ceil();
}
