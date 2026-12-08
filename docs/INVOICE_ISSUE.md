# FAC-003 — Emisión y estado DGII

Responsable: Esteban. Rama: `feature/fac-003-emission` (base `develop`, `29a7a9a`).

## 1. Alcance

Emitir la factura del formulario de FAC-001 con la ubicación de FAC-002 y seguir su estado en la DGII TesteCF. El cliente y los productos siguen escritos a mano hasta la parte 2 de FAC-001 (CLI-001 ya está en `develop`; PRO-001 no).

## 2. Contrato (OpenAPI 1.5.0)

- **`POST /facturas`** (token de sesión): cuerpo `FacturaNueva`. `latitud` y `longitud` obligatorias. `uid` opcional (máx. 40): **evita duplicados si se reintenta la misma factura**. Respuestas: `201 {ok, factura}`, 401, 422, 429, `502` (error con la DGII) y `503` (empresa o certificado sin configurar). Firma el e-CF, lo envía a la DGII y **consume un NCF**.
- **`GET /facturas/{id}/estado`** (token de sesión): `{ncf, track_id, estado_dgii, nombre_estado, cambio, es_final, mensaje_dgii, consultado_en, sugerencia}`. Las 31 quedan primero `enviado`: consultar «cada pocos segundos hasta `es_final: true`».
- **Límites:** emitir, 10 por minuto y 200 por día. El contrato indica que consultar `/estado` cada 3 s está dentro del límite general (120 por minuto).
- `estado_dgii`: `enviado`, `aceptado`, `aceptado_obs`, `rechazado`.

## 3. Flujo

1. El botón **«Emitir factura»** solo se activa con `readyToIssue` (formulario completo y totales confirmados por `calcular`).
2. Diálogo de confirmación con tipo, cliente y total de la API: la emisión usa un NCF y no se puede borrar. «Revisar» cancela sin enviar nada.
3. `InvoiceIssueController.issue()`:
   - Obtiene la ubicación con `locationControllerProvider.notifier.obtain()`; si devuelve `null`, **no envía** y pide revisar la tarjeta de ubicación.
   - Envía `InvoiceRequest.issueBody(draft, location, uid)` = `issue(draft)` + `toRequestFields()` + `uid`.
   - Mientras emite, el formulario no se puede modificar y el botón no admite un segundo envío.
4. Si la API responde, se abre **«Factura emitida»** (`/facturas/emitida`) en lugar del formulario: NCF, tipo, cliente, subtotal, ITBIS, total y estado DGII (icono, color y texto).
5. Si el estado no es final, `InvoiceStatusController` consulta `/estado` **cada 3 s**.

## 4. Decisiones

- **`uid` ligado al contenido de la factura.** Se genera (32 caracteres hexadecimales, `Random.secure`) la primera vez que se emite y se conserva mientras la factura no cambie. Si un envío falla después de llegar al servidor (corte de red, 502), «Emitir factura» de nuevo devuelve la misma factura en lugar de crear otra. Si el usuario cambia la factura, el `uid` cambia: reutilizarlo devolvería la factura anterior.
- **Sin reintentos automáticos de la emisión.** Cada envío consume un NCF y cuenta en el límite de 10 por minuto. Tras un error se muestra el mensaje de la API; tras un 429, el cliente compartido bloquea las solicitudes hasta `Retry-After`.
- **Se acepta `200` además de `201`** por si la API devuelve con `200` la factura ya emitida con el mismo `uid` (el contrato no lo documenta).
- **Consulta del estado:** como máximo 40 consultas (unos 2 minutos). Se detiene con `es_final`, ante cualquier error (sin bucles) o al salir de la pantalla (`autoDispose`). Después queda «Consultar de nuevo», que reinicia el contador.
- **Montos de la factura emitida:** se muestran los que devuelve la API, que es la que genera el e-CF.
- **Factura 32 menor de RD$250,000:** se envía como resumen RFCE; si la API ya devuelve un estado final, no se consulta.
- PDF, compartir y la lista de facturas son de HIS-001 y HIS-002 (Charleny).

## 5. Archivos

```
lib/features/invoices/
├── domain/entities/issued_invoice.dart          IssuedInvoice, DgiiStatus e InvoiceStatusCheck
├── domain/repositories/invoice_repository.dart  issue() y checkStatus()
├── data/models/invoice_request.dart             issueBody(): campos + ubicación + uid
├── data/models/issued_invoice_model.dart        lectura de la factura y del estado
├── data/datasources/invoice_remote_data_source.dart
├── application/invoice_issue_controller.dart    invoiceIssueControllerProvider (autoDispose) y uid
├── application/invoice_status_controller.dart   invoiceStatusControllerProvider (family, autoDispose)
└── presentation/
    ├── invoice_routes.dart                      /facturas/emitida
    ├── screens/invoice_form_screen.dart         botón, confirmación y errores
    └── screens/invoice_issued_screen.dart       resultado y estado DGII
```

## 6. Pruebas

En el PC (API y GPS simulados, sin emitir):

```powershell
flutter test test/features/invoices test/app/invoice_issue_app_test.dart
```

| Archivo | Qué cubre |
|---|---|
| `test/features/invoices/data/invoice_issue_repository_test.dart` | Cuerpo de `POST /facturas` (campos, ubicación, `uid`, token), 201 y 200, respuesta inválida, 422, 502, 503, 429 sin reenvío, conexión; `/estado` (token, lectura, inválido, 404); `DgiiStatus` |
| `test/features/invoices/application/invoice_issue_controller_test.dart` | No emite sin `readyToIssue` ni sin ubicación; `uid` igual al reintentar y distinto si cambia la factura; sin doble envío; 429 sin reintento; consulta del estado hasta el final, rechazo, error, máximo de consultas y salida de la pantalla |
| `test/app/invoice_issue_app_test.dart` | Botón desactivado; confirmar y ver el NCF; «Revisar»; error 502 y reintento con el mismo `uid`; sin ubicación; 31 enviada hasta aceptada con observaciones; «Nueva factura» |

No hay prueba real automática de la emisión: cada ejecución consumiría un NCF.

### Prueba real (7 de diciembre de 2026, autorizada por Esteban)

Emulador `Pixel_7_Pro` con la cuenta de pruebas, una sola emisión de cada tipo, sin reintentos. La ubicación fue la que entrega el emulador (no la de un teléfono físico).

| Tipo | Cliente | Montos | Llamadas | NCF | Estado DGII |
|---|---|---|---|---|---|
| 32 Consumo | Consumidor final | 100.00 + ITBIS 18.00 = 118.00 | `POST /facturas/calcular` 200, `POST /facturas` 201 | `E320000002032` | Aceptada (final en la respuesta de emisión; no hizo falta consultar `/estado`) |
| 31 Crédito fiscal | EMPRESA EJEMPLO SRL, RNC 131880681 (ejemplo del contrato) | 100.00 + ITBIS 18.00 = 118.00 | `POST /facturas/calcular` 200, `POST /facturas` 201, `GET /facturas/{id}/estado` 200 | `E310000002013` | Aceptada (la primera consulta de `/estado` devolvió el estado final y la consulta se detuvo) |

Pendiente: comprobar ambas en «Llamadas al API» del portal del estudiante.

Observación: al cerrar el diálogo de confirmación o la hoja de producto, el foco vuelve al último campo de texto y el teclado aparece un instante. No afecta la emisión.
