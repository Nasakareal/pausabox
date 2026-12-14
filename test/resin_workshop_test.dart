import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/resin_workshop/resin_model.dart';
import 'package:pausabox/games/resin_workshop/resin_progress.dart';
import 'package:pausabox/room/room_store.dart';
import 'package:pausabox/room/room_state.dart';

ResinBoard solved(ResinDesign design) {
  var board = ResinBoard(design);
  for (var c = 0; c < design.chambers; c++) {
    for (final layer in design.target[c]) {
      for (final p in layer.reversed) {
        expect(board.canPour(c, p), isTrue);
        board = board.pour(c, p);
      }
    }
  }
  return board;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Los encargos tienen dosis exactas y solución reproducible', () {
    for (var level = 1; level <= 250; level++) {
      final design = ResinDesign.forLevel(level);
      expect(design.target, ResinDesign.forLevel(level).target);
      expect(design.supply.fold<int>(0, (a, b) => a + b), design.total);
      expect(design.supply.every((n) => n > 0), isTrue);
      final board = solved(design);
      expect(board.full, isTrue);
      expect(board.solved, isTrue);
      expect(board.remaining, List.filled(design.pigments, 0));
    }
  });

  test('Deshacer y reparar recuperan las dosis; no afectan otras cámaras', () {
    final design = ResinDesign.forLevel(10);
    final full = solved(design);
    final undone = full.undo();
    expect(undone.moves.length, design.total - 1);
    expect(undone.remaining.fold<int>(0, (a, b) => a + b), 1);
    final repaired = full.repair(1);
    expect(repaired.contents(1), isEmpty);
    expect(repaired.contents(0), full.contents(0));
    expect(repaired.remaining.fold<int>(0, (a, b) => a + b), design.capacity);
    expect(full.canPour(0, 0), isFalse);
  });

  test('La mezcla acepta ambos órdenes, pero no pigmentos incorrectos', () {
    final design = ResinDesign.forLevel(8);
    final expected = design.target[0][0];
    final exact =
        ResinBoard(design).pour(0, expected.last).pour(0, expected.first);
    expect(exact.layerCorrect(0, 0), isTrue);
    final bad = (expected.first + 1) % design.pigments;
    final wrong = ResinBoard(design).pour(0, expected.last).pour(0, bad);
    expect(wrong.layerCorrect(0, 0), isFalse);
    expect(
        ResinBoard.restore(design, [
          [-1, 0]
        ]).moves,
        isEmpty);
    expect(
        ResinBoard.restore(design, [
          [0, 999]
        ]).moves,
        isEmpty);
  });

  test('Guarda el borrador, avanza una sola vez y rechaza piezas incompletas',
      () async {
    SharedPreferences.setMockInitialValues({});
    final board = await ResinProgress.load();
    final draft = board.pour(0, board.design.target[0][0][0]);
    await ResinProgress.save(draft);
    expect((await ResinProgress.load()).contents(0), draft.contents(0));
    await expectLater(ResinProgress.complete(draft), throwsStateError);
    final complete = solved(board.design);
    await ResinProgress.save(complete);
    expect((await ResinProgress.complete(complete)).design.level, 2);
    expect((await ResinProgress.complete(complete)).design.level, 2);
    expect((await ResinProgress.load()).moves, isEmpty);
  });

  test('La habitación concede 25 monedas y una decoración sin duplicar',
      () async {
    SharedPreferences.setMockInitialValues({});
    final store = RoomStore();
    final before = await store.load();
    final board = solved(ResinDesign.forLevel(1));
    await ResinProgress.save(board);
    await ResinProgress.complete(board);
    final after = await store.load();
    expect(after.coins, before.coins + 25);
    expect(after.furniture.where((f) => f.kind == 'award_resin_1').length, 1);
    final item = after.furniture.firstWhere((f) => f.kind == 'award_resin_1');
    final placed = after.place(item.id, const RoomCell(1, 0), 0)!;
    expect(placed.valid, isTrue);
    await store.save(placed);
    final again = await store.load();
    expect(again.coins, after.coins);
    expect(again.furniture.where((f) => f.kind == 'award_resin_1').single.cell,
        const RoomCell(1, 0));
  });
}
