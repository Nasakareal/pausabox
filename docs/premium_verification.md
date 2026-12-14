# Verificación de PausaBox Premium

En Android, la app solo activa Premium después de verificar la compra fuera del dispositivo. En iOS se verifican los derechos firmados de StoreKit 2 en el dispositivo; véase `IOS_PUBLICACION.md`.
Compila con `--dart-define=PREMIUM_VERIFICATION_URL=https://...` apuntando a un
endpoint HTTPS controlado por PausaBox.

La app envía un `POST` JSON con `productId`, `basePlanId`, `purchaseId`,
`transactionDate`, `source` y `verificationData`. En Android,
`verificationData` es el token de compra que el servidor debe consultar con
Google Play Developer API (`purchases.subscriptionsv2.get`). Las credenciales de
servicio de Google nunca deben incluirse en la app.

Una respuesta válida tiene este formato:

```json
{
  "active": true,
  "productId": "pausabox_premium",
  "basePlanId": "mensual",
  "expiresAt": "2027-01-04T18:00:00Z"
}
```

El servidor debe comprobar el paquete `com.mariobautista.pausabox`, producto,
plan, estado de pago, cancelación, renovación y fecha de vencimiento. Debe
rechazar tokens reutilizados por otra cuenta y procesar Real-time Developer
Notifications para mantener el estado de renovaciones, reembolsos y
vencimientos.
