# Memoria técnica — FACTURACION-ITLA

Historial de tareas, decisiones técnicas y funcionalidades implementadas. No contiene credenciales.

## Historial

| Tarea | Responsable | Resultado | Referencia |
|---|---|---|---|
| REQ-001 | Ambos | Análisis del mandato, la rúbrica y los contratos de la API | Trello |
| DEV-001 | Ambos | Diagnóstico del entorno Flutter, Dart, Git y Android | Trello |
| DEV-002 | Charleny | SDK movido a `C:\src\flutter`; PATH y `sky_engine` corregidos | Trello |
| GIT-001 | Esteban | Repositorio, README, ramas e integración de Charleny | Trello |
| ADM-001 | Esteban | Registro del equipo en el foro | Trello |
| ARC-001 | Esteban | Arquitectura Feature-First, Riverpod y GoRouter | PR #1 → `develop`, `docs/ARCHITECTURE.md` |
| API-001 | Esteban | Cliente Dio y contratos de la API | PR #2 → `develop`, `docs/API_CONTRACTS.md` |
| AUTH-001 | Esteban | Registro, login, validadores y controlador | PR #3 (enviado por error a `main`) corregido con el PR #4 → `develop`, `docs/AUTHENTICATION.md` |
| AUTH-002 | Esteban | Persistencia, restauración, expiración, 401, logout y correcciones SEC-001 a 005 | PR #6 → `develop` (`ce6f04b`), `docs/SESSION_MANAGEMENT.md` |
| UI-001 | Charleny | Diseño inicial: login, registro, `MainShell` y componentes compartidos | `c3321fd` en `develop` |
| Integración UI-001 + AUTH-002 / DEV-003 | Esteban (con Claude) | Router protegido, restauración, logout, cambio obligatorio, ajustes visuales y APK de depuración | PR #7 → `develop` (`9ce0e91`), `docs/UI_INTEGRATION.md`, `docs/ANDROID_SETUP.md` |
| AUTH-003 | Esteban (con Claude) | Recuperación con clave temporal, cambio obligatorio y voluntario | PR #8 → `develop` (`071f44e`), `docs/PASSWORD_MANAGEMENT.md`. Revisión cruzada de Charleny sin evidencia todavía |
| COM-002 | Esteban (con Claude) | Catálogo de videos con miniaturas y reproducción de YouTube | Commit `20d70f4`. PR #9 (enviado por error a `main`) corregido con el PR #10 → `develop` (`c5da124`), ambos del 7 de diciembre. `docs/VIDEO_MODULE.md` |
| FAC-002 | Esteban (con Claude) | Ubicación GPS real: permiso, lectura, errores y bloqueo sin ubicación | Commit `5f9a814`. PR #11 (enviado por error a `main`) corregido con el PR #12 → `develop` (`470f276`), ambos del 7 de diciembre. `docs/LOCATION_MODULE.md` |
| FAC-001 (parte 1) | Esteban (con Claude) | Formulario 31/32 con cliente y productos escritos a mano, cálculo exacto, comprobación con `POST /facturas/calcular` y catálogos | Commit `3e6bd73`; fusión de `develop` con conflictos resueltos en `app_router` y `main_shell` (`141d2fa`). PR #13 → `develop` (`29a7a9a`). `docs/INVOICE_FORM.md` |
| CLI-001 | Charleny; corrección de Esteban (con Claude) | Clientes: lista con búsqueda, alta, edición, eliminación y consulta de RNC en la DGII | PR #14 (`bfb9c36`, módulo parcial de Charleny) y PR #15 (`55b34f7`: contrato `rnc`, rutas, búsqueda, consulta de RNC y pruebas) → `develop` (`e325585`) |
| FAC-003 | Esteban (con Claude) | Emisión con ubicación y `uid`, resultado y consulta del estado DGII | Rama `feature/fac-003-emission`, PR pendiente. `docs/INVOICE_ISSUE.md` |
| PRO-001, FAC-001 (parte 2), HIS-001/002/003, ADJ-001, DASH-001, COM-001, COM-003, PER-001 | Esteban (con Claude), con autorización para las tarjetas de Charleny | Aplicación completa: productos, catálogos en la factura, «Mis facturas» con PDF, compartir, mapa y verificación, adjuntos, dashboard, noticias, foro y perfil con foto | Rama `feature/fac-003-emission`, PR pendiente. `docs/APP_MODULES.md` |
| REL-001 | Esteban (con Claude) | APK release 1.0.0 firmada con clave propia y publicada en Google Drive; falta la prueba en otro teléfono | PR #19 → `develop` (`8c73855`), `docs/RELEASE.md` |
| QA-001, EXT-001, defensa | Esteban (con Claude) | Informe de QA y seguridad, evaluación de extras y guías de defensa de cada integrante | `docs/QA_REPORT.md`, `docs/EXTRAS.md`, `docs/defensa/` |

## Decisiones técnicas

### API-001

- `Authorization` envía la credencial directamente, sin `Bearer`, según el contrato del curso.
- Modos de autenticación explícitos por solicitud (`ApiAuthMode`). Si falta el modo, la solicitud se rechaza.
- Solo se permite el origen y la ruta de `ApiConfig.baseUrl`. Las redirecciones están desactivadas.
- Un HTTP 200 con `ok: false` se trata como error.
- El bloqueo por 429 se comparte en la instancia de Dio y respeta `Retry-After` o `reintentar_en`.
- Los registros solo incluyen método y código.

### AUTH-001

- El controlador Riverpod (`authControllerProvider`) evita solicitudes simultáneas.
- `debe_cambiar_clave` produce el estado `passwordChangeRequired`.

### AUTH-002 (6 de diciembre de 2026)

- **Almacenamiento:** flutter_secure_storage 11.2.0 detrás de la abstracción `SecureStorageService`. Claves `auth.session.v1` (sesión) y `auth.session.revoked.v1` (cierre pendiente).
- **El token global solo contiene tokens validados.** La restauración y el logout usan `ApiAuth.explicitSession(token)`, una autorización limitada a una solicitud que reutiliza el mismo Dio y su protección contra 429 (SEC-003).
- **Cierre de sesión con escritura anticipada** (`SessionTerminationService`): marca → borrado local → revocación remota → retirada de la marca. Una marca pendiente impide restaurar su sesión y se procesa en el siguiente arranque (SEC-002).
- Si falla el guardado tras el login, el token se revoca en el servidor y la sesión no se activa (SEC-001).
- Si el borrado local fue correcto pero la revocación remota no se confirmó, el token **no** se conserva en el dispositivo para reintentar. Se prioriza no almacenar credenciales; el token caduca en `expira`.
- Al reanudar la aplicación solo se revisa la expiración local, para no consumir la API en cada reanudación.
- **Android:** se añadieron `dataExtractionRules` porque `allowBackup="false"` no bloquea la transferencia entre dispositivos en Android 12 o superior. `minSdk` se mantiene en 24, compatible con la dependencia (SEC-004).
- **Integración con las pantallas:** por decisión de Esteban, no se tocaron `app.dart` ni `app_router.dart` para evitar conflictos con UI-001. Se entregó lógica independiente (`AuthRouteGuard`, `authBootstrapProvider`, `AuthSessionScope`) y se documentó la conexión.
- **Contrato:** `GET /auth/me` no define esquema en OpenAPI; solo se comprueba el código 200.
- **Riverpod 3:** un `FutureProvider` no puede modificar otros providers durante su construcción, por eso el bootstrap cede el control antes de restaurar.

### Integración UI-001 y DEV-003 (6 de diciembre de 2026)

- **El guard decide toda la navegación de acceso.** Las pantallas no navegan según la sesión; la única excepción es volver al login tras un registro correcto.
- **Un único listener de mensajes** en `FacturacionApp`, con un `ScaffoldMessenger` raíz. Así se eliminaron los avisos duplicados del registro y los mensajes de expiración siguen visibles tras la redirección.
- **`AuthRouterRefresh` solo notifica cambios de acceso** (autenticado, cambio obligatorio, reintento pendiente). Refrescar en cada cambio de estado hacía que GoRouter reevaluara la ubicación anterior y deshacía el `pop()` del registro.
- **Restauración sin conexión** (`AuthState.canRetryRestore`): ante errores temporales se conserva la sesión y la pantalla de carga ofrece reintentar o cerrar sesión, en lugar de enviar al login a un usuario con sesión válida.
- **`API_NOT_CONFIGURED`:** sin `API_MATRICULA`, el interceptor rechaza la solicitud antes de enviarla y muestra un aviso explícito.
- **Matrícula en compilación:** `.env` (ignorado por Git) con `--dart-define-from-file`. Queda embebida en la APK, que por eso no se distribuye fuera del equipo.
- **Identidad visual de Charleny conservada.** Los cambios se limitan a usabilidad, accesibilidad y adaptación (`AuthFormLayout`; parámetros opcionales en `AppTextField`).
- No se implementaron AUTH-003 ni PER-001. La pestaña Perfil y `/cambiar-clave` son provisionales y solo permiten cerrar la sesión.
- `PlaceholderScreen` (ARC-001) se eliminó por estar sin uso.
- **Pruebas en Android sin teléfono:** se añadió `integration_test` (paquete del SDK de Flutter; `pubspec.lock` solo ganó entradas). `integration_test/android_session_test.dart` valida el Android Keystore real con la API simulada: 6 pruebas, la tercera cubre restauración y logout. En el emulador, 6 de 6 aprobadas sobre el código final.
- **Auditoría de preintegración (6 de diciembre de 2026):** aprobada. Rama sin commits propios (igual que `develop`, `ce6f04b`); 33 archivos, todos de la integración, AUTH-002 y DEV-003; sin cambios en módulos de Charleny (`clients`, `products`, `profile`, `invoices`…); `.env` ignorado y no rastreado; sin credenciales en los cambios. Solo se corrigieron datos de la documentación (tamaño de la APK, estado de `.env`, comando de capturas).
- **Barra de estado:** las pantallas con fondo azul usan `SystemUiOverlayStyle.light`. El emulador mostró iconos oscuros apenas visibles.
- **Pruebas físicas de DEV-003 pendientes** por falta de dispositivo (decisión de Esteban: no detener el desarrollo). La tarjeta no se cierra hasta ejecutarlas.

### AUTH-003 (6 de diciembre de 2026)

- **Contrato:** `POST /auth/reset` (matrícula, `{correo}` → `clave_temporal`, válida 1 hora y de un solo uso) y `POST /auth/cambiar-clave` (token, `{nueva, actual?}`, 200 sin esquema). El contrato no dice si la sesión sobrevive al cambio.
- **Sesión tras el cambio:** se verifica con `GET /auth/me`. Con 200 o un error temporal se conserva; con 401 se cierra en local y se pide un nuevo login. Así la aplicación funciona con cualquiera de los dos comportamientos de la API.
- **`cambiar-clave` con `ApiAuth.explicitSession`:** su 401 es ambiguo (contraseña actual incorrecta o sesión inválida), por eso no dispara el cierre global y se comprueba antes con `/auth/me`.
- **Clave temporal solo en memoria**, en un controlador `autoDispose` que la descarta al salir de la pantalla. No se copia al portapapeles ni se guarda en el Keystore; la prueba en el emulador lo verifica.
- **El cambio no pasa por `AuthStatus.loading`**, para que el router no se refresque durante el envío.
- **Acceso al cambio voluntario:** botón provisional en la pestaña Perfil de `MainShell` hasta PER-001 (Charleny).
- **Barra de estado de `MainShell`:** `SystemUiOverlayStyle.dark`. Las capturas de AUTH-003 mostraron que heredaba los iconos claros de las pantallas de autenticación (defecto de DEV-003).
- **Prueba real (`auth_password_live_test.dart`) aprobada** el 6 de diciembre a las 18:42, con autorización de Esteban. La API **conserva la sesión** tras el cambio y la bitácora del portal registra las 9 llamadas. Exige `AUTH003_LIVE_ENABLED=1` además de las variables de AUTH-001.
- **`/auth/reset` con un correo sin cuenta en la matrícula** devuelve 404 `USUARIO_NO_EXISTE`, un código que OpenAPI no declara. Los usuarios pertenecen a cada matrícula.
- **Riesgos aceptados:** la clave temporal es visible (lo exige el mandato), sin `FLAG_SECURE`; el 404 de `/auth/reset` permite enumerar cuentas (comportamiento de la API).

### COM-002 (6 de diciembre de 2026)

- **Formato real:** `GET /videos` (matrícula) devuelve videos de YouTube (`codigo_youtube`, `url`, `embed`, `miniatura`). Comprobado con una lectura real: 8 videos.
- **Reproducción:** IFrame Player API oficial en un WebView con `youtube_player_iframe` 6.0.4, más «Abrir en YouTube» con `url_launcher` 6.3.3.
  - Se descartó `youtube_player` 4.x (sucesor) porque exige Flutter ≥3.50.
  - `youtube_player_iframe` está marcado como sin mantenimiento: hay que migrar al actualizar Flutter.
  - `pubspec.lock` solo ganó entradas.
- **La interfaz `VideoPlayback` aísla el WebView:** la pantalla lo crea con `videoPlaybackFactoryProvider` y las pruebas usan un doble. `VideoPlaybackRegistry` impide dos reproducciones simultáneas.
- **El reproductor se pausa** en segundo plano (`AppLifecycleListener.onHide`) o con otra pantalla encima (`ModalRoute.isCurrent`). Se libera al desmontarse: volver, logout, 401.
- **Catálogo con `Notifier` síncrono y estado propio** (no `AsyncNotifier`):
  - evita el reintento automático de Riverpod 3;
  - permite conservar los videos si falla una actualización (`copyWithPrevious` es interno en Riverpod 3);
  - comparte la solicitud en curso para no duplicarla.
- **Acceso provisional** desde el marcador de la pestaña Dashboard (DASH-001, de Esteban). El menú de contenido se acordará con COM-001 y COM-003 (Charleny).
- **`AppTestHarness` admite `extraOverrides`** para otros módulos. El uso existente no cambia.
- **Hallazgos en el emulador:**
  - YouTube devuelve 150/152 («no insertable») también para videos inexistentes, así que el mensaje es neutral.
  - El WebView no respeta `ClipRRect`.
  - Al reintentar, el WebView nuevo se crea antes de liberar el anterior, para que la carga se vea de inmediato.
- **Repetición sobre el código final (7 de diciembre de 2026):** `android_video_test` con `.env`, 2 de 2; capturas rehechas. El primer intento falló porque el emulador, recién arrancado en frío, estaba saturado y YouTube no se inició en 30 s: hay que esperar a que baje la carga antes de probar la reproducción.
- **Ejecutar `integration_test` con `.env` sobrescribe `app-debug.apk` con la matrícula embebida:** hay que recompilarla sin `--dart-define-from-file` antes de compartirla.

### FAC-002 (7 de diciembre de 2026)

- **Requisito:** el mandato exige la «ubicación real» del teléfono en cada factura; `latitud` y `longitud` son obligatorias en `POST /facturas` y en las notas.
- **Dependencia:** `geolocator` 14.2.0 (Baseflow). Se prefirió a 14.1.2 porque `geolocator_android` 5.3.0 corrige un cierre al pedir permisos. Sin `permission_handler`.
- **Permisos:** `ACCESS_FINE_LOCATION` y `ACCESS_COARSE_LOCATION`; sin ubicación en segundo plano.
- **Módulo propio** en `lib/features/location/`, sin tocar `invoices` ni el mapa (HIS-003, Charleny). FAC-003 lo usa con `LocationController.obtain()` (lectura de menos de 2 minutos o una nueva) y `toRequestFields()`.
- **Nunca se inventan coordenadas:** siempre una lectura nueva (sin última posición conocida); se rechazan las simuladas (`isMocked`), las imposibles y (0, 0).
- **Ubicación aproximada** (Android 12+) aceptada con aviso.
- **Al volver de los ajustes** (GPS o permiso), la tarjeta repite la lectura.
- **Acceso provisional** desde el marcador de la pestaña Facturas hasta FAC-001.
- **Tablero (consulta del 7 de diciembre):** FAC-001 depende de CLI-001 y PRO-001 (Charleny); FAC-002 de DEV-003 y FAC-001; FAC-003 de FAC-001 y FAC-002; DASH-001 de API-001 y FAC-003. Por eso FAC-002 se entrega como módulo independiente.

### FAC-001, parte 1 (7 de diciembre de 2026)

- **Alcance:** Trello pone FAC-001 detrás de CLI-001 y PRO-001 (Charleny), pero el contrato permite escribir el cliente (`rnc_receptor`, `razon_social_receptor`) y los productos (`descripcion` + `precio_unitario`). La parte 1 se hace así; la selección de los catálogos (`cliente_id`, `producto_id`) queda para la parte 2. No se tocó `clients` ni `products`.
- **Reglas comprobadas con 9 llamadas reales** (`GET /catalogos` y 8 `POST /facturas/calcular`, ninguna emisión):
  - `descuento` es un monto de la línea.
  - El subtotal de la línea se redondea al centavo y el ITBIS sale del subtotal ya redondeado.
  - `calcular` no valida la razón social de la 31; avisa si falta el RNC (31, o 32 desde RD$250,000).
  - 422 para cantidad ≤ 0 o descuento mayor que el monto.
- **Montos en enteros** (centavos y centésimas): el cálculo del teléfono coincide al centavo con la API.
- **El teléfono calcula y la API confirma** tras 800 ms sin cambios. Las respuestas de un estado anterior se descartan. Sin reintentos automáticos. Si difieren, mandan los montos de la API.
- **Catálogos de `GET /catalogos`**, como pide el mandato. Se cargan una vez por sesión de la app.
- **La pantalla de comprobación de FAC-002 se eliminó:** la tarjeta de ubicación está en el formulario y las pruebas de ubicación entran por «Nueva factura».
- **Para FAC-003:** `InvoiceRequest.issue(draft)` y `readyToIssue`.
- **Evidencia:** 334 pruebas en el PC (58 nuevas), prueba real de `calcular` sin diferencias (total 180.28) y pruebas en el emulador (formulario y ubicación) con 7 capturas en `build/evidencias/fac-001/`. Los fallos del emulador se debieron a la sobrecarga de la PC, no al código (`docs/INVOICE_FORM.md` §9).

### CLI-001 (7 de diciembre de 2026)

- Charleny subió el módulo en `lib/features/clientes` (en español) con la rama general `feature/charleny-integracion` (PR #14). La carpeta `lib/features/clients` quedó vacía: falta decidir el renombre.
- La auditoría encontró que el módulo enviaba `rnc_cedula` (el contrato usa `rnc`), exigía el RNC (es opcional), no buscaba ni paginaba (solo llegaban 20) y no tenía rutas ni pruebas. Corregido en el PR #15.
- Consulta de RNC (`GET /rnc/{rnc}`, matrícula) desde el formulario: completa el nombre vacío; si ya hay otro, ofrece usar el de la DGII.

### FAC-003 (7 de diciembre de 2026)

- `uid` de idempotencia ligado al contenido de la factura: igual al reintentar la misma factura, nuevo si cambia.
- Sin reintentos automáticos de la emisión; confirmación antes de emitir.
- Estado DGII cada 3 s, máximo 40 consultas; se detiene ante un error o al salir de la pantalla.
- Pruebas automáticas solo con dobles: una prueba real de emisión consumiría un NCF.
- Prueba real autorizada (una de cada tipo, en el emulador): 32 `E320000002032` aceptada en la misma respuesta de emisión; 31 `E310000002013` enviada y aceptada en la primera consulta de `/estado`.

### Aplicación completa (8 de diciembre de 2026)

- Esteban autorizó terminar todo el proyecto, incluidas las tarjetas de Charleny.
- Infraestructura común:
  - `ApiResponse`, `guardApi` y `JsonRead` para los repositorios nuevos.
  - `ImagePickerService` y `UrlOpener` detrás de providers, para probar sin cámara ni navegador.
- `InvoiceHistoryRepository` va aparte de `InvoiceRepository`, para no romper los dobles de FAC-001 y FAC-003.
- PDF:
  - Se valida que empiece por `%PDF`; un error HTML no se muestra como documento.
  - Se ve en la app con `pdfx`.
- Mapa con `flutter_map` y OpenStreetMap: no hace falta clave de API.
- Gráfico del dashboard hecho con widgets, sin librería de gráficos.
- Compartir usa `horas: 72`.
- Una línea del catálogo pierde el `producto_id` si se editan sus datos.
- Dependencias nuevas fijadas: `image_picker 1.2.4`, `flutter_map 8.4.0`, `latlong2 0.10.1` y `pdfx 2.11.1`.
- `AppTestHarness` trae por defecto los dobles de los módulos nuevos: las pantallas del shell ya no llegan a Dio en las pruebas.
- Publicado en el commit `61755c0` y el PR #16. El recorrido en el emulador contra la API real (solo lectura) encontró tres fallos visuales, corregidos en la misma rama: campos invisibles sobre el fondo, la atribución del mapa bajo la barra de gestos y el «Aceptado» repetido en el detalle.

### Icono y rediseño visual (8 de diciembre de 2026)

- Esteban pidió un icono con las caras del equipo. Se rehicieron los recortes porque los primeros tenían colores y bordes poco profesionales. Eligió la variante «Claro»: las dos caras a color sobre un degradado radial claro, como icono adaptable de Android.
- Rediseño con el estilo minimalista de una plantilla de Figma (solo el estilo): tarjetas y botones en relieve, degradado en la acción principal, iconos de color por sección y barra inferior propia.
- La app sigue el modo claro u oscuro del teléfono (`ThemeMode.system`). Los colores salen de `AppPalette` y `AppSection`. Detalle en `docs/VISUAL_STYLE.md`.
- `FieldsOnBackground` se eliminó: los campos del tema nuevo se ven igual sobre el fondo que dentro de una tarjeta.

### REL-001 (8 de diciembre de 2026)

- Decisiones de Esteban: clave de firma propia, mantener el paquete `com.example.facturacion_electronica` y publicar en Google Drive (el repositorio de GitHub es privado).
- `build.gradle.kts` lee `android/key.properties` si existe; si no, firma con la clave de depuración, así cualquiera del equipo puede compilar sin el keystore. El keystore y `key.properties` quedan fuera del repositorio.
- Se publica la APK universal (unos 58 MB) para que instale en cualquier teléfono con Android 7 o superior.
- El enlace se comprobó sin sesión: la página de Drive y la descarga directa sirven el mismo archivo.

### QA-001, EXT-001 y defensa (8 de diciembre de 2026)

- La rúbrica otorga cada módulo solo si sus llamadas aparecen en la bitácora: las acciones que escriben (CRUD, compartir, adjuntos, foto, foro) hay que hacerlas una vez desde la APK, no basta con las pruebas automáticas.
- Seguridad: los enlaces que llegan de la API se abren solo si son `https`, `mailto` o `whatsapp`.
- Extras: no suben la nota de 20, compensan puntos perdidos. Esteban eligió Mi empresa (arregla el logo de relleno del PDF) y Tasas (solo lectura); ambos en Perfil → Herramientas.
- `GET /tasas` real: base `DOP`, 11 monedas, `conversion` solo si se envía `monto`. El conversor deja la cuenta a la API y valida el monto en centésimas.
- Riverpod 3 reintenta por defecto hasta 10 veces un provider que falla; se desactivó en toda la app con `ProviderScope(retry: noAutomaticRetry)` para no repetir llamadas sin que el usuario lo pida.
- Las guías de defensa atribuyen a cada integrante lo que muestra el historial de Git: Charleny, UI-001 y CLI-001; Esteban, el resto con Claude. Los módulos de Charleny que hizo Esteban se presentan como de Esteban.
- Antes de la entrega: el repositorio es privado y `main` (rama por defecto) está atrasada respecto a `develop`.

## Lecciones

- Verificar siempre la rama de destino de los PR (`develop`). GitHub propone `main` en el selector «base»: así entraron por error el #3, el #9 y el #11. Si ocurre, no revertir en `main`; abrir otro PR de la misma rama hacia `develop`. Para evitarlo: cambiar la rama por defecto del repositorio a `develop` o crear el PR con `gh pr create --base develop`.
- El tablero de Trello es privado: hay que iniciar sesión en el navegador integrado para consultarlo.
- La rama de trabajo se crea una vez; para volver a ella se usa `git checkout <rama>` sin `-b`.
- En este equipo el emulador `Pixel_7_Pro` solo arranca con `-gpu swiftshader_indirect -no-snapshot-load` (unos 54 s); con la GPU automática se queda en `offline`.
- En PowerShell, `adb exec-out screencap -p > archivo.png` corrompe la imagen: usar `adb shell screencap` seguido de `adb pull`.
- `flutter test integration_test` sobrescribe `app-debug.apk` con la versión de prueba: recompilar la APK antes de instalarla o compartirla.
- Las capturas de las pruebas de widget usan una fuente de prueba en los botones; para revisar la tipografía real hay que usar el emulador o un dispositivo.
- Antes de una prueba real, confirmar en el portal del estudiante («Usuarios») el correo exacto de la cuenta de pruebas. En AUTH-003 se perdieron 4 resets por usar correos sin cuenta: el de AUTH-001 tiene un dígito de más. La pestaña «Llamadas al API» sirve como evidencia de la bitácora.
- Cada pantalla con fondo propio debe fijar su `SystemUiOverlayStyle`: si no, hereda el de la pantalla anterior.
- En las pruebas de widget, tras `context.push`, `currentConfiguration.uri` informa la ruta base: hay que comprobar la pantalla visible.
- Un `SnackBar` que debe sobrevivir a una redirección se muestra con el `ScaffoldMessenger` capturado antes del `await`.
- Desde Git Bash, `adb pull /sdcard/...` necesita `MSYS_NO_PATHCONV=1`; sin eso la ruta del dispositivo se convierte en una de Windows y no se guarda nada.
- Python con `-I` ignora `PYTHONIOENCODING`: para texto con emojis hay que escribir en un archivo UTF-8, no en la consola.
- Las pantallas con WebView no admiten `pumpAndSettle` en `integration_test`: avanzar fotogramas hasta que aparezca el elemento (`pumpUntil`).
- Antes de usar el emulador, revisar la memoria de la PC: con casi toda comprometida, Gradle tardó 77 min, el sistema Android del emulador se cayó y aparecieron ANR que tapan las capturas. Arrancar el emulador con `-memory 2048` y repetir solo cuando se haya estabilizado. Revisar siempre las capturas: en un emulador lento pueden salir tarde o con un diálogo encima.
- `fake_async` no es una dependencia directa: para probar temporizadores de un controlador se usa `testWidgets` y `tester.pump(duración)`, que avanza un reloj simulado. Hay que liberar el `ProviderContainer` dentro de la prueba para que no queden temporizadores pendientes.
- Antes de implementar un cálculo de la API, comprobar con pocas llamadas reales cómo redondea y qué significa cada campo: el contrato no dice si `descuento` es monto o porcentaje.
- Una rama creada antes de otra integración choca al fusionar: antes de abrir o fusionar un PR, comprobar los conflictos con `git merge-tree` (solo lectura) y fusionar `develop` en la rama si hace falta.
- Antes de crear un PR, revisar si ya existe uno para la rama (`gh pr view`): FAC-001 ya tenía el #13.
- Al manejar el emulador con `adb shell input`, no deslizar con el teclado abierto: el deslizamiento se convierte en escritura por gestos sobre el campo enfocado. Ocultar antes el teclado (`KEYCODE_BACK`) y revisar los campos en una captura antes de emitir.
- Las pantallas cortas (Perfil, formularios) usan `SingleChildScrollView`: con `ListView`, los elementos fuera de la ventana de prueba (800×600) no se construyen y `find.text` no los encuentra.
- En las pruebas de widget, después de `ensureVisible` hace falta un `pump()` antes de `tap`: si no, el toque usa la posición anterior al desplazamiento.
- Un campo rellenado con el color de fondo desaparece si el formulario va directamente sobre el fondo. Desde el rediseño, los campos usan su propio color hundido (`AppPalette.field`).
- La matrícula entra con `String.fromEnvironment`: toda APK (depuración o release) se compila con `--dart-define-from-file=.env`, o la app falla con `API_NOT_CONFIGURED`.
- Detener una tarea en segundo plano no detiene Gradle: antes de volver a compilar, comprobar que no quede un proceso de compilación; dos compilaciones a la vez fallan con `!zip.isFile()`.
- El lanzador de Android guarda los iconos en caché: tras instalar un icono nuevo hay que ejecutar `adb shell am force-stop com.google.android.apps.nexuslauncher`. El cajón de apps del emulador se abre con `adb shell input keyevent 284`.
- Para dar a todos los botones un degradado o un relieve desde el tema se usa `ButtonStyle.backgroundBuilder`. Un botón concreto vuelve al fondo normal con `backgroundBuilder: (context, states, child) => child!`.
- Para revisar el modo oscuro en el emulador se usa `adb shell cmd uimode night yes` (`no` para volver al claro). La app cambia sin reiniciarse.
- Antes de subir más commits a una rama con PR, comprobar que el PR siga abierto (`gh pr view <n> --json state`). El PR #16 se fusionó con su primer commit, y los tres siguientes tuvieron que ir en el PR #17.
- Las contraseñas de `key.properties` no se pegan en PowerShell línea a línea (cada línea se ejecuta como un comando). Se escriben con un script que las pide con `Read-Host -AsSecureString` y se comprueban con `keytool -list` antes de compilar.
