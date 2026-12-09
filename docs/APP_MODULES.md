# Módulos de la aplicación completa

Productos, FAC-001 parte 2, «Mis facturas», adjuntos, dashboard, noticias, foro y perfil. Se implementaron el 8 de diciembre de 2026 por encargo de Esteban, que autorizó también las tarjetas de Charleny. Contrato: OpenAPI 1.5.0.

## 1. Navegación

`MainShell` tiene cinco pestañas: **Dashboard**, **Facturas**, **Clientes**, **Productos** y **Perfil**.

| Ruta | Pantalla | Archivo |
|---|---|---|
| `/facturas/nueva` | Formulario (FAC-001) | `invoices/presentation/screens/invoice_form_screen.dart` |
| `/facturas/emitida` | Resultado de la emisión (FAC-003), con «Ver PDF y compartir» | `invoice_issued_screen.dart` |
| `/facturas/detalle/:facturaId` | Detalle, compartir y adjuntos | `invoice_detail_screen.dart` |
| `/facturas/detalle/:facturaId/pdf` | Visor del PDF | `invoice_pdf_screen.dart` |
| `/facturas/mapa` | Mapa de facturas (`extra`: id que se enfoca) | `invoice_map_screen.dart` |
| `/facturas/verificar` | Verificación por NCF o QR | `invoice_verify_screen.dart` |
| `/productos/nuevo`, `/productos/:productoId/editar` | Formulario de producto (`extra`: `Product`) | `products/presentation/screens/product_form_screen.dart` |
| `/noticias`, `/noticias/:noticiaId` | Noticias y detalle | `news/presentation/news_screens.dart` |
| `/foro`, `/foro/preguntar`, `/foro/pregunta/:preguntaId` | Foro | `forum/presentation/forum_screens.dart` |
| `/empresa` | Mi empresa: datos y logo de los PDF (EXT-001) | `company/presentation/company_screen.dart` |
| `/tasas` | Tasas de cambio y conversor (EXT-001) | `rates/presentation/rates_screen.dart` |

El Perfil agrupa los accesos a Noticias, Videos, Foro, Mapa, Verificar, Mi empresa, Tasas de cambio, Cambiar contraseña y Cerrar sesión. El Dashboard tiene accesos rápidos a Facturar, Mapa, Noticias, Foro y Videos.

## 2. Infraestructura compartida

- `core/network/api_response.dart`:
  - `ApiResponse.requireOk` exige el código esperado y `ok != false`.
  - `ApiResponse.parse` convierte un `FormatException` en `ApiException` de respuesta inválida.
  - `guardApi` traduce `DioException` a `ApiException`.
- `core/utils/json_read.dart` (`JsonRead`): lectura tolerante de texto, centavos, centésimas, enteros, fechas y listas de objetos.
- `shared/media/device_services.dart`:
  - `ImagePickerService`: cámara o galería, con la imagen reducida a 1600 px y calidad 82.
  - `UrlOpener`: abre la URL en una app externa.
  - Ambos tienen un provider para sustituirlos en las pruebas.
- `shared/widgets/soft_ui.dart`: piezas del estilo en relieve (`SoftCard`, `IconTile`, `SoftIconButton`, `GradientFab`, `ScreenHeader`). Ver `docs/VISUAL_STYLE.md`.
- `shared/widgets/app_feedback.dart` (`showAppMessage`, `confirmAction`), `search_box.dart` (búsqueda con espera de 500 ms) y `shared/formatting/app_date.dart` (fechas en español sin `intl`).

## 3. Productos (PRO-001)

- `GET /productos?q=&por_pagina=100`, `POST`, `PUT /productos/{id}` y `DELETE`, todo con token de sesión. Precio en centavos (`int`).
- Al crear, los opcionales vacíos se omiten; al editar se envían como `""` para borrarlos.
- `productsControllerProvider` busca, refresca, crea (lista ordenada), edita y elimina. Si falla un refresco y ya había datos, los conserva y avisa.
- Formulario:
  - Producto o servicio (`bien_servicio`), nombre, precio sin ITBIS (muestra el precio con ITBIS) y tasa ITBIS.
  - Código, categoría y descripción opcionales.
  - «Disponible para facturar» (`activo`).

## 4. FAC-001 parte 2: clientes y productos en la factura

- «Elegir de mis clientes» llena RNC, razón social y dirección (`applyClient`).
- «Agregar de mi catálogo» abre el editor de línea con el producto: cantidad 1 y `producto_id`.
  - Si se cambian la descripción, el tipo, el precio o la tasa, la línea deja de estar ligada al producto y no envía `producto_id`.
- Los dos selectores comparten `_CatalogPicker<T>` (`catalog_pickers.dart`). Solo se ofrecen los productos activos.

## 5. Mis facturas (HIS-001/002/003) y adjuntos (ADJ-001)

- Repositorio aparte: `InvoiceHistoryRepository`, para no tocar los dobles de FAC-001 y FAC-003.
- Lista (`invoiceListControllerProvider`): 20 por página con carga al llegar al final, sin duplicados y sin reintentos automáticos. Tras emitir, se invalidan la lista y el dashboard.
- Detalle (`invoiceDetailControllerProvider(id)`):
  - Estado DGII; si no es final, consulta `/estado` con el controlador de FAC-003.
  - NCF, cliente, ítems y totales.
- PDF: `GET /facturas/{id}/pdf`. Se exige que los bytes empiecen por `%PDF` y se muestran en la app con `pdfx`.
- Compartir: `POST /facturas/{id}/compartir` con `horas: 72`, que devuelve el enlace público. Desde ahí se abre WhatsApp, el correo o se copia el enlace.
- Mapa: `flutter_map` con OpenStreetMap (sin clave).
  - Carga hasta 5 páginas de 100 facturas y muestra las que tienen ubicación.
  - Los marcadores llevan el color del estado DGII.
  - Las coordenadas salen de la API; no se inventan ni se registran.
- Verificar: `GET /facturas/verificar` con `ncf` o `qr`. Si la API lo devuelve, ofrece el enlace de consulta en la DGII.
- Adjuntos:
  - `POST /facturas/{id}/adjuntos` (multipart `archivo`) con categoría recibo, firma, foto u otro; máximo 5.
  - Se pueden quitar con `DELETE`.
  - La foto se toma con la cámara o se elige de la galería.

## 6. Dashboard (DASH-001)

- `GET /estadisticas` → `dashboardStatsProvider`.
- Tarjeta de resumen: total facturado, facturas, ITBIS, promedio, factura mayor, clientes y productos.
- Gráfico de barras propio (sin librería), con 12 meses (`por_mes`) o 30 días (`por_dia`); al tocar una barra se ve su valor.
- Distribución por tipo de e-CF y top 5 de clientes y productos.
- La API excluye las facturas rechazadas.

## 7. Noticias (COM-001) y foro (COM-003)

- Noticias: `GET /noticias` (matrícula), paginadas de 10 en 10, y el detalle `GET /noticias/{id}` con el contenido. «Leer en la fuente» abre la URL original.
- Foro:
  - Ver y buscar preguntas con matrícula (`buscar`), con el filtro «Toda la comunidad» / «Mi grupo» (`alcance=matricula`).
  - Preguntar y responder con token de sesión.

## 8. Perfil (PER-001)

- Datos de `GET /auth/me` (si falla, se usan los de la sesión).
- Foto: `POST /auth/me/foto` (multipart `foto`, tomada con la cámara o elegida de la galería) y `DELETE /auth/me/foto`.

## 8 bis. Extras: Mi empresa y tasas de cambio (EXT-001)

Decisión de Esteban del 8 de diciembre (ver `docs/EXTRAS.md`).

- **Mi empresa** (`lib/features/company/`):
  - `GET /empresa` y `PUT /empresa` con token de sesión. Se envían todos los campos del formulario; uno vacío borra el dato, como dice el contrato.
  - Razón social obligatoria (2 a 120), nombre comercial (120), dirección (250), teléfono, correo y sitio web (con `https://`), validados antes de enviar.
  - Logo: `POST /empresa/logo` (multipart `logo`, cámara o galería a 800 px como máximo, menos de 6 MB) y `DELETE /empresa/logo`. Después se vuelve a leer la empresa.
  - El RNC impreso lo fija la API (`rnc_impreso`) y solo se muestra.
  - Si la empresa no está configurada, la pantalla avisa de que los PDF muestran el nombre y el correo del usuario.
- **Tasas de cambio** (`lib/features/rates/`):
  - `GET /tasas` al entrar: monedas contra el peso (formato real comprobado el 8 de diciembre con dos lecturas: 11 monedas, base `DOP`).
  - Conversor: el monto se valida en centésimas (`DecimalAmount`) y la API hace la conversión (`?monto&de&a`) solo al pulsar «Convertir». El teléfono no calcula con `double`.
  - Tasas menores que 1 (yen, peso colombiano) se muestran con cuatro decimales.
- Los dos controladores son `Notifier` con estado propio y sin reintentos automáticos.

## 9. Android

- `<queries>` para abrir enlaces `https`, `mailto` y la cámara (`IMAGE_CAPTURE`).
- `image_picker` usa la app de cámara del sistema y no necesita el permiso `CAMERA`.
- Dependencias nuevas:
  - `image_picker 1.2.4`, `flutter_map 8.4.0`, `latlong2 0.10.1`, `pdfx 2.11.1`.
  - En `pubspec.lock` solo se añadieron paquetes; ninguno existente cambió de versión.

## 10. Pruebas

- Dobles en memoria de todos los módulos: `test/support/module_test_doubles.dart` (`ModuleTestDoubles`). `AppTestHarness` los incluye por defecto (`app.modules`).
- `test/features/modules/module_data_test.dart`:
  - Modelos y contrato HTTP con Dio simulado: productos, facturas, PDF, compartir, estadísticas, noticias y foro.
- `test/features/modules/module_controllers_test.dart`: controladores de productos y de la lista de facturas, y validadores.
- `test/features/extras/`: contrato de `/tasas` y `/empresa`, controladores y la política sin reintentos.
- `test/app/extras_app_test.dart`: Mi empresa (validación y guardado) y tasas (lista y conversión) desde el perfil.
- `test/app/modules_app_test.dart`:
  - Dashboard.
  - Crear un producto.
  - Detalle de factura y compartir por WhatsApp.
  - El detalle no repite «Aceptado», pero sí muestra el motivo de un rechazo.
  - Noticias.
  - Responder en el foro.
- Ninguna prueba automática llama a la API real ni emite facturas.

## 11. Limitaciones

- Probado en el emulador contra la API real solo en modo lectura (dashboard, facturas, PDF, mapa, verificar, productos, perfil, noticias y foro). Faltan el teléfono físico, la cámara y las acciones que escriben en la API.
- El mapa necesita internet para las teselas de OpenStreetMap.
- Las imágenes de noticias y fotos se cargan de la red sin caché en disco.
