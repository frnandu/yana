import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// QR code with optional rounded modules and a centered image (logo/avatar).
///
/// Built directly on `package:qr` so it shares the QR version NDK uses.
class QrView extends StatelessWidget {
  final String data;

  /// Square side; when null the code fills the available width.
  final double? size;

  final Color color;
  final Color? backgroundColor;

  /// 0 = square modules, 1 = fully round dots.
  final double roundFactor;

  final ImageProvider? image;

  /// Image side as a fraction of the code side.
  final double imageScale;

  const QrView({
    super.key,
    required this.data,
    this.size,
    this.color = Colors.black,
    this.backgroundColor,
    this.roundFactor = 0,
    this.image,
    this.imageScale = 0.2,
  });

  @override
  Widget build(BuildContext context) {
    final qrImage = QrImage(
      QrCode(
        payload: QrPayload.fromString(data),
        // a centered image hides modules, so it needs the most redundancy
        errorCorrectLevel:
            image != null ? QrErrorCorrectLevel.high : QrErrorCorrectLevel.medium,
      ),
    );

    Widget code = CustomPaint(
      painter: _QrPainter(
        qrImage,
        color: color,
        backgroundColor: backgroundColor,
        roundFactor: roundFactor.clamp(0, 1).toDouble(),
        clearCenterFraction: image != null ? imageScale : 0,
      ),
    );

    if (image != null) {
      code = Stack(
        fit: StackFit.expand,
        children: [
          code,
          Center(
            child: FractionallySizedBox(
              widthFactor: imageScale,
              heightFactor: imageScale,
              child: Image(image: image!, fit: BoxFit.contain),
            ),
          ),
        ],
      );
    }

    final square = AspectRatio(aspectRatio: 1, child: code);
    return size != null
        ? SizedBox(width: size, height: size, child: square)
        : square;
  }
}

class _QrPainter extends CustomPainter {
  final QrImage qrImage;
  final Color color;
  final Color? backgroundColor;
  final double roundFactor;
  final double clearCenterFraction;

  _QrPainter(
    this.qrImage, {
    required this.color,
    required this.backgroundColor,
    required this.roundFactor,
    required this.clearCenterFraction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final origin =
        Offset((size.width - side) / 2, (size.height - side) / 2);
    if (backgroundColor != null) {
      canvas.drawRect(origin & Size(side, side),
          Paint()..color = backgroundColor!);
    }

    final count = qrImage.moduleCount;
    final module = side / count;
    final radius = Radius.circular(module / 2 * roundFactor);

    // leave a margin of free modules around the centered image
    final clearModules = clearCenterFraction > 0
        ? (count * clearCenterFraction).ceil() + 2
        : 0;
    final clearStart = (count - clearModules) ~/ 2;
    final clearEnd = clearStart + clearModules;

    final path = Path();
    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (!qrImage.isDark(row, col)) continue;
        if (clearModules > 0 &&
            row >= clearStart &&
            row < clearEnd &&
            col >= clearStart &&
            col < clearEnd) {
          continue;
        }
        final rect = Rect.fromLTWH(origin.dx + col * module,
            origin.dy + row * module, module, module);
        if (roundFactor == 0) {
          path.addRect(rect);
        } else {
          path.addRRect(RRect.fromRectAndRadius(rect, radius));
        }
      }
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _QrPainter old) =>
      old.qrImage != qrImage ||
      old.color != color ||
      old.backgroundColor != backgroundColor ||
      old.roundFactor != roundFactor ||
      old.clearCenterFraction != clearCenterFraction;
}
