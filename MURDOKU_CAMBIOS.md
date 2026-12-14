# Coartada / Murdoku — revisión de jugabilidad

- Se reescribieron las declaraciones de los 27 expedientes. No se utilizan coordenadas ni direcciones cardinales como pistas. Las declaraciones hablan de habitaciones, mobiliario cercano, muebles ocupados y exclusividad de habitación o mueble.
- El motor comprueba las declaraciones individuales y las restricciones entre personas. Estar junto a un objeto exige proximidad ortogonal en la misma habitación. La exclusividad se aplica a todos los personajes, incluida la víctima.
- Los 27 casos tienen exactamente una solución y permiten colocar a todos los sospechosos mediante deducciones de candidato único antes de revelar a la víctima. El verificador independiente se ejecuta con `python tools/verify_coartada.py`.
- Se sustituyeron la silla y los retratos por sprites originales frontales y se añadió una cama ocupable. La pulsación prolongada de cualquier casilla muestra su habitación y mobiliario.
- El modo infinito reutiliza las 27 plantillas, permuta sospechosos y transforma el plano mediante rotaciones/reflejos. No es un generador de planos inéditos.
- Se conserva el progreso de casos completados; se reinician los tableros antiguos en curso porque sus pistas y muebles cambiaron.
- Se actualizaron las pruebas Flutter. El entorno de edición no dispone de Flutter/Dart, por lo que no se ejecutó `flutter test` ni se compiló un APK. En el equipo de desarrollo, ejecutar `flutter pub get`, `flutter analyze` y `flutter test test/coartada_test.dart`.

## Ajustes de interfaz y finalización

- El último personaje colocado activa la comprobación automáticamente. Si el tablero es correcto, se guarda el resultado sin pedir una acusación; si es incorrecto, se informa sin borrar fichas. Se conserva un botón de comprobación manual.
- Los nombres de habitación quedan dentro de una sola casilla, con prioridad visual para las notas y los personajes, y se reubican según las casillas libres.
- El botón de silla junto al cronómetro abre el catálogo de objetos del caso con sprites, coordenadas, habitaciones y distinción entre muebles ocupables y obstáculos. El cronómetro se pausa mientras se consulta.
- No se cambian casos, reglas, sprites ni claves de persistencia en esta revisión.
- Se agregaron pruebas de interfaz para el catálogo, el resultado automático y la comprobación incorrecta. No se ejecutaron: el entorno no dispone de Flutter ni Dart.
