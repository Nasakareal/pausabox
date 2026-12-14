# PausaBox v6 — Corazones y anuncios recompensados

Actualización **encima de tu proyecto Flutter actual**, sin crear otro proyecto ni borrar recursos, progreso o música.

## Qué cambia

- 3 corazones por nivel; se conservan durante la partida y al cerrar la aplicación.
- Una X sobre la casilla correcta de un gato consume 1 corazón. Un gato fuera de su lugar consume 1 corazón.
- Las jugadas erróneas desaparecen: no se muestra ninguna casilla naranja o roja que revele la solución.
- La X sigue apareciendo inmediatamente. Para no castigar el primer toque de un doble toque, el juego confirma la X incorrecta tras 360 ms; si llega el segundo toque, se coloca el gato sin perder una vida.
- Arrastrar mantiene las X y consume como máximo 1 vida por gesto, aunque pase por varias casillas incorrectas.
- Cuando pierdes las tres vidas, puedes reiniciar el nivel con tres corazones (pierdes las marcas) o **ver voluntariamente un anuncio recompensado para recuperar los tres y mantenerlas**.
- La pista coloca un gato correcto solamente después de recibir una recompensa por anuncio.
- El juego sigue siendo offline; el anuncio requiere conexión. Si no hay anuncio, el juego puede seguir reiniciándose gratis.
- Los anuncios son **de prueba de Google**. No generan ingresos hasta conectar tus IDs reales de AdMob. La recompensa se entrega solo si Google confirma el evento de recompensa.
- Los anuncios recompensados solo son compatibles con Android e iOS. En Chrome y Windows se muestran los botones, pero los anuncios no se simulan ni se conceden recompensas ficticias.

## Instalar v6

Detén Flutter con Ctrl+C. En la terminal de VS Code:

```powershell
cd C:\Users\naasa\pausabox
Compress-Archive -Path .\lib,.\test,.\pubspec.yaml -DestinationPath .\respaldo_pausabox_v5.zip -Force
Expand-Archive -Path "$env:USERPROFILE\Downloads\PausaBox_Actualizacion_v6.zip" -DestinationPath . -Force
flutter pub add google_mobile_ads:^5.3.1
.\scripts\configurar_admob_pruebas.ps1
flutter pub get
flutter test
flutter run -d chrome
```

Si Windows bloquea el script de PowerShell, ejecuta **solo ese script** así:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\configurar_admob_pruebas.ps1
```

En Android verifica con `flutter run -d <id_del_telefono>`; puedes ver los dispositivos disponibles con `flutter devices`.

**Antes de publicar:** sustituye tanto los IDs de aplicación en `AndroidManifest.xml` / `Info.plist` como los IDs de unidad en `lib/services/rewarded_ads_mobile.dart` por los de tu propia cuenta AdMob. Configura consentimiento de anuncios y revisa las políticas de privacidad aplicables.

## Archivos incluidos

- `lib/games/cat_logic/cat_game_page.dart`
- `lib/games/cat_logic/cat_progress.dart`
- `lib/games/cat_logic/cat_lives.dart`
- `lib/services/rewarded_ads.dart`
- `lib/services/rewarded_ads_mobile.dart`
- `lib/services/rewarded_ads_stub.dart`
- `test/cat_lives_test.dart`
- `test/hearts_widget_test.dart`
- `scripts/configurar_admob_pruebas.ps1`

No sobrescribimos `pubspec.yaml`, `android/`, `ios/` ni `assets/` desde el ZIP. El script solo agrega los ID de AdMob de prueba si no existen.

## Verificación

Se agregaron pruebas de reglas de vidas, 3 corazones visibles y botones. No hay SDK Flutter en el entorno donde se creó el ZIP, así que la compilación y `flutter test` deben ejecutarse en tu computadora antes de publicar.
