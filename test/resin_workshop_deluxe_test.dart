import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/resin_workshop/resin_art.dart';
import 'package:pausabox/games/resin_workshop/resin_finishing_page.dart';
import 'package:pausabox/games/resin_workshop/resin_model.dart';
import 'package:pausabox/games/resin_workshop/resin_finish_model.dart';

void main() {
  test('Cada pista consume una dosis compatible y termina los encargos', () {
    for (var level = 1; level <= 300; level++) {
      final design = ResinDesign.forLevel(level);
      var board = ResinBoard(design);
      for (var i = 0; i < design.total; i++) {
        expect(board.nextHint, isNotNull);
        final hint = board.nextHint!;
        expect(board.canPour(hint.chamber, hint.pigment), isTrue);
        board = board.pour(hint.chamber, hint.pigment);
        expect(board.firstIncorrectChamber, isNull);
      }
      expect(board.solved, isTrue);
      expect(board.nextHint, isNull);
    }
  });

  test('Una mezcla parcialmente equivocada se detecta antes de llenar la capa',
      () {
    final design = ResinDesign.forLevel(10);
    final bad = List.generate(design.pigments, (i) => i)
        .firstWhere((p) => !design.target[0][0].contains(p));
    final wrong = ResinBoard(design).pour(0, bad);
    expect(wrong.layerCompatible(0, 0), isFalse);
    expect(wrong.firstIncorrectChamber, 0);
    expect(wrong.nextHint, isNull);
    expect(wrong.undo().nextHint, isNotNull);
    expect(wrong.repair(0).firstIncorrectChamber, isNull);
  });

  test('Los cuatro moldes reciben correctamente toques en todos los sectores',
      () {
    for (var level = 1; level <= 20; level++) {
      final design = ResinDesign.forLevel(level);
      for (final size in [
        const Size(240, 240),
        const Size(340, 340),
        const Size(400, 400)
      ]) {
        for (var c = 0; c < design.chambers; c++) {
          final pt = ResinArt.chamberPoint(design, c);
          final screen = Offset(pt.dx * size.width / ResinArt.width,
              pt.dy * size.height / ResinArt.height);
          expect(ResinArt.hit(screen, size, design), c);
        }
        expect(ResinArt.hit(Offset.zero, size, design), isNull);
      }
    }
  });

  testWidgets('El acabado exige todos los puntos y el curado antes de entregar',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var board = ResinBoard(ResinDesign.forLevel(1)).autoDose(100);
    expect(board.solved, isTrue);
    bool? result;
    var cures = 0;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: FilledButton(
                    onPressed: () async {
                      result = await Navigator.of(context)
                          .push<bool>(MaterialPageRoute(
                              builder: (_) => ResinFinishingPage(
                                  board: board,
                                  play: (_) async {},
                                  cureOverride: () async {
                                    cures++;
                                    return 0;
                                  })));
                    },
                    child: const Text('Abrir'))))));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    var work = ResinFinishWork(1, board.design.chambers);
    for (final label in ['CURAR RESINA', 'PULIR PIEZA', 'ENTREGAR PIEZA']) {
      final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is FilledButton));
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      if (find.text('Modo accesible').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text('Modo accesible'));
        await tester.tap(find.text('Modo accesible'));
        await tester.pumpAndSettle();
      }
      for (var i = 0; i < work.tasks.length; i++) {
        final point = find.text('Tratar siguiente punto');
        await tester.ensureVisible(point);
        await tester.tap(point);
        await tester.pumpAndSettle();
      }
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      work = work.assist().advance();
    }
    expect(cures, 1);
    expect(result, isTrue);
  });
}
