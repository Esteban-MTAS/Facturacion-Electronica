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
| AUTH-002 | Esteban | Persistencia, restauración, expiración, 401, logout y correcciones SEC-001 a 005 | Rama `feature/auth-002-session-management`, `docs/SESSION_MANAGEMENT.md` |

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

## Lecciones

- Verificar siempre la rama de destino de los PR (`develop`).
- El tablero de Trello es privado: hay que iniciar sesión en el navegador integrado para consultarlo.
