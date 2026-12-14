import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/room/room_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Migra progreso anterior y sincroniza cada modo una sola vez', () async {
    SharedPreferences.setMockInitialValues(
        {'pb_v5_easy_unlocked': 2, 'pb_canicas_v1_unlocked': 4});
    final store = RoomStore();
    final first = await store.load();
    expect(first.coins, 170);
    expect(first.pendingBonus, 0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('pb_v5_easy_unlocked', 3);
    await prefs.setInt('pb_school_gate_v1_day', 2);
    await prefs.setInt('pb_hospital_gate_v1_day', 2);
    await prefs.setInt('pb_water_v1_level', 2);
    await prefs.setInt('pb_canicas_v1_unlocked', 5);
    final next = await store.load();
    expect(next.coins, 295);
    expect(next.earned, 5);
    expect((await store.load()).coins, 295);
    expect(prefs.getInt('pb_v5_easy_unlocked'), 3);
  });
  test('No borra un guardado ilegible', () async {
    SharedPreferences.setMockInitialValues({RoomStore.key: 'malformado'});
    final store = RoomStore();
    await expectLater(store.load(), throwsA(isA<FormatException>()));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(RoomStore.key), 'malformado');
  });
}
