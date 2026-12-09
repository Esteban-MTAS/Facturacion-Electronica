# CLAUDE.md — FACTURACION-ITLA

Instrucciones permanentes para trabajar en este repositorio.

## Proyecto

- Aplicación móvil Android (Flutter) de facturación electrónica real en TesteCF (DGII), con la API del profesor.
- Proyecto final ITLA (20 puntos). Integrantes: Esteban (coordinación técnica) y Charleny.
- Alias lógico: **FACTURACION-ITLA**. Con «Continuar FACTURACION-ITLA»:
  1. Leer `docs/PROJECT_STATUS.md` y `docs/PROJECT_MEMORY.md`.
  2. Revisar `git status`, la rama y el log.
  3. Consultar Trello en modo lectura.
  4. Proponer la siguiente tarea.

### Recursos

- API: https://factura.ia3x.com/apix
- OpenAPI: https://factura.ia3x.com/apix/docs/openapi.yaml
- Mandato: https://factura.ia3x.com/final/
- GitHub: https://github.com/Esteban-MTAS/Facturacion-Electronica
- Trello: https://trello.com/b/K705azHL (tablero privado; requiere sesión iniciada en el navegador)

## Reglas de Git (obligatorias)

- **Esteban ejecuta todas las operaciones que modifican Git o GitHub.** Claude NO ejecuta:
  - `add`, `commit`, `push`, `pull`, `fetch`, `merge`, `rebase`, `reset`, `restore`, `stash`, `checkout` ni `switch`.
  - Ninguna operación sobre ramas o Pull Requests, ni releases.
  - Ninguna modificación remota por CLI, API o MCP.
- Permitido solo lectura: `git status`, `git diff`, `git log`, `git show`, `git branch --show-current` y `git diff --check`.
- Al terminar una tarea, entregar a Esteban:
  - Los comandos exactos.
  - El mensaje de commit.
  - El título y la descripción del PR.
- No incluir líneas de atribución de IA (por ejemplo, «Generated with Claude Code» o «Co-Authored-By: Claude») en mensajes de commit ni en descripciones de Pull Requests.
- **La rama de integración es `develop`, no `main`.** Los PR #3, #9 y #11 se dirigieron por error a `main` (es la rama por defecto y GitHub la propone como base) y se corrigieron con otro PR de la misma rama hacia `develop`. Entregar el PR como comando `gh pr create --base develop`.
- No cambiar de rama. No descartar cambios locales.

## Trello

- Solo consulta. No mover tarjetas ni marcarlas como completadas sin autorización.
- Contrastar el responsable de cada tarjeta, no solo su columna.
- Las tareas de Charleny no se desarrollan sin autorización. El 8 de diciembre de 2026, Esteban autorizó terminar todo el proyecto: PRO-001, HIS-*, PER-001, ADJ-001 y COM-001/003 ya están implementadas (`docs/APP_MODULES.md`).

## Tecnología

Flutter 3.47.9 · Dart 3.13.7 · Riverpod 3.5 · GoRouter 18.1.5 · Dio 5.11.1 · flutter_secure_storage 11.2.0 · youtube_player_iframe 6.0.4 · url_launcher 6.3.3 · geolocator 14.2.0 · image_picker 1.2.4 · flutter_map 8.4.0 · latlong2 0.10.1 · pdfx 2.11.1 · Java 17 · minSdk 24.

No actualizar dependencias sin motivo. Verificar `pubspec.lock`.

## Arquitectura

- Feature-First (`lib/features/<módulo>/{domain,data,application,presentation}`).
- Infraestructura en `lib/core` y elementos compartidos en `lib/shared`.
- Ver `docs/ARCHITECTURE.md`.
- La lógica no va en las pantallas. Reutilizar lo existente antes de crear abstracciones nuevas.

### HTTP

- Usar siempre `apiClientProvider` con `ApiAuth.options(ApiAuthMode.x)`. La cabecera `Authorization` lleva la credencial sin `Bearer`.
- `ApiAuth.explicitSession(token)` se reserva para los flujos de autenticación: restauración, logout y `POST /auth/cambiar-clave` con su verificación (`GET /auth/me`).
- No desactivar el control de destino, el bloqueo por 429 ni el registro seguro.

### Sesión

- Ver `docs/SESSION_MANAGEMENT.md` y, para la contraseña, `docs/PASSWORD_MANAGEMENT.md`.
- Las rutas de acceso están en `AuthRoutes` y las decide `AuthRouteGuard`: `/recuperar-clave` (pública), `/cambiar-clave` (obligatorio) y `/cuenta/cambiar-clave` (voluntario).
- La prueba real de AUTH-003 cambia la contraseña de la cuenta de pruebas: solo con `AUTH003_LIVE_ENABLED=1` y la autorización expresa de Esteban.
- Controlador: `authControllerProvider`. Token global: `apiSessionTokenProvider`, que solo contiene tokens validados.

### Videos (COM-002)

- Ver `docs/VIDEO_MODULE.md`. `GET /videos` usa matrícula y devuelve videos de YouTube.
- El catálogo es `videoCatalogProvider`. El reproductor se crea con `videoPlaybackFactoryProvider` (interfaz `VideoPlayback`); en las pruebas, usar los dobles de `test/support/video_test_doubles.dart`.
- `youtube_player_iframe` no tiene mantenimiento y su sucesor exige Flutter ≥3.50: no migrar sin actualizar Flutter.

### Ubicación (FAC-002)

- Ver `docs/LOCATION_MODULE.md`. Las facturas llevan la ubicación real del teléfono: no inventar ni fijar coordenadas.
- FAC-003 obtiene la ubicación con `ref.read(locationControllerProvider.notifier).obtain()` justo antes de emitir y no envía la factura si devuelve `null`. Los campos salen de `toRequestFields()`.
- En las pruebas, usar los dobles de `test/support/location_test_doubles.dart`. No registrar coordenadas en los logs.
- La tarjeta de ubicación vive en el formulario de factura (FAC-001); ya no hay pantalla de comprobación aparte.

### Facturas (FAC-001)

- Ver `docs/INVOICE_FORM.md`. Ruta `/facturas/nueva` (`InvoiceRoutes`); controlador `invoiceFormControllerProvider` (autoDispose); catálogos `invoiceCatalogsProvider`.
- Montos en centavos y cantidades en centésimas (`int`). Usar `InvoiceCalculator`; no calcular con `double`.
- El teléfono calcula y `POST /facturas/calcular` confirma; si difieren, mandan los montos de la API.
- FAC-003 emite con `InvoiceRequest.issue(draft)` más `toRequestFields()` de la ubicación, solo si `readyToIssue`.
- Cliente y productos: a mano o desde los catálogos («Elegir de mis clientes», «Agregar de mi catálogo»). Una línea del catálogo envía `producto_id` mientras no cambien sus datos (`InvoiceLine.sameProductData`).
- En las pruebas, usar los dobles de `test/support/invoice_test_doubles.dart`.

### Emisión (FAC-003)

- Ver `docs/INVOICE_ISSUE.md`. `invoiceIssueControllerProvider` emite con `InvoiceRequest.issueBody` (campos + ubicación + `uid`); `invoiceStatusControllerProvider(factura)` consulta `/estado` cada 3 s.
- El `uid` se conserva mientras la factura no cambie: no generar uno nuevo por intento. Sin reintentos automáticos de la emisión.
- Emitir de verdad consume un NCF: solo con autorización expresa de Esteban. Las pruebas automáticas usan los dobles.

### Módulos de la app completa

- Ver `docs/APP_MODULES.md`. Pestañas: Dashboard, Facturas, Clientes, Productos y Perfil.
- Respuestas: `ApiResponse.requireOk` / `ApiResponse.parse` / `guardApi` y `JsonRead`; no repetir el manejo de errores en cada repositorio.
- «Mis facturas» usa `InvoiceHistoryRepository` (`invoiceHistoryRepositoryProvider`), separado del `InvoiceRepository` de FAC-001/003.
- Cámara, galería y enlaces externos pasan por `imagePickerServiceProvider` y `urlOpenerProvider`.
- En las pruebas, `AppTestHarness` incluye los dobles de `test/support/module_test_doubles.dart` (`app.modules`).
- Subir adjuntos o fotos y crear productos o preguntas en la API real deja datos en la cuenta de pruebas: solo con autorización de Esteban.

## API: reglas de consumo

- Verificar el contrato OpenAPI antes de interpretar respuestas. No inventar formatos.
- No hacer pruebas en bucle, no crear usuarios adicionales y no emitir facturas repetidas para depurar.
- Respetar 401, 429/Retry-After, idempotencia, GPS obligatorio y los límites de las consultas de estado.

## Credenciales y pruebas

- Nunca escribir credenciales reales en el código ni en la documentación.
- Pruebas reales:
  - Solo con variables de entorno: `AUTH_TEST_ENABLED`, `AUTH_TEST_REGISTER=0`, `AUTH_TEST_MATRICULA`, `AUTH_TEST_EMAIL`, `AUTH_TEST_PASSWORD` y `API_TEST_MATRICULA`.
  - No volver a registrar el usuario de pruebas.
- Valores ficticios en las pruebas: `20240000`, `token_simulado`, `clave_simulada`.
- Antes de entregar:
  - `dart format`
  - `flutter analyze`
  - `flutter test`
  - `git diff --check`
- No desactivar pruebas para que pasen. No inventar resultados.

## Memoria del proyecto

- `docs/PROJECT_MEMORY.md`: historial y decisiones técnicas.
- `docs/PROJECT_STATUS.md`: estado actual, pendientes y siguiente actividad.
- Actualizar ambos tras cada actividad significativa, sin secretos.
