# PausaBox 2.6.1+16: preparación iOS

Este paquete actualiza el proyecto Flutter existente; no es una segunda app. Conserva `com.mariobautista.pausabox`, assets, juegos, rachas, versiones, firma Android y los identificadores Android. La configuración comercial de iOS requiere datos de tus cuentas. No subas certificados, claves `.p8` ni contraseñas al repositorio.

## 1. AdMob

En https://admob.google.com/ crea o selecciona PausaBox para **iOS**, no Android. Crea al menos un bloque recompensado y otro intersticial. Canicas y Portería pueden utilizar esos mismos bloques del formato correspondiente o bloques propios. Configura Privacidad y mensajes para las regiones donde proceda; si habilitas el mensaje IDFA/ATT, el texto de permiso ya existe en Info.plist. No se solicita ATT por separado. Rechazar ATT no debe impedir jugar. Usa dispositivos de prueba y no pulses anuncios reales. Asocia la ficha de App Store y verifica app-ads.txt cuando esté disponible. La disponibilidad de anuncios depende de AdMob y de la aprobación de la app.

## 2. App Store Connect

En https://appstoreconnect.apple.com/ registra PausaBox con el bundle ID `com.mariobautista.pausabox` (o usa la ficha existente). Acepta contratos de aplicaciones de pago y completa los datos fiscales/bancarios. Crea una suscripción autorrenovable de un mes en un grupo Premium. El ID sugerido es `pausabox_premium`; configura el precio más cercano a 30 MXN entre los niveles disponibles. El precio mostrado en la app viene de App Store. Si usas otro ID, configura `PAUSABOX_IOS_PREMIUM_ID`. Completa traducciones, captura para revisión y envía la primera suscripción junto a la primera versión que la incluye.

Para iOS, la app usa los derechos firmados de StoreKit 2 (`Transaction.currentEntitlements`), no preferencias locales ni tokens de Google. Comprueba el producto, vigencia, revocación y período de gracia firmado cuando aplica; vuelve a consultar al iniciar, al regresar y cada dos minutos. Restaurar compras es una acción explícita. No hay sincronización de Premium entre Google Play y Apple: no existe un sistema de cuentas compartidas. Android conserva la verificación de servidor original. La verificación local de StoreKit es apropiada para beneficios locales; un backend independiente sería necesario si se añade acceso multiplataforma o derechos alojados en servidor.

## 3. Privacidad y ficha de tienda

Publica una política de privacidad real en una URL pública HTTPS bajo tu control y configura esa misma URL en App Store Connect y en `PAUSABOX_PRIVACY_URL`. Debe describir almacenamiento local, Google Mobile Ads/UMP, datos de anuncios y opciones de privacidad, compras de Apple, contacto y conservación/eliminación aplicables. No hay banners en el proyecto original; se mantienen recompensados e intersticiales. Los builds iOS de este workflow conservan métricas locales pero no activan el envío de analítica remota ni el panel propietario. Si decides activar analítica remota, actualiza la política y el manifiesto, y nunca incluyas secretos de administración en el binario. El manifiesto propio solo cubre el código de PausaBox; revisa el informe de privacidad de Xcode y los manifiestos de los SDK para responder las declaraciones de App Privacy. Revisa la clasificación por edades, publicidad, derechos de contenidos y exportación de cifrado según los usos efectivos. Completa capturas para iPhone e iPad (el target conserva ambos), categoría Juegos, descripción, soporte, datos de revisión y EULA (Apple estándar por defecto).

## 4. Codemagic

Conecta el repositorio y configura la integración de App Store Connect con el nombre `Codemagic Seguridad Vial` (nombre actual en `codemagic.yaml`). Configura certificados de distribución/perfiles de App Store para el bundle ID. Crea el grupo de variables `pausabox_ios`:

| Variable | Valor |
| --- | --- |
| ADMOB_IOS_APP_ID | ID de la app iOS, con `~` |
| REWARDED_AD_UNIT_IOS | bloque recompensado iOS, con `/` |
| PAUSABOX_INTERSTITIAL_IOS_ID | bloque intersticial iOS, con `/` |
| CANICAS_REWARDED_IOS_ID | opcional, recompensado propio |
| GATE_INTERSTITIAL_IOS | opcional, intersticial propio |
| PAUSABOX_PRIVACY_URL | URL de privacidad real |
| PAUSABOX_IOS_PREMIUM_ID | opcional: `pausabox_premium` |
| PAUSABOX_TERMS_URL | opcional: EULA de Apple por defecto |
| APP_STORE_BUILD_NUMBER | número superior al último cargado en App Store Connect, 18 si el último cargado es 17; de otro modo usa el siguiente disponible |

El workflow `ios-testflight-prueba` compila un IPA firmado con IDs oficiales de prueba y lo sube a App Store Connect sin enviarlo a revisión comercial. Ejecuta solo las pruebas de diagnóstico seleccionadas; producción conserva todas las pruebas. La URL de privacidad se necesita también en pruebas si quieres probar compras. El workflow `ios-produccion` exige IDs reales y URL de privacidad, compila, analiza y ejecuta tests; sube a App Store Connect sin enviar a revisión ni publicar automáticamente. No ejecutes `flutter build ipa` directamente para producción: el script reemplaza el App ID nativo y valida el IPA. `Info.plist` conserva el ID oficial de muestra en el código fuente para que el desarrollo local no genere tráfico real por accidente. Los tests de producción no garantizan disponibilidad de anuncios ni aprobación de Apple. Si ya usaste número 16, asigna un número superior al último disponible. Para compilar manualmente en macOS, configura las variables y firma de Xcode y ejecuta `bash scripts/ios_build.sh production` o `bash scripts/ios_build.sh test`.

## 5. Prueba real antes de revisión

1. En TestFlight instala en iPhone y, si es posible, iPad. Prueba inicio en frío y en modo avión, volver del fondo, todos los minijuegos, música, notificaciones, rachas y guardado.
2. Prueba videos recompensados completos, cerrados antes de tiempo y sin conexión: solo se debe obtener el premio tras el callback de recompensa. Prueba intersticiales en pausas naturales, sin cambios en la frecuencia previa.
3. Prueba UMP en las regiones correspondientes, revoca consentimiento desde Inventario > Ajustes > Privacidad de anuncios y verifica que no se muestran anuncios precargados con la preferencia anterior. Prueba ATT si lo habilitaste en AdMob.
4. Usa la cuenta sandbox de Apple en TestFlight: contratar Premium, cerrar y reabrir, restaurar compras, cancelar, caducar, revocar y comprobar ausencia de anuncios y acceso a potenciadores. Si no hay producto disponible revisa el ID, el contrato de pago y el estado de la suscripción en App Store Connect.
5. Verifica en una versión comercial que el App ID y los bloques pertenecen a iOS, que no hay anuncios de prueba y que el SDK registra solicitudes válidas (sin pulsar anuncios propios). Revisa la ficha y envía manualmente a revisión.

## Referencias oficiales

- https://docs.flutter.dev/release/breaking-changes/uiscenedelegate
- https://developers.google.com/admob/ios/quick-start
- https://developers.google.com/admob/flutter/privacy
- https://developer.apple.com/documentation/storekit/transaction/currententitlements
- https://developer.apple.com/app-store/review/guidelines/
- https://docs.codemagic.io/yaml-quick-start/building-a-flutter-app/

Validación en este entorno: análisis de sintaxis Swift, Ruby, Bash y plist; validaciones del script de configuración mediante pruebas Python. No hay Flutter/Dart, CocoaPods ni Xcode disponibles en el entorno Linux: falta ejecutar `flutter analyze`, `flutter test`, compilar y probar en dispositivo iOS. El mínimo de iOS se elevó de 12 a 15 por StoreKit 2 y compatibilidad con toolchains actuales. No se modificaron assets ni código de mecánicas de juegos.
