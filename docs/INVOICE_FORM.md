# FAC-001 — Formulario y cálculo de factura 31/32 (parte 1)

Responsable: Esteban. Rama: `feature/fac-001-invoice-form` (base `develop`, `470f276`).

## 1. Alcance

Trello pone FAC-001 detrás de CLI-001 y PRO-001 (Charleny), que todavía no están en `develop`. Pero el contrato permite facturar sin los catálogos de clientes y productos: el cliente se escribe (`rnc_receptor`, `razon_social_receptor`) y cada producto también (`descripcion` + `precio_unitario`). Por eso la tarea se divide:

- **Parte 1 (esta):** formulario completo con el cliente y los productos escritos a mano, cálculo en el teléfono, comprobación con `POST /facturas/calcular`, listas de `GET /catalogos` y la ubicación de FAC-002.
- **Parte 2 (con CLI-001 y PRO-001):** elegir el cliente (`cliente_id`) y los productos (`producto_id`) de los catálogos. El formulario ya separa el cliente y las líneas, así que solo hay que añadir los selectores.

No se tocan `lib/features/clients` ni `lib/features/products`. No se emite nada: la emisión es FAC-003.

## 2. Criterios de aceptación (Trello)

| Criterio | Estado | Evidencia |
|---|---|---|
| Ambos tipos disponibles | ✅ | Selector 31 · Crédito fiscal / 32 · Consumo, con los nombres de `GET /catalogos` |
| Reglas por tipo verificadas | ✅ | 31: RNC (9 u 11 dígitos) y razón social. 32: cliente opcional, RNC obligatorio desde RD$250,000. Comprobadas con la API (§4) |
| Subtotales, ITBIS y total correctos antes de emitir | ✅ | Cálculo exacto en centavos con las reglas de la API y comparación con `POST /facturas/calcular` en cada cambio |
| Validación de cantidades | ✅ | Cantidad > 0, máximo 2 decimales y 99,999.99; precio ≥ 0; descuento ≤ cantidad × precio |
| Selección de cliente y productos de los catálogos | ⏳ Parte 2 | Depende de CLI-001 y PRO-001 |
| Evidencia | ✅ | Pruebas, prueba real de `calcular` y capturas del emulador (§9) |
| Revisión cruzada | ⏳ | Pendiente (Charleny) |

## 3. Requisitos

- **Mandato (módulo III, «Emitir factura»):** «Nueva factura 31 y 32: elegir cliente y productos, cantidades, ver totales antes de emitir (calcular), ubicación GPS real del teléfono…». Y en general: «use `GET /catalogos` para llenar listas (tipos, ITBIS, formas de pago…)».
- **OpenAPI 1.5.0:**
  - `POST /facturas/calcular` (matrícula o token): `{tipo_ecf, rnc_receptor?, cliente_id?, moneda?, items}` → `calculo` con `items[]` (`subtotal`, `itbis`), `descuentos`, `gravado_18`, `gravado_16`, `exento`, `subtotal`, `itbis_18`, `itbis_16`, `total_itbis`, `total`, `envio_dgii`, `valida_para_emitir` y `avisos`. No llega a la DGII ni consume NCF.
  - `Item`: `descripcion` + `precio_unitario` **o** `producto_id`; `cantidad` (obligatoria), `tasa_itbis` (18, 16 o 0), `descuento`, `bien_servicio` (1 bien, 2 servicio), `unidad_medida` (47 por defecto).
  - `FacturaNueva`: además `razon_social_receptor`, `direccion_receptor`, `tipo_pago` (1 contado, 2 crédito), `forma_pago` (1–8), `notas`, `uid`, `latitud` y `longitud`.
  - `GET /catalogos` (matrícula o token): `tipos_ecf`, `tipos_pago`, `formas_pago`, `tasas_itbis`, `bien_servicio`, entre otros.

## 4. Reglas comprobadas con la API

El 7 de diciembre de 2026 se hicieron 9 llamadas con la matrícula (`curl`), ninguna de emisión: `GET /catalogos` y 8 cálculos.

| Caso | Respuesta de la API | Regla |
|---|---|---|
| 1 × 40.00 con `descuento: 5` | subtotal 35.00 | El descuento es un **monto** de la línea, no un porcentaje |
| 2.5 × 10.01 − 1.50 (16 %) | subtotal 23.53, ITBIS 3.76 | Subtotal = cantidad × precio − descuento, **redondeado al centavo** (mitades hacia arriba) |
| 0.5 × 0.05 (18 %) | subtotal 0.03, ITBIS **0.01** | El ITBIS sale del subtotal **ya redondeado** (sin redondear daría 0.00) |
| Tres líneas (18 %, exento, 16 %) | subtotal 158.52, ITBIS 21.76, total 180.28 | Totales = suma de las líneas; total = subtotal + ITBIS |
| 31 sin `rnc_receptor` | 200, `valida_para_emitir: false`, aviso «e-CF 31 requiere rnc_receptor y razon_social_receptor.» | |
| 31 con `rnc_receptor` (con o sin razón social) | `valida_para_emitir: true` | `calcular` no valida la razón social: la valida el formulario |
| 32 de 354,000.00 sin RNC | aviso «Factura 32 de RD$250,000 o más requiere rnc_receptor.», envío «e-CF completo» | Umbral sobre el total |
| 32 normal | envío «RFCE (resumen factura consumo)» | |
| `cantidad: 0` | **422** «Item #1: cantidad > 0 y precio_unitario >= 0» | |
| `descuento` mayor que cantidad × precio | **422** «Item #1: el descuento supera el monto» | |

## 5. Arquitectura

```
lib/features/invoices/
├── domain/
│   ├── decimal_amount.dart              lectura y formato de montos (centavos) y cantidades (centésimas)
│   ├── entities/
│   │   ├── invoice_type.dart            31/32 y bien/servicio
│   │   ├── invoice_line.dart            línea escrita a mano y límites (InvoiceLimits)
│   │   ├── invoice_draft.dart           datos de la factura sin la ubicación
│   │   ├── invoice_totals.dart          totales y resultado de calcular
│   │   └── invoice_catalogs.dart        listas de GET /catalogos
│   ├── repositories/invoice_repository.dart
│   └── services/
│       ├── invoice_calculator.dart      cálculo exacto (reglas de §4)
│       ├── invoice_validator.dart       reglas por tipo y validación de campos
│       └── invoice_reconciliation.dart  comparación teléfono ↔ API
├── data/
│   ├── models/                          solicitudes (calcular y FacturaNueva) y lectura de respuestas
│   ├── datasources/invoice_remote_data_source.dart
│   └── repositories/invoice_repository_impl.dart
├── application/
│   ├── invoice_providers.dart           repositorio, espera del cálculo y catálogos (invoiceCatalogsProvider)
│   └── invoice_form_controller.dart     invoiceFormControllerProvider (autoDispose)
└── presentation/
    ├── invoice_routes.dart              /facturas/nueva
    ├── screens/invoice_form_screen.dart
    └── widgets/                         editor de líneas, totales y comprobación con la API
```

**Montos exactos:** los montos se guardan en centavos y las cantidades en centésimas (`int`). Con eso el cálculo coincide al centavo con la API y no arrastra los errores de `double`.

**`InvoiceFormController`:**

- Recalcula los totales del teléfono con cada cambio.
- Tras un cambio que altera el cálculo (tipo, RNC con formato válido o productos), espera **800 ms** y pide `POST /facturas/calcular`. Escribir la razón social, la dirección, el pago o las notas no genera solicitudes; tampoco un RNC incompleto.
- Si el formulario cambia mientras la API responde, esa respuesta se descarta y se pide la del estado nuevo.
- Sin reintentos automáticos: tras un error, «Reintentar» o el siguiente cambio. Tras un 429, el cliente compartido bloquea las solicitudes hasta que vence `Retry-After`.
- `readyToIssue`: sin problemas locales y con la API confirmando `valida_para_emitir`. Si los montos no coinciden, se muestran las diferencias: al emitir mandan los de la API, que es la que genera el e-CF.
- Es `autoDispose`: la factura no queda en memoria al salir de la pantalla.

**Catálogos (`invoiceCatalogsProvider`):** una sola solicitud mientras la aplicación está abierta. Solo se usan los tipos 31 y 32 y las tasas del contrato. Si fallan, la pantalla muestra el error y «Reintentar».

**Autenticación:** `ApiAuthMode.matriculaOrSession`. Con sesión se envía el token, así las llamadas quedan a nombre del usuario en la bitácora; un 401 cierra la sesión como en el resto de la app.

**Para FAC-003:** `InvoiceRequest.issue(draft)` devuelve los campos de `FacturaNueva` sin la ubicación:

```dart
final state = ref.read(invoiceFormControllerProvider);
if (!state.readyToIssue) return;
final location = await ref.read(locationControllerProvider.notifier).obtain();
if (location == null) return;
final body = {...InvoiceRequest.issue(state.draft), ...location.toRequestFields()};
```

## 6. Pantalla

Acceso: pestaña **Facturas → «Nueva factura»** (provisional hasta que HIS-001 ocupe la pestaña con la lista). Reemplaza al botón «Comprobar ubicación (GPS)» de FAC-002; la pantalla de comprobación se eliminó porque la tarjeta de ubicación ya está en el formulario.

Secciones:

1. **Tipo de comprobante:** 31 · Crédito fiscal / 32 · Consumo.
2. **Cliente:** RNC o cédula (admite guiones), razón social y dirección, con la obligatoriedad según el tipo.
3. **Productos y servicios:** lista con cantidad × precio, ITBIS, descuento y subtotal; tocar una línea la edita, el icono la elimina. El editor (hoja inferior) muestra el subtotal y el ITBIS mientras se escribe.
4. **Totales:** descuentos, gravado por tasa, exento, subtotal, ITBIS por tasa y total, más la comprobación con la API: «Calculando…», «La API confirma los totales», diferencias, tipo de envío a la DGII, avisos o error con «Reintentar».
5. **Pago:** tipo y forma de pago (catálogo) y notas.
6. **Ubicación de la factura** (FAC-002): se pide al abrir el formulario.
7. **Antes de emitir:** lo que falta, o «Los datos están completos y la API confirmó los totales».

## 7. Decisiones

- **El teléfono calcula y la API confirma.** El total se ve al instante sin depender de la red, y `calcular` (lo que pide el mandato) verifica cada estado del formulario.
- **Límites:** descripción 80 caracteres (`NombreItem` del e-CF y `ProductoNuevo.nombre`), razón social 150 y dirección 100 (e-CF), notas 250. Cantidad hasta 99,999.99 y precio hasta RD$9,999,999.99 por línea: decisión del proyecto para que el cálculo en enteros no se desborde.
- **Separador decimal:** se acepta punto o coma (el teclado numérico de Android en español puede mostrar la coma). No se aceptan separadores de miles: «1,234» sería ambiguo.
- **Unidad de medida:** no se envía; la API usa 47 (Unidad).
- **RNC:** solo se comprueba el formato. La consulta a la DGII (`GET /rnc/{rnc}`) pertenece a CLI-001.

## 8. Pruebas

En el PC (API y GPS simulados):

```powershell
flutter test test/features/invoices test/app/invoice_form_app_test.dart test/app/location_app_test.dart
```

Prueba real de `GET /catalogos` y `POST /facturas/calcular` (2 solicitudes, sin emitir):

```powershell
$env:API_TEST_MATRICULA = '<matrícula>'; flutter test test/features/invoices/data/invoice_live_test.dart
```

En Android (GPS real, API simulada), con el permiso concedido (`adb shell pm grant com.example.facturacion_electronica android.permission.ACCESS_FINE_LOCATION`):

```powershell
flutter test integration_test/android_invoice_form_test.dart -d emulator-5554
```

## 9. Resultados

Fecha: 7 de diciembre de 2026.

| Tipo | Dónde | API / GPS | Resultado |
|---|---|---|---|
| Unitarias, de controlador y de widget | PC | Simulados | **58 nuevas** (dominio 21, datos 12, controlador 14, app 11); batería completa: **334 aprobadas** (276 previas + 58), 5 omitidas (pruebas reales) |
| `invoice_live_test` | PC | **API real** (matrícula) | Aprobada: 2 solicitudes. `GET /catalogos`: 2 tipos, 8 formas de pago, tasas 18/16/0. `POST /facturas/calcular` de tres líneas: subtotal 158.52, ITBIS 21.76, total 180.28, RFCE, válida; **sin diferencias** con el teléfono |
| `android_invoice_form_test` | Emulador `Pixel_7_Pro`, Android 17 | API simulada, GPS **real** | Aprobada: dos líneas (una con descuento, otra exenta), total 412.10 sin diferencias, comprobación con la API, ubicación real y pendientes de la 31 |
| `android_location_test` (ahora dentro del formulario) | Emulador | GPS real / apagado | Aprobadas (ver `docs/LOCATION_MODULE.md` §8) |
| Teléfono físico | — | — | **PENDIENTE** |

**Emulador sobrecargado:** la PC tenía casi toda la memoria comprometida y la primera ejecución tardó más de una hora en compilar; el sistema Android del emulador se cayó. Tras reiniciarlo con 2 GB:

- La primera ejecución del formulario falló porque la hoja del editor seguía cerrándose: la prueba ahora espera a que desaparezca en lugar de una pausa fija.
- La segunda aprobó, pero Android registró un ANR al arrancar (CPU del emulador al 85 %; el hilo de la app ejecutaba código, no estaba bloqueado) y el diálogo tapó las capturas. Con el emulador ya estable, la tercera aprobó sin ANR; el script ahora marca si hay un diálogo ANR en cada captura.
- No se cambió código de la app por estos fallos.

**Llamadas a la API:** 9 de exploración con `curl` (§4) y 2 de la prueba real. Ninguna emisión.

Capturas (no versionadas) en `build/evidencias/fac-001/`:

1. Formulario cargando los catálogos. (La captura de la pestaña Facturas salió tarde por la lentitud del emulador; la prueba sí comprueba el botón «Nueva factura».)
2. Formulario vacío: tipo 32, cliente y productos.
3. Editor de un servicio exento con la vista previa (subtotal 300.00, ITBIS 0.00).
4. Dos líneas agregadas: 2 × 50.00 − 5.00 = 95.00 con ITBIS 18 % y 300.00 exento.
5. Total 412.10, «La API confirma los totales», ubicación obtenida y pendientes de la factura 31.
6. Tarjeta de ubicación obtenida dentro del formulario.
7. Ubicación desactivada dentro del formulario: mensaje, «Activar ubicación» y «Reintentar».

## 10. Limitaciones

- Cliente y productos escritos a mano hasta CLI-001 y PRO-001.
- Sin emisión (FAC-003), borradores ni moneda extranjera (opcionales).
- Sin teléfono físico: el formulario se probó en el emulador.
