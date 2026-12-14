# Analitica privada de PausaBox

La app registra aperturas y eventos anonimos localmente. Para ver datos de
todos los usuarios en el panel privado, compila la version de produccion con:

```text
--dart-define=ANALYTICS_INGEST_URL=https://tu-servidor/events
--dart-define=ANALYTICS_DASHBOARD_URL=https://tu-servidor/dashboard
--dart-define=ANALYTICS_INGEST_TOKEN=token-de-ingreso
--dart-define=ANALYTICS_DASHBOARD_TOKEN=token-solo-de-tu-build
--dart-define=OWNER_DASHBOARD_PIN=un-pin-privado
```

El panel se abre manteniendo presionado **PausaBox** en la cabecera del
refugio. Sin `OWNER_DASHBOARD_PIN` no existe acceso al panel en la app.

## Contrato de ingreso

`POST /events` recibe JSON con `event`, `game`, `installId`, `occurredAt`,
`platform` y `values`. El servidor debe validar el bearer token, limitar
peticiones y agregar por evento/juego. `installId` es aleatorio y no contiene
informacion personal ni identificadores publicitarios.

## Contrato del panel

`GET /dashboard` responde solamente por HTTPS y con bearer valido:

```json
{
  "games": {"canicas": 120, "gatos": 85},
  "events": {
    "app_open": 210,
    "game_open": 205,
    "game_complete": 130,
    "rewarded_completed": 34,
    "interstitial_shown": 76,
    "interstitial_unavailable": 9
  }
}
```

No uses el token del panel en la version publica. La build de Play lleva solo
`ANALYTICS_INGEST_TOKEN`; instala en tu telefono una build de propietario con
`ANALYTICS_DASHBOARD_TOKEN` y `OWNER_DASHBOARD_PIN`. El PIN oculta el panel,
pero la seguridad real depende del token del servidor.
