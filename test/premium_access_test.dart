import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/services/ad_free_access.dart';

void main() {
  tearDown(AdFreeAccess.clear);

  test('Premium solo se activa con una vigencia verificada futura', () async {
    AdFreeAccess.setVerified(
      active: true,
      expiresAt: DateTime.now().toUtc().add(const Duration(days: 1)),
    );
    expect(await AdFreeAccess.isActive(), isTrue);

    AdFreeAccess.setVerified(
      active: true,
      expiresAt: DateTime.now().toUtc().subtract(const Duration(seconds: 1)),
    );
    expect(await AdFreeAccess.isActive(), isFalse);
  });

  test(
    'Un derecho revocado no activa Premium aunque conserve vencimiento',
    () async {
      AdFreeAccess.setVerified(
        active: false,
        expiresAt: DateTime.now().toUtc().add(const Duration(days: 30)),
      );
      expect(await AdFreeAccess.isActive(), isFalse);
    },
  );
}
