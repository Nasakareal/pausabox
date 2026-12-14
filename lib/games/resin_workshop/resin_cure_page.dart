import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'resin_art.dart';
import 'resin_model.dart';

class ResinCurePage extends StatefulWidget {
  const ResinCurePage({super.key, required this.board, required this.play});
  final ResinBoard board;
  final Future<void> Function(String) play;
  @override
  State<ResinCurePage> createState() => _ResinCurePageState();
}

class _ResinCurePageState extends State<ResinCurePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _meter;
  int _success = 0, _mistakes = 0;
  bool _slow = false;
  String _message = 'Detén el indicador cuando esté dentro de la zona dorada.';
  int get _cycles => widget.board.design.level < 5 ? 2 : 3;
  double get _window => _slow
      ? .36
      : widget.board.design.level < 5
      ? .27
      : widget.board.design.level < 13
      ? .20
      : .15;
  double get _center => [.47, .68, .36][_success % 3];
  static const _gold = Color(0xffffd591);

  @override
  void initState() {
    super.initState();
    _meter = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: widget.board.design.level < 5 ? 2100 : 1600,
      ),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _meter.dispose();
    super.dispose();
  }

  void _toggleSlow() {
    setState(() => _slow = !_slow);
    _meter.stop();
    _meter.duration = Duration(
      milliseconds: _slow
          ? 3600
          : widget.board.design.level < 5
          ? 2100
          : 1600,
    );
    _meter.repeat(reverse: true);
  }

  void _calibrate() {
    if (_success >= _cycles) return;
    final value = _meter.value;
    final correct = (value - _center).abs() <= _window / 2;
    setState(() {
      if (correct) {
        _success++;
        _message = _success == _cycles
            ? 'Resina estabilizada. Lista para desmoldar.'
            : 'Temperatura correcta. Siguiente ciclo.';
      } else {
        _mistakes++;
        _message = 'Fuera del rango. Ajusta otra vez; la pieza no se perdió.';
      }
    });
    unawaited(
      correct ? HapticFeedback.lightImpact() : HapticFeedback.selectionClick(),
    );
    unawaited(widget.play(correct ? 'resin_release' : 'paint_blocked'));
    if (_success >= _cycles) _meter.stop();
  }

  @override
  Widget build(BuildContext context) {
    final done = _success >= _cycles;
    return Scaffold(
      backgroundColor: const Color(0xff171a24),
      appBar: AppBar(
        backgroundColor: const Color(0xff171a24),
        foregroundColor: Colors.white,
        title: const Text('Estación de curado'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'CONTROL TÉRMICO',
                  style: TextStyle(
                    color: _gold,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Fija la temperatura',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 28,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'La resina debe estabilizarse antes de liberar el molde.',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 12),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    AspectRatio(
                      aspectRatio: 1.2,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: ResinArt(
                            board: widget.board,
                            polished: true,
                          ),
                        ),
                      ),
                    ),
                    IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _meter,
                        builder: (_, __) => Container(
                          width: 210,
                          height: 210,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                Color(0xfff29d54).withValues(
                                  alpha: done ? .06 : .07 + _meter.value * .15,
                                ),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Ciclo $_success / $_cycles',
                      style: const TextStyle(
                        color: _gold,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Desajustes: $_mistakes',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                AnimatedBuilder(
                  animation: _meter,
                  builder: (_, __) => CustomPaint(
                    size: const Size(double.infinity, 48),
                    painter: _CureMeter(
                      value: _meter.value,
                      center: _center,
                      window: _window,
                      done: done,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: done
                      ? () => Navigator.pop(context, _mistakes)
                      : _calibrate,
                  style: FilledButton.styleFrom(
                    backgroundColor: _gold,
                    foregroundColor: const Color(0xff171a24),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  icon: Icon(
                    done
                        ? Icons.check_circle_outline
                        : Icons.thermostat_rounded,
                  ),
                  label: Text(
                    done ? 'LIBERAR MOLDE' : 'FIJAR TEMPERATURA',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                if (!done)
                  TextButton(
                    onPressed: _toggleSlow,
                    child: Text(
                      _slow ? 'Velocidad normal' : 'Modo de precisión lenta',
                      style: const TextStyle(color: Colors.white60),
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

class _CureMeter extends CustomPainter {
  const _CureMeter({
    required this.value,
    required this.center,
    required this.window,
    required this.done,
  });
  final double value, center, window;
  final bool done;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(7, 14, size.width - 14, 20);
    final rail = RRect.fromRectAndRadius(r, const Radius.circular(10));
    canvas.drawRRect(rail, Paint()..color = const Color(0xff333741));
    final zone = Rect.fromLTWH(
      r.left + r.width * (center - window / 2),
      r.top,
      r.width * window,
      r.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(zone, const Radius.circular(8)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xffbb9051), Color(0xffffd591), Color(0xffbb9051)],
        ).createShader(zone),
    );
    final x = r.left + r.width * value;
    final marker = Path()
      ..moveTo(x, 12)
      ..lineTo(x - 6, 2)
      ..lineTo(x + 6, 2)
      ..close();
    final paint = Paint()
      ..color = done ? const Color(0xff87dfb1) : Colors.white;
    canvas.drawPath(marker, paint);
    canvas.drawLine(
      Offset(x, 12),
      Offset(x, 39),
      paint
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i <= 10; i++) {
      final px = r.left + r.width * i / 10;
      canvas.drawLine(
        Offset(px, 40),
        Offset(px, 44),
        Paint()
          ..color = Colors.white38
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CureMeter old) =>
      old.value != value ||
      old.center != center ||
      old.window != window ||
      old.done != done;
}
