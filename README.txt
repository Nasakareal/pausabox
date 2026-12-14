PausaBox 6.1: corrección de navegación tras anuncios de corazones

Causa: el anuncio se abría con el diálogo de "Sin corazones" todavía en la pila de navegación; al terminar, un Navigator.pop() ejecutado desde ese contexto podía cerrar la pantalla del juego en vez del diálogo.

Corrección: se cierra solamente el diálogo ANTES de mostrar el anuncio recompensado. Al recibir la recompensa, el jugador sigue en el mismo tablero, con el avance y 3 vidas. Si el anuncio falla o se cancela, vuelve a salir la ventana de corazones para reiniciar o intentarlo otra vez. Las pistas no cambian.

Contenido: únicamente lib/games/cat_logic/cat_game_page.dart y test/rewarded_navigation_test.dart.

Instalar en PowerShell desde C:\Users\naasa\pausabox:
  Expand-Archive -Path "$env:USERPROFILE\Downloads\PausaBox_Parche_6_1.zip" -DestinationPath . -Force
  flutter test
  flutter run -d <ID_DE_TU_TELEFONO>

Para ver el ID del teléfono: flutter devices
Este entorno no tiene el SDK Flutter; la ejecución y las pruebas deben confirmarse en tu equipo.
