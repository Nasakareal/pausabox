# Rachas y biblioteca compacta

- Una acción real en cualquiera de los minijuegos registra el día local. No exige ganar ni completar el nivel. Abrir la aplicación o un menú no cuenta.
- Al volver al catálogo o refugio se sincronizan los días pendientes y se añaden automáticamente los muebles al inventario. El estado y los premios se guardan juntos; no se duplican por volver a abrir la app.
- Si se omite un día, la racha vuelve a 1 con la siguiente jugada. Conserva muebles y récord. Desde el día 15 se repite el premio de mayor valor. Si el inventario está lleno se entrega su precio en monedas.
- Conserva el regalo diario anterior de 100 monedas.
- Biblioteca compacta: dos columnas en móvil, hasta cuatro en pantallas anchas. Próximos juegos plegados.
- Rachas locales, sin servidor ni protección completa frente a manipulación del reloj.
- Pruebas agregadas en test/daily_streak_test.dart; Flutter/Dart no están instalados en el entorno de edición, por lo que deben ejecutarse localmente.

## Premios
1. Cactus (55 monedas)
2. Tapete tejido (90 monedas)
3. Lámpara de pie (120 monedas)
4. Librero (160 monedas)
5. Cama sencilla (180 monedas)
6. Refrigerador (220 monedas)
7. Estufa (260 monedas)
8. Televisión retro (300 monedas)
9. Silla gamer (320 monedas)
10. Sofá de dos plazas (420 monedas)
11. Consola moderna (450 monedas)
12. Acuario (480 monedas)
13. Máquina recreativa (650 monedas)
14. Piano de cola (720 monedas)
15. Trofeo dorado (950 monedas)