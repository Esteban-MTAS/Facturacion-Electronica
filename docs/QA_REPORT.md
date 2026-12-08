# Informe de QA y seguridad — QA-001

Tarjeta: «Pruebas funcionales y revisión de código» (Ambos).

Criterios de aceptación:

- `flutter analyze` y `flutter test` aprobados.
- Matriz de los 8 módulos con evidencias y defectos críticos cerrados.
- Bitácora verificada sin pruebas en bucle.

Revisión del 8 de diciembre de 2026 sobre `develop` (`8c73855`, con el PR #19), hecha por Claude por encargo de Esteban.

## 1. Pruebas automáticas

| Comprobación | Resultado |
|---|---|
| `dart format --set-exit-if-changed lib test integration_test` | 227 archivos, ninguno cambiado |
| `flutter analyze` | Sin issues |
| `flutter test` | 469 aprobadas, 5 omitidas (las pruebas reales, que exigen variables de entorno) |
| `git diff --check` | Limpio |

Las pruebas usan dobles (`test/support/`): no llaman a la API ni consumen NCF. Las 5 omitidas son las pruebas reales de AUTH-001/003, API-001, COM-002 y FAC-001, que ya se ejecutaron con autorización en su momento.

## 2. Matriz de los 8 módulos

Cada módulo de la rúbrica se otorga si funciona en la APK y en la defensa, y si sus llamadas aparecen en la bitácora del portal.

| Nº | Módulo (pts) | Evidencia automática | Evidencia real | Falta en el teléfono físico |
|---|---|---|---|---|
| I | Cuenta y sesión (3) | `test/features/auth/**` (controlador, guard, restauración, expiración, logout, contraseña), `test/app/app_session_integration_test.dart`, `password_flows_app_test.dart`; `integration_test/android_session_test.dart` (Keystore real, 6/6) | Login, restauración y cambio de clave contra la API (AUTH-001/003, 9 llamadas en la bitácora) | Registro, recuperar clave y logout desde la APK release |
| II | Clientes y productos (3) | `test/features/clientes/**`, `test/features/modules/**`, `modules_app_test.dart` (productos) | Productos leídos en el emulador | Crear, editar y eliminar un cliente (con consulta de RNC) y un producto |
| III | Emitir factura (4) | `test/features/invoices/**`, `invoice_form_app_test.dart`, `invoice_issue_app_test.dart`, `location_app_test.dart`; `integration_test/android_invoice_form_test.dart`, `android_location_test.dart` | 32 `E320000002032` y 31 `E310000002013`, aceptadas (emulador, autorizadas) | Una emisión con el GPS real del teléfono (en el video) |
| IV | Mis facturas (3) | `module_controllers_test.dart`, `module_data_test.dart`, `modules_app_test.dart` (detalle, compartir) | Lista, detalle, PDF con QR y mapa con 2 marcadores (emulador, solo lectura) | Compartir por WhatsApp (`POST /compartir`) |
| V | Dashboard (2) | `modules_app_test.dart` (estadísticas) | Dashboard con datos reales (emulador) | — |
| VI | Cámara y notas (2) | Dobles de `ImagePickerService` en `module_controllers_test.dart` | Verificación de `E310000002013` (emulador) | Foto de perfil y adjuntar una foto a una factura |
| VII | Contenido y comunidad (2) | `test/features/videos/**`, `videos_app_test.dart`, `modules_app_test.dart` (noticias, foro); `integration_test/android_video_test.dart` (2/2) | Noticias, videos y foro leídos (emulador) | Publicar una pregunta y una respuesta en el foro |
| VIII | Calidad y presentación (1) | Pruebas de validadores, mensajes de error y estados de carga | Icono con las caras del equipo, rediseño claro/oscuro | Recorrido visual en el teléfono |

**Sin defectos críticos abiertos en el código.** Lo pendiente es evidencia: las acciones que escriben en la API no se han hecho desde la APK, así que todavía no están en la bitácora. Ver §5.

## 3. Revisión de seguridad

### Controles comprobados

| Control | Dónde | Estado |
|---|---|---|
| Token solo desde el login, guardado con `flutter_secure_storage` (Android Keystore) | `lib/core/storage/`, `auth_local_data_source.dart` | Correcto |
| Sin token fijo en la APK: ni JWT, ni `Bearer`, ni valores de prueba | Revisión de `libapp.so` (REL-001) | Correcto |
| `Authorization` sin `Bearer`; matrícula antes del login y token después | `auth_interceptor.dart` | Correcto |
| Solo se permite el origen y la ruta de la API; redirecciones desactivadas | `auth_interceptor.dart` | Correcto |
| Solo HTTPS (`usesCleartextTraffic="false"`) | `AndroidManifest.xml` | Correcto |
| Sin copias de seguridad ni transferencia entre dispositivos | `allowBackup="false"`, `data_extraction_rules.xml` | Correcto |
| Registros: solo método y código HTTP, y solo en depuración | `logging_interceptor.dart`, `api_client_provider.dart` | Correcto |
| 429: bloqueo compartido según `Retry-After` o `reintentar_en`; sin reintentos en bucle | `api_error_handler.dart`, `api_error_interceptor.dart` | Correcto |
| 401: borra la sesión y vuelve al login | `auth_controller.dart` | Correcto |
| Logout con escritura anticipada (no se restaura una sesión cerrada) | `session_termination_service.dart` | Correcto |
| Ubicación: lectura nueva; se rechazan simuladas y (0,0); no se registran coordenadas | `geolocator_location_service.dart` | Correcto |
| Emisión idempotente (`uid`) y sin reintentos automáticos | `invoice_issue_controller.dart` | Correcto |
| Permisos mínimos: Internet y ubicación con la app en uso; la cámara va por la app del sistema | `AndroidManifest.xml` | Correcto |
| Keystore y `key.properties` fuera del repositorio | `android/.gitignore` | Correcto |

### Hallazgos

| ID | Severidad | Hallazgo | Estado |
|---|---|---|---|
| QA-S1 | Media | `DeviceUrlOpener` abría cualquier enlace recibido de la API (noticias, compartir, DGII), incluidos esquemas como `intent:`, `file:` o `http:`. | **Corregido**: solo `https` (con host), `mailto` y `whatsapp` (`isAllowedExternalUrl`, prueba en `test/shared/media/url_opener_test.dart`). |
| QA-S2 | Baja | La clave temporal se ve sin `FLAG_SECURE`: puede quedar en capturas o en las apps recientes. | Aceptado: el mandato exige mostrarla. |
| QA-S3 | Baja | Tras cambiar la contraseña, el token anterior sigue siendo válido. | Comportamiento de la API; documentado. |
| QA-S4 | Baja | El 404 de `/auth/reset` revela si un correo está registrado. | Comportamiento de la API; documentado. |
| QA-S5 | Baja | `youtube_player_iframe` no tiene mantenimiento. | Aceptado hasta actualizar Flutter (`docs/VIDEO_MODULE.md`). |
| QA-S6 | Info | La matrícula va embebida en la APK. | Lo exige el mandato; no es una credencial de sesión. |
| QA-S7 | Media | Riverpod 3 reintenta por defecto hasta 10 veces (200 ms a 6,4 s) un provider que falla: el perfil, el detalle de una factura o el PDF podían repetir llamadas a la API sin que el usuario lo pidiera. | **Corregido**: `ProviderScope(retry: noAutomaticRetry)` en `main.dart` (y en el arnés de pruebas); el error se muestra y el usuario decide si reintenta. Prueba en `test/features/extras/extras_controllers_test.dart`. |

## 4. Defectos del repositorio y de la entrega

| ID | Severidad | Defecto | Acción |
|---|---|---|---|
| QA-R1 | **Alta** | El repositorio de GitHub es **privado** y el PDF de entrega pide un enlace que el profesor pueda abrir. | Esteban: hacerlo público o invitar al profesor como colaborador antes de la entrega. |
| QA-R2 | **Alta** | La rama por defecto es `main`, muy atrasada respecto a `develop`. Quien abra el repositorio verá la primera versión. | Esteban: fusionar `develop` en `main` (PR `develop` → `main`) antes de la entrega. |
| QA-R3 | Baja | Archivo suelto `t --reporter expanded` en la raíz (salida de un `git branch -a`, sin secretos), del commit `c3321fd`. | Eliminarlo con `git rm` en esta entrega. |
| QA-R4 | Media | El PDF de la factura sale con un logo de relleno porque la empresa no está configurada en `/empresa`. El profesor lo verá. | Pantalla «Mi empresa» añadida (EXT-001). Falta guardar los datos y el logo desde la APK (§5, paso 8). |

## 5. Recorrido de evidencia en el teléfono físico

Sirve a la vez para REL-001 (APK en otro teléfono), para el video y para que **todas** las llamadas queden en la bitácora. Escribe datos en la cuenta de pruebas y emite **una** factura, así que lo hace o lo autoriza Esteban. Una vez cada acción, sin repetir.

| Paso | Acción en la app | Llamadas que deben quedar en la bitácora |
|---|---|---|
| 1 | Instalar la APK de Drive, abrirla y entrar | `POST /auth/login`, `GET /auth/me` |
| 2 | Clientes: crear uno consultando el RNC, editarlo y eliminar uno de prueba | `GET /rnc/{rnc}`, `POST /clientes`, `PUT` y `DELETE /clientes/{id}` |
| 3 | Productos: crear, editar y eliminar uno de prueba | `POST /productos`, `PUT` y `DELETE /productos/{id}` |
| 4 | Nueva factura 32 con cliente y productos, emitir con GPS | `GET /catalogos`, `POST /facturas/calcular`, `POST /facturas`, `GET /facturas/{id}/estado` |
| 5 | Mis facturas: detalle, PDF, compartir por WhatsApp, mapa | `GET /facturas`, `GET /facturas/{id}`, `GET /facturas/{id}/pdf`, `POST /facturas/{id}/compartir` |
| 6 | Adjuntar una foto a la factura y verificar otra por su NCF | `POST /facturas/{id}/adjuntos`, `GET /facturas/verificar` |
| 7 | Dashboard | `GET /estadisticas` |
| 8 | Perfil: cambiar la foto. Mi empresa: guardar los datos y subir el logo del equipo. Tasas: convertir un monto | `POST /auth/me/foto`, `GET` y `PUT /empresa`, `POST /empresa/logo`, `GET /tasas` |
| 9 | Noticias, videos y foro: abrir una noticia, reproducir un video, preguntar y responder | `GET /noticias`, `GET /noticias/{id}`, `GET /videos`, `GET` y `POST /foro/preguntas…` |
| 10 | Cerrar sesión | `POST /auth/logout` |

Después, abrir «Llamadas al API» en el portal y comprobar que aparecen, sin rachas de llamadas repetidas. Registro, recuperar clave y cambiar clave ya constan en la bitácora (AUTH-001/003); no hace falta crear otro usuario.

## 6. Pendiente para cerrar QA-001

- [ ] Recorrido del §5 en un teléfono distinto (cierra también REL-001).
- [ ] Bitácora revisada en el portal.
- [ ] QA-R1 y QA-R2 resueltos por Esteban.
- [ ] Revisión cruzada: Charleny revisa este informe.
