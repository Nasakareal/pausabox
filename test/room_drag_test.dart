import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/main.dart';
import 'package:pausabox/room/room_scene.dart';
import 'package:pausabox/room/room_state.dart';
import 'package:pausabox/room/room_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Arrastrar, girar y rechazar una ubicación inválida conserva el guardado',
      (tester) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PausaBoxApp());
    await tester.pumpAndSettle();
    final scene = find
        .byWidgetPredicate((w) => w is CustomPaint && w.painter is RoomScene);
    RoomScene painter() =>
        tester.widget<CustomPaint>(scene).painter! as RoomScene;
    final rect = tester.getRect(scene);
    final projection = RoomProjection(rect.size, 4);
    final crate =
        painter().state.furniture.firstWhere((f) => f.kind == 'crate');
    final start = rect.topLeft + projection.bounds(crate).center;
    final delta = projection.point(1.5, 3.5) - projection.point(.5, 3.5);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(start + delta * .6);
    await tester.pump();
    await gesture.moveTo(start + delta);
    await tester.pump();
    expect(painter().dragged?.id, crate.id);
    expect(painter().dragCell, const RoomCell(1, 3));
    expect(painter().dragValid, isTrue);
    expect(tester.getRect(scene), rect);
    await gesture.up();
    await tester.pumpAndSettle();
    final store = RoomStore();
    expect(
        (await store.load()).furniture.firstWhere((f) => f.id == crate.id).cell,
        const RoomCell(1, 3));
    await tester.tap(find.text('Girar'));
    await tester.pumpAndSettle();
    final moved = painter().state.furniture.firstWhere((f) => f.id == crate.id);
    expect(moved.rotation, 1);
    expect(
        (await store.load())
            .furniture
            .firstWhere((f) => f.id == crate.id)
            .rotation,
        1);
    final nextStart = rect.topLeft + projection.bounds(moved).center;
    final blockedDelta =
        projection.point(1.5, 2.5) - projection.point(1.5, 3.5);
    final blocked = await tester.startGesture(nextStart);
    await blocked.moveTo(nextStart + blockedDelta * .6);
    await tester.pump();
    await blocked.moveTo(nextStart + blockedDelta);
    await tester.pump();
    expect(painter().dragCell, const RoomCell(1, 2));
    expect(painter().dragValid, isFalse);
    await blocked.up();
    await tester.pumpAndSettle();
    final saved = await store.load();
    expect(saved.furniture.firstWhere((f) => f.id == crate.id).cell,
        const RoomCell(1, 3));
    expect(saved.coins, 120);
    expect(tester.takeException(), isNull);
  });

  test('La computadora puede moverse y girar pero nunca guardarse', () {
    final room = RoomState.initial({});
    final moved = room.place(0, const RoomCell(1, 0), 1)!;
    expect(moved.furniture.first.rotation, 1);
    expect(moved.valid, isTrue);
    expect(moved.approach(moved.furniture.first), isNotNull);
    expect(moved.place(0, null, 0), isNull);
    expect(moved.place(0, moved.player, 0), isNull);
    expect(RoomState.fromJson(moved.toJson()).furniture.first.cell,
        const RoomCell(1, 0));
  });
}
