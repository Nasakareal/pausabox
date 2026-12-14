import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/marbles/marbles_engine.dart';

void main() {
  test('el desplazamiento visual amortigua el espacio de inserción', () {
    final ball = MarbleBall(0, 100);
    expect(ball.displayDistance, 100);
    ball.displayDistance = 100;
    ball.distance += marbleSpacing;
    ball.animatePosition(.016);
    expect(ball.displayDistance, greaterThan(100));
    expect(ball.displayDistance, lessThan(100 + marbleSpacing));
    expect(ball.distance, 100 + marbleSpacing);
    for (var frame = 0; frame < 50; frame++) {
      ball.animatePosition(.016);
    }
    expect(ball.displayDistance, closeTo(ball.distance, .03));
  });

  test('el render no cambia los datos de colisión', () {
    final ball = MarbleBall(2, 180);
    ball.displayDistance = 140;
    ball.animatePosition(.016);
    expect(ball.distance, 180);
    expect(ball.displayDistance, lessThan(180));
  });

  test('el movimiento normal alcanza su posición sin vibración', () {
    final ball = MarbleBall(3, 100);
    ball.displayDistance = 100;
    for (var i = 0; i < 75; i++) {
      ball.distance += 0.32;
      ball.animatePosition(.016);
      expect(ball.displayDistance, lessThanOrEqualTo(ball.distance));
    }
    expect(ball.displayDistance, greaterThan(120));
  });
}
