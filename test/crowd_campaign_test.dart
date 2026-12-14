import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/crowd_runner/crowd_model.dart';
import 'package:pausabox/games/crowd_runner/crowd_progress.dart';
import 'package:pausabox/room/room_store.dart';
import 'package:pausabox/room/room_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'Cada amenaza tiene respuesta, el error cuesta soldados y la orden perfecta es superior',
      () {
    for (final threat in LegionThreat.values) {
      final correct = CrowdBattle(100, 60, threat: threat);
      final wrong = CrowdBattle(100, 60, threat: threat);
      final neutral = CrowdBattle(100, 60, threat: threat);
      final perfect = CrowdBattle(100, 60, threat: threat);
      expect(correct.command(threat.counter), isTrue);
      expect(correct.command(threat.counter), isFalse);
      expect(wrong.command(LegionOrder.values[(threat.counter.index + 1) % 3]),
          isTrue);
      perfect.tick(1.20);
      expect(perfect.command(threat.counter), isTrue);
      expect(perfect.perfect, isTrue);
      for (final battle in [correct, wrong, neutral, perfect]) {
        expect(battle.tick(1.56 - battle.elapsed), isTrue);
        expect(battle.order, isNull);
        expect(battle.defeated + battle.enemies, 60);
        expect(battle.casualties + battle.allies, 100);
      }
      expect(correct.casualties, lessThan(neutral.casualties));
      expect(wrong.casualties, greaterThan(neutral.casualties));
      expect(perfect.casualties, lessThan(correct.casualties));
      expect(perfect.defeated, greaterThan(correct.defeated));
      expect(perfect.perfectCount, 1);
      expect(correct.correct, 1);
      expect(wrong.wrong, 1);
    }
  });
  test('El combate continúa aunque el jugador no emita órdenes', () {
    final battle = CrowdBattle(100, 60, threat: LegionThreat.charge);
    for (var i = 0; i < 32; i++) {
      battle.tick(.05);
    }
    expect(battle.strikes, 1);
    expect(battle.casualties, greaterThan(0));
    expect(battle.order, isNull);
    expect(battle.tick(2), isTrue);
    expect(battle.strikes, 2);
  });
  test('Las consecuencias coinciden con el cálculo del choque', () {
    final battle = CrowdBattle(90, 40, threat: LegionThreat.volley);
    final preview = battle.forecast(LegionOrder.guard);
    expect(battle.command(LegionOrder.guard), isTrue);
    expect(battle.tick(1.56), isTrue);
    expect(battle.casualties, preview.loss);
    expect(battle.defeated, preview.damage);
    expect(battle.wrong, 1);
  });
  test('Todas las banderas benefician su orden especial', () {
    for (final banner in LegionBanner.values) {
      final threat =
          LegionThreat.values.firstWhere((t) => t.counter == banner.specialty);
      final a = CrowdBattle(100, 80, threat: threat, banner: banner);
      final b = CrowdBattle(100, 80,
          threat: threat, banner: LegionBanner.values[(banner.index + 1) % 3]);
      a.command(threat.counter);
      b.command(threat.counter);
      a.tick(1.56);
      b.tick(1.56);
      expect(a.casualties, lessThan(b.casualties));
    }
  });
  test(
      'Ruta matemática sin anuncios y ruta táctica ganan los primeros 3000 niveles',
      () {
    for (var level = 1; level <= 3000; level++) {
      final stage = CrowdStage.generate(level);
      for (final tactical in [false, true]) {
        var count = stage.start;
        for (var i = 0; i < stage.waves.length; i++) {
          final wave = stage.waves[i];
          final lane = wave.apply(count, 0) >= wave.apply(count, 1) ? 0 : 1;
          if (wave.isGate) {
            count = wave.apply(count, lane);
          } else {
            final initial = count;
            final battle = CrowdBattle(count, wave.enemies[lane],
                threat: legionThreat(level, i, lane),
                elite: wave.boss && level % 5 == 0);
            var turns = 0;
            while (!battle.finished && turns++ < 1000) {
              if (tactical && battle.canCommand && battle.remaining <= .40) {
                battle.command(battle.intent.counter);
              }
              battle.tick(.10);
            }
            expect(battle.finished, isTrue, reason: '$level/$i');
            expect(battle.allies + battle.casualties, initial);
            expect(battle.enemies + battle.defeated, wave.enemies[lane]);
            count = battle.allies;
          }
          expect(count, greaterThan(0), reason: '$level/$i');
          expect(count, lessThanOrEqualTo(999));
        }
        expect(count, greaterThanOrEqualTo(stage.bestSurvivors));
      }
      final supplies = stage.waves.where((w) => w.supplyLane != null).toList();
      if (level >= 3) {
        expect(supplies.length, greaterThanOrEqualTo(2));
      }
      for (final wave in supplies) {
        expect(wave.isGate, isTrue);
        expect(wave.gates.every((gate) => gate.positive), isTrue);
        expect(wave.supplyLane, inInclusiveRange(0, 1));
      }
    }
  });
  test('Combate táctico conserva cantidades bajo órdenes aleatorias', () {
    final rng = math.Random(71);
    for (var i = 0; i < 2000; i++) {
      final allies = rng.nextInt(999) + 1, enemies = rng.nextInt(999) + 1;
      final b = CrowdBattle(allies, enemies,
          threat: LegionThreat.values[i % 3], elite: i.isEven);
      var turns = 0;
      while (!b.finished && turns++ < 1000) {
        if (b.canCommand && rng.nextBool()) {
          b.command(LegionOrder.values[rng.nextInt(3)]);
        }
        if (b.canRally && rng.nextInt(20) == 0) {
          b.rally();
        }
        b.tick(.10);
      }
      expect(b.finished, isTrue);
      expect(b.allies, greaterThanOrEqualTo(0));
      expect(b.enemies, greaterThanOrEqualTo(0));
      expect(b.allies + b.casualties, allies);
      expect(b.enemies + b.defeated, enemies);
    }
  });
  test('Estrellas, repetición y bonos no duplican las monedas', () async {
    SharedPreferences.setMockInitialValues({CrowdProgress.key: 10});
    final store = RoomStore();
    final before = await store.load();
    await CrowdProgress.finish(10, stars: 2);
    await CrowdProgress.finish(10, stars: 3);
    await CrowdProgress.finish(10, stars: 1);
    expect(await CrowdProgress.level(), 11);
    expect((await CrowdProgress.medals())[10], 3);
    final claims = await Future.wait(
        [CrowdProgress.claimBonus(10), CrowdProgress.claimBonus(10)]);
    expect(claims.where((v) => v).length, 1);
    expect(await CrowdProgress.claimBonus(11), isFalse);
    expect(await CrowdProgress.bonusCount(), 1);
    final after = await store.load();
    expect(after.coins, before.coins + 50);
    expect(after.earned, before.earned + 1);
    expect((await store.load()).coins, after.coins);
    expect(RoomState.initial({'crowd_bonus': 1}).coins,
        RoomState.initial({}).coins + 25);
  });
  test('Calificación independiente de anuncios', () {
    expect(legionStars(correct: 0, survivors: 2, target: 5, goal: 3), 1);
    expect(legionStars(correct: 3, survivors: 2, target: 5, goal: 3), 2);
    expect(legionStars(correct: 3, survivors: 5, target: 5, goal: 3), 3);
  });

  test('Intersticial solo tras cada tercer nivel nuevo y sin premium', () {
    expect(
        shouldShowLegionInterstitial(
            completedLevel: 3, replay: false, premiumAdFree: false),
        isTrue);
    expect(
        shouldShowLegionInterstitial(
            completedLevel: 6, replay: false, premiumAdFree: false),
        isTrue);
    expect(
        shouldShowLegionInterstitial(
            completedLevel: 2, replay: false, premiumAdFree: false),
        isFalse);
    expect(
        shouldShowLegionInterstitial(
            completedLevel: 3, replay: true, premiumAdFree: false),
        isFalse);
    expect(
        shouldShowLegionInterstitial(
            completedLevel: 3, replay: false, premiumAdFree: true),
        isFalse);
  });
}
