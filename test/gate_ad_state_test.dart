import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/gatekeeper/gate_ad_state.dart';
import 'package:pausabox/games/gatekeeper/gate_progress.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tres errores agotan el turno y solo un anuncio da un corazon',
      () async {
    SharedPreferences.setMockInitialValues({});
    var s = await GateAdState.load(1, 0);
    expect(s.hearts, 3);
    s = s.mistake().mistake().mistake();
    expect(s.hearts, 0);
    s = s.revive();
    expect(s.hearts, 1);
    expect(s.reviveUsed, isTrue);
    expect(s.revive().hearts, 1);
    s = s.mistake();
    expect(s.hearts, 0);
    await s.save();
    final restored = await GateAdState.load(1, 4);
    expect(restored.hearts, 0);
    expect(restored.reviveUsed, isTrue);
    final next = restored.nextDay(2);
    expect(next.hearts, 3);
    expect(next.reviveUsed, isFalse);
    expect(next.reportUsed, isFalse);
  });

  test('se guarda el informe recompensado y no se repite en un dia', () async {
    SharedPreferences.setMockInitialValues({});
    final state = (await GateAdState.load(7, 0)).claimReport();
    await state.save();
    final restored = await GateAdState.load(7, 0);
    expect(restored.reportUsed, isTrue);
    final next = restored.nextDay(8);
    expect(next.reportUsed, isFalse);
  });

  test('reiniciar turno recupera vidas sin reiniciar los anuncios usados',
      () async {
    SharedPreferences.setMockInitialValues({});
    var state = await GateAdState.load(4, 0);
    state =
        state.claimReport().mistake().mistake().mistake().revive().mistake();
    state = state.restartDay();
    expect(state.hearts, 3);
    expect(state.reviveUsed, isTrue);
    expect(state.reportUsed, isTrue);
    expect(state.processedMistakes, 0);
  });

  test(
      'intersticiales: despues de tres jornadas y con 10 minutos de separacion',
      () {
    final now = DateTime(2026, 11, 23, 12, 0);
    final initial = GateAdState(day: 3);
    expect(initial.canShowInterstitial(now), isTrue);
    final shown = initial.markInterstitial(now);
    expect(
        shown.canShowInterstitial(now.add(const Duration(hours: 1))), isFalse);
    expect(
        shown
            .nextDay(6)
            .canShowInterstitial(now.add(const Duration(minutes: 2))),
        isFalse);
    expect(
        shown
            .nextDay(6)
            .canShowInterstitial(now.add(const Duration(minutes: 12))),
        isTrue);
    expect(
        shown.nextDay(7).canShowInterstitial(now.add(const Duration(hours: 2))),
        isFalse);
  });

  test('reiniciar jornada no duplica puntaje ni visitas', () {
    var progress = const GateProgress(day: 4, points: 500, totalVisitors: 8);
    progress = progress.decide(correct: true, admitted: true);
    progress = progress.decide(correct: false, admitted: false);
    expect(progress.points, 570);
    expect(progress.totalVisitors, 10);
    final restarted = progress.restartDay();
    expect(restarted.points, 500);
    expect(restarted.totalVisitors, 8);
    expect(restarted.caseIndex, 0);
    expect(restarted.todayMistakes, 0);
  });
}
