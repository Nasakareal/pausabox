import 'package:flutter/material.dart';

class GatePortrait extends StatelessWidget {
  const GatePortrait({
    super.key,
    required this.face,
    this.animated = false,
    this.compact = false,
    this.rejected = false,
  });

  final int face;
  final bool animated;
  final bool compact;
  final bool rejected;

  @override
  Widget build(BuildContext context) {
    final index = face.abs() % 32;
    final image = Image.asset(
      'assets/illustrations/gate_person_${index.toString().padLeft(2, '0')}.png',
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      filterQuality: FilterQuality.high,
      gaplessPlayback: false,
    );
    final content = Align(
      alignment: Alignment.bottomCenter,
      child: ColorFiltered(
        colorFilter: rejected
            ? const ColorFilter.mode(Color(0x55805A69), BlendMode.srcATop)
            : const ColorFilter.mode(Colors.transparent, BlendMode.srcATop),
        child: image,
      ),
    );
    if (!animated) return SizedBox.expand(child: content);
    return TweenAnimationBuilder<double>(
      key: ValueKey('gate-portrait-$face-$rejected'),
      duration: const Duration(milliseconds: 580),
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) => Transform.translate(
        offset: Offset((1 - progress) * 23, 0),
        child: Opacity(
          opacity: progress,
          child: Transform.scale(
            scale: 0.92 + progress * 0.08,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        ),
      ),
      child: content,
    );
  }
}
