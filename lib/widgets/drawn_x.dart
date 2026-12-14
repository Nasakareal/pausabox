import 'dart:math' as math;
import 'package:flutter/material.dart';

class DrawnX extends StatelessWidget {
  const DrawnX({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 275),
      curve: Curves.easeInOutCubic,
      builder: (context, progress, child) =>
          CustomPaint(size: Size(size, size), painter: DrawnXPainter(progress)),
    );
  }
}

class DrawnXPainter extends CustomPainter {
  const DrawnXPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xAC59677A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * 0.080).clamp(1.8, 3.7).toDouble()
      ..strokeCap = StrokeCap.round;

    final first = math.min(1.0, progress * 2);
    if (first > 0) {
      final a = Offset(size.width * 0.23, size.height * 0.22);
      final b = Offset(size.width * 0.77, size.height * 0.78);
      canvas.drawLine(a, Offset.lerp(a, b, first)!, paint);
    }

    final second = ((progress - 0.5) * 2).clamp(0.0, 1.0).toDouble();
    if (second > 0) {
      final a = Offset(size.width * 0.77, size.height * 0.22);
      final b = Offset(size.width * 0.23, size.height * 0.78);
      canvas.drawLine(a, Offset.lerp(a, b, second)!, paint);
    }
  }

  @override
  bool shouldRepaint(DrawnXPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
