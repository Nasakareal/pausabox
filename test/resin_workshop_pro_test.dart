import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/resin_workshop/resin_model.dart';
import 'package:pausabox/games/resin_workshop/resin_progress.dart';
import 'package:pausabox/games/resin_workshop/resin_finish_model.dart';
import 'package:pausabox/games/resin_workshop/resin_art.dart';
import 'package:pausabox/games/resin_workshop/resin_finishing_page.dart';
import 'package:pausabox/room/room_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Dosificador usa cantidades exactas y nunca excede la receta', () {
    for (var level = 1; level <= 300; level++) {
      final design = ResinDesign.forLevel(level);
      var board = ResinBoard(design);
      while (!board.solved) {
        final next = board.autoDose(6);
        expect(next.moves.length - board.moves.length, inInclusiveRange(1, 6));
        expect(next.remaining.every((n) => n >= 0), isTrue);
        expect(next.firstIncorrectChamber, isNull);
        board = next;
      }
      expect(board.moves.length, design.total);
      expect(identical(board.autoDose(6), board), isTrue);
    }
  });
  test(
      'Las tareas aumentan, el borde exige orden y las ayudas conservan el avance',
      () {
    for (var level = 1; level <= 100; level++) {
      final design = ResinDesign.forLevel(level);
      var work = ResinFinishWork(level, design.chambers);
      for (var stage = 1; stage <= 3; stage++) {
        expect(work.stage, stage);
        expect(work.tasks.length, greaterThanOrEqualTo(design.chambers * 2));
        expect(
            work.tasks.map((t) => t.index).toSet().length, work.tasks.length);
        expect(work.advance(), same(work));
        if (stage == 2) expect(work.treat(1), same(work));
        for (final task in work.tasks) {
          final pt = ResinArt.taskPoint(design, task);
          expect(ResinArt.silhouette(design.mold).contains(pt), isTrue);
        }
        work = work.treat(work.next!);
        expect(work.completed.length, 1);
        work = work.assist();
        expect(work.done, isTrue);
        expect(work.assisted, stage);
        work = work.advance();
      }
      expect(work.miss(7).stars, 1);
    }
  });
  test('Bono persistente y atómico: 25 base y 25 extra una sola vez', () async {
    SharedPreferences.setMockInitialValues({});
    final store = RoomStore();
    final before = await store.load();
    final board = ResinBoard(ResinDesign.forLevel(1)).autoDose(100);
    await ResinProgress.save(board);
    expect(await ResinProgress.claimBonus(1), isFalse);
    await ResinProgress.complete(board, stars: 2);
    final claims = await Future.wait(
        [ResinProgress.claimBonus(1), ResinProgress.claimBonus(1)]);
    expect(claims.where((v) => v).length, 1);
    expect(await ResinProgress.bonusCount(), 1);
    expect((await ResinProgress.grades())[1], 2);
    final room = await store.load();
    expect(room.coins, before.coins + 50);
    expect(room.earned, before.earned + 1);
    expect((await store.load()).coins, room.coins);
    final next = await ResinProgress.load();
    await ResinProgress.save(next.pour(0, next.design.target[0][0][0]));
    expect(await ResinProgress.bonusCount(), 1);
    expect(await ResinProgress.bonusAvailable(1), isFalse);
  });
  test('Migración Deluxe y pistas gratuitas limitadas sin perder partida',
      () async {
    SharedPreferences.setMockInitialValues(
        {ResinProgress.key: '{"level":5,"moves":[]}'});
    final board = await ResinProgress.load();
    expect(board.design.level, 5);
    expect(await ResinProgress.useHint(5), isTrue);
    expect(await ResinProgress.useHint(5), isTrue);
    expect(await ResinProgress.useHint(5), isFalse);
    final draft = board.autoDose(3);
    await ResinProgress.save(draft, error: true);
    expect((await ResinProgress.load()).moves.length, 3);
    expect(await ResinProgress.errors(), 1);
    expect(await ResinProgress.hintsUsed(), 2);
  });
  testWidgets('Cancelar una herramienta no completa las tareas',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final board = ResinBoard(ResinDesign.forLevel(1)).autoDose(100);
    var ads = 0;
    await tester.pumpWidget(MaterialApp(
        home: ResinFinishingPage(
            board: board,
            play: (_) async {},
            rewardedAd: () async {
              ads++;
              return false;
            })));
    final tool = find.text('Cámara de vacío · completar etapa');
    await tester.ensureVisible(tool);
    await tester.tap(tool);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver anuncio'));
    await tester.pumpAndSettle();
    expect(ads, 1);
    expect(find.text('0 / 6 tareas'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.ancestor(
                of: find.text('CURAR RESINA'),
                matching: find.byWidgetPredicate((w) => w is FilledButton)))
            .onPressed,
        isNull);
  });
}
