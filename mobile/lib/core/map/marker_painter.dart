import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../theme/app_colors.dart';

/// Desenha o pino do EcoMap (mesmo formato do /map-embed): corpo na cor da
/// categoria, borda preta e centro `markerCenter`.
class MarkerPainter extends CustomPainter {
  const MarkerPainter(this.color);

  final Color color;

  static Path pinPath() => Path()
    ..moveTo(20, 51)
    ..cubicTo(20, 51, 37, 31, 37, 19)
    ..arcToPoint(
      const Offset(3, 19),
      radius: const Radius.circular(17),
      largeArc: true,
      clockwise: false,
    )
    ..cubicTo(3, 31, 20, 51, 20, 51)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40, size.height / 52);
    final path = pinPath();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.textPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      const Offset(20, 19),
      7,
      Paint()..color = AppColors.markerCenter,
    );
    canvas.drawCircle(
      const Offset(20, 19),
      7,
      Paint()
        ..color = AppColors.textPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MarkerPainter oldDelegate) => oldDelegate.color != color;

  /// PNG do pino para o `google_maps_flutter`.
  static Future<Uint8List> png(Color color, {double width = 40}) async {
    final height = width * 1.3;
    const scale = 3.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale);
    MarkerPainter(color).paint(canvas, Size(width, height));
    final image = await recorder.endRecording().toImage(
      (width * scale).ceil(),
      (height * scale).ceil(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// Ponto azul da localização do usuário.
  static Future<Uint8List> userDotPng() async {
    const size = 22.0;
    const scale = 3.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    canvas.drawCircle(
      const Offset(size / 2, size / 2),
      size / 2,
      Paint()..color = AppColors.card,
    );
    canvas.drawCircle(
      const Offset(size / 2, size / 2),
      size / 2 - 3,
      Paint()..color = const Color(0xFF0596FF),
    );
    final image = await recorder.endRecording().toImage(
      (size * scale).ceil(),
      (size * scale).ceil(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }
}

/// Pino desenhado em Flutter (pino fixo no centro, legendas).
class MapPinIcon extends StatelessWidget {
  const MapPinIcon({super.key, required this.color, this.width = 40});

  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, width * 1.3),
    painter: MarkerPainter(color),
  );
}
