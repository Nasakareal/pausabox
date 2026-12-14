import 'package:flutter/material.dart';

abstract final class PausaColors {
  static const background = Color(0xFFF5F5F3);
  static const ink = Color(0xFF19243A);
  static const muted = Color(0xFF778094);
  static const midnight = Color(0xFF111D34);
  static const deeper = Color(0xFF0A1222);
  static const purple = Color(0xFF6655C8);
  static const lavender = Color(0xFFECE9FF);
  static const mint = Color(0xFFDFF5E9);
  static const gold = Color(0xFFFFCD75);
  static const border = Color(0xFFE7EAF0);
}

abstract final class PausaStyle {
  static BoxDecoration panel({
    Color color = Colors.white,
    double radius = 24,
  }) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: PausaColors.border),
    boxShadow: const [
      BoxShadow(color: Color(0x0C132344), blurRadius: 22, offset: Offset(0, 9)),
    ],
  );
}
