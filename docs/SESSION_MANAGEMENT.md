# AUTH-002 — Persistencia y ciclo de vida de sesiones

## 1. Información general

- Responsable: Esteban.
- Rama: `feature/auth-002-session-management` (base `develop`, `547b9a5`).
- Dependencia: AUTH-001.
- Tarjeta Trello: AUTH-002 «Persistir sesión y cerrar sesión» (En revisión).
- Fecha: 6 de diciembre de 2026.

### Criterios de aceptación (Trello)

| Criterio | Estado | Evidencia |
|---|---|---|
| La sesión persiste tras reiniciar | Cumplido (lógica y emulador) | Pruebas de restauración con un nuevo `ProviderContainer`; en el emulador, restauración desde el Android Keystore real tras cerrar la app (`integration_test`). Falta el teléfono físico (DEV-003). |
| El logout limpia el token | Cumplido | Pruebas de cierre de sesión y de seguridad: token global, almacenamiento y marca. |
| Un 401 regresa al login | Cumplido | Invalidación global por HTTP 401 más `AuthRouteGuard`, conectados al router en DEV-003 y verificados con una prueba de widget (`test/app/app_session_integration_test.dart`). |
| Sin token en el código | Cumplido | Auditoría SEC-005 (sección 11). |
| Revisión por el otro integrante | Pendiente | Revisión del Pull Request por Charleny. |

## 2. Objetivo

Guardar el token de forma segura, restaurar la sesión al reiniciar la aplicación, validarla con el servidor, gestionar su expiración, reaccionar ante HTTP 401 y cerrar la sesión de forma fiable, incluso cuando el almacenamiento o la red fallan.

## 3. Arquitectura

```
lib/core/storage/
  secure_storage_service.dart       Abstracción + implementación Flutter Secure Storage
  storage_providers.dart            Providers Riverpod del almacenamiento
lib/core/network/
  api_auth_mode.dart                Modos de autenticación + ApiAuth.explicitSession()
  interceptors/auth_interceptor.dart  Inyección de credenciales (global o explícita)
  api_client_provider.dart          Dio compartido, token global, intermediario de HTTP 401
lib/features/auth/
  data/datasources/
    auth_local_data_source.dart     Sesión (auth.session.v1) y marca de cierre (auth.session.revoked.v1)
    auth_session_remote_data_source.dart  GET /auth/me y POST /auth/logout con token explícito
  application/
    auth_controller.dart            login, restoreSession, logout, invalidateSession, expiración
    session_termination_service.dart  Cierre seguro con escritura anticipada
    auth_route_guard.dart           AuthRouteGuard, bootstrap, refresco del router
    auth_lifecycle_observer.dart    Revisión al volver del segundo plano
  presentation/widgets/
    auth_session_scope.dart         Envoltorio: restauración automática + ciclo de vida
```

La lógica no depende de las pantallas: la presentación solo observa `authControllerProvider` y llama a sus métodos.

## 4. Componentes

| Componente | Responsabilidad |
|---|---|
| `SecureStorageService` | Interfaz de lectura, escritura y borrado. Permite sustituirla en pruebas. |
| `AuthLocalDataSource` | Serializa la sesión (sin contraseña) y la marca de cierre pendiente. Descarta datos corruptos o expirados. |
| `AuthSessionRemoteDataSource` | `validateSession(token:)`: `GET /auth/me` con autorización explícita. |
| `AuthLogoutRemoteDataSource` | `logout(token:)`: `POST /auth/logout` con autorización explícita. Un 401 cuenta como revocación confirmada. |
| `SessionTerminationService` | `terminate()` y `resumePending()`: cierre resistente a fallos. |
| `AuthController` (`authControllerProvider`) | Estado central de la sesión. |
| `apiSessionTokenProvider` | Token publicado para el resto de módulos. Solo contiene tokens validados. |
| `SessionInvalidationDispatcher` | Conecta el HTTP 401 de cualquier módulo con `invalidateSession()`. |
| `AuthRouteGuard` | Decide las redirecciones (función pura). |
| `authBootstrapProvider` / `authRestoringProvider` | Restauración inicial única y su estado de carga. |
| `AuthRouterRefresh` | `ChangeNotifier` para el `refreshListenable` de GoRouter. |
| `AuthLifecycleObserver` / `AuthSessionScope` | Revisión de la expiración al reanudar y arranque automático. |

## 5. Flujo de login

1. Valida el formulario (`AuthValidators`).
2. `POST /auth/login` (matrícula).
3. Rechaza sesiones sin token o ya expiradas (`INVALID_SESSION`).
4. Guarda la sesión en el almacenamiento seguro.
5. **Si el guardado falla (SEC-001):** la sesión **no** se activa y se revoca el token en el servidor mediante `terminate(revokeRemote: true)`. El estado queda en `SESSION_STORAGE_ERROR`, con un mensaje que indica si la revocación se confirmó.
6. Activa la sesión: publica el token global, fija el estado `authenticated` o `passwordChangeRequired` y programa el temporizador de expiración.

## 6. Persistencia segura

- Paquete: `flutter_secure_storage` 11.2.0. En Android usa AES-GCM, con la clave envuelta por RSA-OAEP en el Android Keystore. `resetOnError` es `true` por defecto: si el Keystore no puede descifrar los datos, se borran y el usuario debe iniciar sesión de nuevo.
- Clave `auth.session.v1`: `{token, expira (UTC), debe_cambiar_clave, usuario}`. **La contraseña nunca se guarda.**
- Clave `auth.session.revoked.v1`: `{token, expira, remote_confirmed}`. Solo existe mientras un cierre de sesión está incompleto.
- Android (SEC-004):
  - `allowBackup="false"` y `fullBackupContent="false"` impiden la copia en la nube en Android 11 o inferior.
  - `dataExtractionRules` excluye todos los dominios en `cloud-backup` y `device-transfer`, incluidos los `device_*`. Es necesario porque en Android 12 o superior `allowBackup="false"` no bloquea la transferencia de dispositivo a dispositivo.
  - `usesCleartextTraffic="false"`: solo HTTPS.
  - Permiso `INTERNET` declarado.
  - `minSdk`: 24, el valor por defecto de Flutter 3.47.9, que coincide con el mínimo de flutter_secure_storage 11.2.0. No se modificó.

## 7. Restauración y validación remota

`restoreSession()`, que se ejecuta una vez mediante `authBootstrapProvider` o `AuthSessionScope`:

1. Estado `loading`; el token global se mantiene en `null`.
2. Lee la marca de cierre pendiente y la sesión guardada. Si la lectura falla, devuelve `SESSION_STORAGE_ERROR`.
3. **Marca de cierre pendiente (SEC-002):**
   - Si corresponde a la sesión guardada, **no se restaura**: se reintenta la limpieza y el resultado es el estado inicial o `SESSION_CLEANUP_PENDING`.
   - Si corresponde a un token anterior, se procesa y la sesión nueva continúa.
4. Sin sesión guardada, pasa al estado inicial.
5. `GET /auth/me` con **autorización explícita (SEC-003)**: el token viaja solo en esa solicitud y no se publica.
6. Con HTTP 200 y la sesión vigente, se activa la sesión (el token se publica solo en este paso).
7. Con HTTP 401 o sesión inválida, se limpia y el estado pasa a `SESSION_EXPIRED`.
8. Con un error temporal (sin red, 429 o 5xx), la sesión **se conserva** para reintentar y el estado queda en `failure` sin sesión activa. Para reintentar: `ref.invalidate(authBootstrapProvider)` o `restoreSession()`.

Contrato verificado en `openapi.yaml`: `GET /auth/me` solo documenta «200 Datos del usuario», sin esquema. Por eso el cuerpo **no se interpreta**: basta con el código 200.

## 8. Expiración

- Temporizador programado hasta `expira`; al dispararse llama a `invalidateSession(token)`.
- Con la aplicación suspendida, el temporizador puede retrasarse. `AuthLifecycleObserver` llama a `checkSessionExpiration()` al recibir `AppLifecycleState.resumed`.
- Al reanudar no se consulta la API (evita consumo innecesario y el límite de peticiones). La revocación hecha en el servidor se detecta con el HTTP 401 global.
- `AuthRouteGuard` también trata como no autenticada una sesión cuyo `expira` ya pasó, aunque el temporizador no se haya ejecutado.

## 9. HTTP 401 global

- `apiClientProvider` añade un interceptor que, ante un 401 de una solicitud que usó el token global, notifica a `SessionInvalidationDispatcher`.
- `invalidateSession(token)` solo actúa si el token coincide con la sesión **actual** y con el token global. Así se ignoran las respuestas tardías de sesiones anteriores.
- Si llegan varios 401 simultáneos, solo se produce una invalidación: la primera deja la sesión en `null` y las demás se descartan.
- Las solicitudes con token explícito (restauración y logout) gestionan su propio 401 y **no** disparan la invalidación global.
- Un 401 en solicitudes con matrícula (por ejemplo, un login incorrecto) no afecta a la sesión.

## 10. Logout

`logout()`:

1. **SEC-003:** antes de cualquier `await`, limpia el token global, cancela el temporizador y pasa el estado a `loading`.
2. Obtiene el token de la sesión activa. Si no hay sesión activa (por ejemplo, tras una restauración fallida sin conexión), lee el de la sesión guardada para revocarlo.
3. `SessionTerminationService.terminate(revokeRemote: true)`:
   1. Escribe la marca `auth.session.revoked.v1` (escritura anticipada).
   2. Elimina la sesión local.
   3. Ejecuta `POST /auth/logout` con el token explícito.
   4. Si la sesión local se eliminó, elimina también la marca.
4. Resultados posibles:

| Resultado | Estado | Código |
|---|---|---|
| Todo correcto | `initial` | — |
| Local correcto y servidor sin confirmar | `failure` | `LOGOUT_REMOTE_ERROR` |
| Local fallido, con la marca registrada | `failure` | `SESSION_STORAGE_ERROR` (no se restaurará) |
| Local fallido y marca fallida | `failure` | `SESSION_CLEANUP_INCOMPLETE` |

Si el borrado local fue correcto pero el servidor no confirmó la revocación, el token **no** se conserva en el dispositivo para reintentar: se prioriza no dejar credenciales almacenadas. Ese token caduca por sí solo en `expira`.

## 11. Medidas de seguridad

| Id | Hallazgo | Corrección |
|---|---|---|
| SEC-001 | Un token emitido quedaba vivo si fallaba el guardado | Revocación remota inmediata; la sesión nunca se activa; mensaje distinto según se confirme o no la revocación. |
| SEC-002 | Una sesión cuya eliminación había fallado podía restaurarse | Marca persistente de cierre pendiente con escritura anticipada; bloquea la restauración y reintenta la limpieza. Una marca corrupta bloquea cualquier restauración. |
| SEC-003 | El token se publicaba antes de validarse y seguía publicado durante el logout | `ApiAuth.explicitSession()`: autorización limitada a una solicitud. El token explícito se retira de `extra` en el interceptor. Se conservan la validación de origen y ruta, la desactivación de redirecciones y el bloqueo compartido por HTTP 429. |
| SEC-004 | En Android 12 o superior no se bloqueaba la transferencia entre dispositivos | `data_extraction_rules.xml`, `fullBackupContent="false"` y `usesCleartextTraffic="false"`. |
| SEC-005 | Revisión de credenciales | Sin tokens, contraseñas ni matrículas reales en el código. Los valores de prueba son claramente ficticios (`token_simulado`, `clave_simulada`, `20240000`). Las pruebas reales usan variables de entorno. Los registros HTTP solo incluyen método y código, y los mensajes de depuración nunca contienen el token. `.gitignore` excluye `.env*`, `key.properties` y los almacenes de claves. |

### Escenarios que no se pueden garantizar

Si fallan a la vez **todas** las operaciones del almacenamiento seguro (borrar la sesión y escribir la marca) **y** el servidor no confirma la revocación, ningún mecanismo puede asegurar que la sesión no vuelva a cargarse en el siguiente arranque. En ese caso:

- El usuario recibe `SESSION_CLEANUP_INCOMPLETE`.
- La sesión en memoria queda bloqueada (sin token global).
- Si el servidor sí confirmó la revocación, la siguiente restauración recibirá un 401 en `/auth/me` y limpiará la sesión.
- Si tampoco lo confirmó, el token sigue siendo válido hasta `expira`. Es una limitación documentada.

## 12. Pruebas ejecutadas y resultados

Ejecución local del 6 de diciembre de 2026 (Flutter 3.47.9, Dart 3.13.7):

- `flutter analyze`: sin observaciones.
- `flutter test`: **118 aprobadas, 2 omitidas** (pruebas reales deshabilitadas por defecto), 0 fallidas.
- `git diff --check`: sin errores.
- `flutter build apk --debug`: compilación correcta. Solo valida el manifiesto y los recursos; no es la entrega de DEV-003.

| Grupo | Archivo | Pruebas |
|---|---|---:|
| Línea base previa (79) | varios | 79 |
| Controlador: SEC-001 | `auth_controller_test.dart` | +3 |
| Autorización explícita | `test/core/network/auth_explicit_session_test.dart` | 6 |
| Seguridad de sesión (SEC-002 y SEC-003, 401 concurrente) | `auth_session_security_test.dart` | 15 |
| Marca de cierre pendiente | `auth_pending_termination_test.dart` | 4 |
| Protección de rutas y bootstrap | `auth_route_guard_test.dart` | 8 |
| Ciclo de vida y `AuthSessionScope` | `auth_lifecycle_test.dart` | 3 |
| **Total** | | **118** |

Cambios en pruebas existentes, con su justificación técnica:

- Las clases falsas de `AuthSessionRemoteDataSource` (en `auth_logout_test`, `auth_session_expiration_test`, `auth_session_http_test` y `auth_session_restore_test`) adoptan la nueva firma `validateSession({required String token})`. Es un cambio de firma, no de aserciones.
- `auth_controller_test` sustituye `authLogoutRemoteDataSourceProvider` por un doble de prueba. La corrección SEC-001 llama a `POST /auth/logout` cuando falla el almacenamiento, y sin el doble la prueba existente haría una llamada real.

Escenarios cubiertos:
- Restauración sin Internet.
- Sesión con cambio obligatorio de contraseña.
- Expiración con la aplicación abierta.
- Regreso desde el segundo plano.
- 401 simultáneos y respuestas tardías.
- Fallos de lectura, escritura y borrado.
- Bloqueo de sesiones inválidas.
- Logout con error del servidor.
- Reinicio después del logout.
- Cierre inesperado durante el logout.

### Prueba real

`test/features/auth/data/auth_live_test.dart` (login → persistencia → reinicio → restauración → logout → 401 con el token revocado). Se ejecuta con variables de entorno suministradas por Esteban y `AUTH_TEST_REGISTER=0`. Resultado: ver `docs/PROJECT_STATUS.md`.

## 13. Limitaciones

- La persistencia en el Android Keystore se verificó en el emulador (Android 17) con `integration_test/android_session_test.dart`; falta verificarla en un teléfono físico (DEV-003).
- Al reanudar solo se revisa la expiración local, no la revocación remota.
- La revocación remota no confirmada no se reintenta una vez eliminada la sesión local (sección 10).

## 14. Integración con UI-001 (completada en DEV-003)

La conexión se hizo en la rama `feature/dev-003-android-apk`. Detalle en `docs/UI_INTEGRATION.md`.

1. **`lib/app/app.dart`:** `AuthSessionScope` envuelve `MaterialApp.router`. Un único listener muestra los mensajes de sesión en un `ScaffoldMessenger` raíz.
2. **`lib/app/routes/app_router.dart`:** `redirect` usa `AuthRouteGuard` y `refreshListenable` usa `authRouterRefreshProvider`. Las rutas están en `AuthRoutes`: `/inicio`, `/login`, `/register`, `/cambiar-clave` y `/home`.
3. **Pantalla de carga (`SplashScreen`):** se muestra mientras se restaura la sesión. Si la verificación falla por un error temporal (`AuthState.canRetryRestore`), conserva la sesión guardada y ofrece Reintentar o Cerrar sesión.
4. **Cambio obligatorio (`PasswordChangeRequiredScreen`):** bloquea la aplicación hasta cambiar la contraseña o cerrar la sesión. El formulario se implementó en AUTH-003 (`docs/PASSWORD_MANAGEMENT.md`).
5. **Logout:** pestaña Perfil de `MainShell`, con confirmación.
6. **`AuthRouterRefresh`** solo notifica cuando cambia el acceso (autenticado, cambio obligatorio o reintento pendiente), para no deshacer navegaciones en curso.

## 15. Uso desde otros módulos

- Para consumir endpoints con sesión: `ApiAuth.options(ApiAuthMode.session)` sobre `apiClientProvider`. El token global se inyecta solo y un 401 cierra la sesión automáticamente.
- No leer ni guardar el token directamente. No usar `ApiAuth.explicitSession()` salvo en flujos de autenticación: restauración, logout y, desde AUTH-003, `POST /auth/cambiar-clave` y su verificación con `GET /auth/me`.

## 16. Sesión tras el cambio de contraseña (AUTH-003)

- El cambio no pasa por `AuthStatus.loading`, así que el router no se refresca mientras se envía.
- Tras un 200 de `/auth/cambiar-clave` se verifica la sesión con `GET /auth/me` y el token explícito:
  - Con 200 o un error temporal, la sesión se conserva y se guarda con `debe_cambiar_clave = false`. La restauración posterior entra directamente al inicio.
  - Con 401, se cierra en local con `SessionTerminationService.terminate(revokeRemote: false)` y se pide iniciar sesión con la nueva contraseña.
- Un 401 del propio `/auth/cambiar-clave` no invalida la sesión de forma automática: primero se comprueba con `/auth/me`.
- **Verificado en la API real (6 de diciembre de 2026):** la sesión se conserva tras el cambio obligatorio y tras el voluntario.
- Detalle completo en `docs/PASSWORD_MANAGEMENT.md`.
- Para saber si hay sesión: `ref.watch(authControllerProvider).isAuthenticated` o `.user`.
- No llamar a `restoreSession()` manualmente fuera del arranque; usar `authBootstrapProvider`.
