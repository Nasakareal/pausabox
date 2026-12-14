# Auditoria PausaBox 2.6.0

## Diagnostico de negocio

La captura de AdMob muestra 453 solicitudes, 119 impresiones y MXN 10.58 en
siete dias, con eCPM de MXN 88.87. La perdida no viene del precio del anuncio:
las impresiones bajaron 69.72%. Con 73 dispositivos activos al mes, hubo cerca
de 1.6 impresiones por usuario en una semana. Para aproximarse a MXN 10 diarios
con el mismo eCPM hacen falta unas 790 impresiones semanales (6.6 veces mas),
sin destruir retencion.

La aplicacion no tenia eventos de producto. No era posible distinguir falta de
sesiones, pocas victorias, baja disponibilidad del anuncio o preferencia por un
juego. La version 2.6.0 registra aperturas, finales, recompensados,
intersticiales mostrados e intersticiales no disponibles.

## Cambios aplicados por juego

| Juego | Hallazgo | Cambio 2.6.0 |
|---|---|---|
| Canicas | Intersticial solo en victorias 5/10; demasiados poderes iniciales; retroceso de hasta 8 s; niveles simples lentos | Intersticial por victoria organica; se omite tras recompensado; una ayuda inicial sin retroceso; retroceso maximo 3.4 s y dos bolas ocultas; menos poderes; mas densidad y ritmo en camino unico |
| Gatos | Solo monetizaba al perder vidas o pedir ayuda | Intersticial cada dos niveles terminados; recompensado reciente lo sustituye |
| Gota a Gota | Recompensa util, pero victoria sin monetizacion | Intersticial cada dos niveles; exclusion tras recompensa |
| Porteria | Cadencia cada tres dias correcta, pero ID Android productivo vacio en compilacion normal | ID productivo de respaldo y telemetria de jornada/anuncio |
| Hospital | Sin monetizacion | Intersticial cada dos turnos completos |
| Pintura Pop | Recompensado para recuperacion/espacio, sin pausa organica | Intersticial cada dos lienzos; exclusion tras recompensa |
| Legion Rush | Ya tenia recompensa y pausa cada tres niveles | Se conserva la cadencia y se anade medicion de victorias/anuncios |
| Taller de Resina | Herramientas recompensadas, sin monetizacion de victorias organicas | Intersticial cada dos entregas; exclusion tras herramienta recompensada |
| Oceano voraz | Solo revive recompensado; control directo rigido, objetivos largos y poca variedad de riesgo/recompensa | Intersticial cada dos misiones; exclusion tras revive; direccion con aceleracion y frenado, camara anticipada, objetivos mas breves, rachas Frenesi, embestida durante impulso y atlas nuevo de peces |
| Coartada | Solo pista recompensada; el jugador nuevo saltaba los 24 casos clasicos y empezaba en un especial grande; permitia posiciones contrarias a las declaraciones | Intersticial cada dos casos; exclusion tras pista; inicio real en el tutorial 4x4, validacion inmediata de declaraciones y atlas nuevo de 12 sospechosos |

## Experiencia y retencion

- La biblioteca moderna con portadas, progreso y tarjetas responsivas ya
  existia, pero el refugio abria el modo terminal. Ahora es la experiencia
  predeterminada.
- Los intersticiales solo aparecen en cortes naturales y nunca esperan a que
  cargue una red. Si no hay anuncio precargado, el usuario continua.
- Un recompensado ganado en los tres minutos anteriores sustituye al siguiente
  intersticial. Esto evita cobrar dos veces la misma sesion y protege retencion.
- Premium sigue eliminando todos los anuncios.
- Coartada conserva sus reglas logicas reales, casos de solucion unica, ayudas
  deductivas y acusacion final; ahora la curva empieza en 4x4 en lugar de
  arrojar al usuario al primer expediente especial.
- Oceano ahora tiene inercia controlable, camara con anticipacion, objetivos
  mas cortos y una racha de Frenesi que convierte el impulso en una decision
  ofensiva, no solo en movimiento.

## Panel privado

Mantener presionado `PausaBox` en el refugio abre el PIN del propietario. El
panel ordena juegos por aperturas y muestra activos, finalizacion,
intersticiales y recompensados. La build publica no debe llevar PIN ni token de
panel. El backend Cloudflare Worker/D1 esta en `backend/analytics-worker`.

## Riesgos pendientes antes de produccion

1. Crear una unidad intersticial nueva en AdMob y pasarla como
   `PAUSABOX_INTERSTITIAL_ANDROID_ID`; el respaldo actual permite funcionar,
   pero una unidad separada facilita comparar formatos.
2. Desplegar el Worker, aplicar `schema.sql` y configurar las URLs/tokens. Sin
   backend el panel muestra solo el dispositivo actual.
3. La configuracion iOS aun usa IDs de prueba y no debe publicarse asi. Android
   si tiene IDs productivos.
4. Medir siete dias antes de endurecer mas la frecuencia. Criterio: si las
   aperturas por activo o la finalizacion caen mas de 10%, volver los juegos de
   cada dos victorias a cada tres; no aumentar anuncios a ciegas.
