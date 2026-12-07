# Integración de UI-001 con la sesión (AUTH-002)

Rama: `feature/dev-003-android-apk` (base `develop`, `ce6f04b`). Fecha: 6 de diciembre de 2026.

Este documento describe cómo se conectaron las pantallas de UI-001 (Charleny) con la gestión de sesión de AUTH-002 y qué ajustes visuales se hicieron.

## 1. Diagnóstico inicial

Línea base de `develop` tras el PR #6: `flutter analyze` sin observaciones y `flutter test` con 118 aprobadas y 2 omitidas.

| # | Problema | Efecto |
|---|---|---|
| 1 | No se restauraba la sesión al arrancar | Siempre se mostraba el login aunque hubiera una sesión guardada |
| 2 | El router no tenía `redirect` ni `refreshListenable` | `/home` era accesible sin sesión; un 401 o la expiración no devolvían al login |
| 3 | `AuthSessionScope` no estaba conectado | No se revisaba la expiración al volver del segundo plano |
| 4 | Sin pantalla para `debe_cambiar_clave` | El usuario quedaba atascado en el login con un aviso |
| 5 | Avisos duplicados en el registro | `LoginScreen` seguía montada bajo `RegisterScreen` y ambas mostraban el error |
| 6 | Navegación dentro de los listeners de las pantallas | Lógica de acceso repartida entre pantallas |
| 7 | Sin logout | No había forma de cerrar la sesión |
| 8 | HTTP 429 sin tiempo de espera visible | El usuario no sabía cuánto esperar |
| 9 | Sin matrícula configurada, aviso genérico | «No se pudo completar la solicitud» |
| 10 | `PlaceholderScreen` sin uso | Código muerto |

## 2. Flujo de navegación

```
           ┌──────────── restaurando ────────────┐
 arranque ─┤                                      ▼
           │                              /inicio (SplashScreen)
           │             error temporal ──► Reintentar / Cerrar sesión
           │
           ├─ sin sesión, 401 o expirada ──► /login ◄──► /register
           ├─ debe_cambiar_clave ──────────► /cambiar-clave (solo logout)
           └─ sesión válida ───────────────► /home (MainShell)
```

`AuthRouteGuard.redirect` decide todas las redirecciones. Las pantallas no navegan según el estado de la sesión; la única excepción es el regreso al login tras un registro correcto.

| Ruta | Pantalla | Acceso |
|---|---|---|
| `/inicio` | `SplashScreen` | Solo mientras se restaura o si la verificación falló por un error temporal |
| `/login` | `LoginScreen` (UI-001) | Pública |
| `/register` | `RegisterScreen` (UI-001) | Pública |
| `/cambiar-clave` | `PasswordChangeRequiredScreen` | Solo con `debe_cambiar_clave` |
| `/home` | `MainShell` (UI-001) | Sesión autenticada |
| `/recuperar-clave` | `PasswordRecoveryScreen` (AUTH-003) | Pública |
| `/cuenta/cambiar-clave` | `ChangePasswordScreen` (AUTH-003) | Sesión autenticada |

Desde AUTH-003, `/cambiar-clave` contiene el formulario de cambio obligatorio. Ver `docs/PASSWORD_MANAGEMENT.md`.

Las rutas están en `AuthRoutes` (`lib/features/auth/application/auth_route_guard.dart`) y son las mismas de UI-001.

## 3. Cambios funcionales

### Arranque, sesión y router

- **`lib/app/app.dart`**
  - Envuelve `MaterialApp.router` con `AuthSessionScope`, que lanza la restauración automática y revisa la expiración al volver del segundo plano.
  - Usa un `ScaffoldMessenger` raíz y un único listener de mensajes de sesión (`authFeedbackMessage`). Cada aviso aparece una sola vez y sigue visible después de las redirecciones; por ejemplo, «Tu sesión ha expirado» se ve ya en el login.
- **`lib/app/routes/app_router.dart`**
  - Arranca en `/inicio`.
  - Conecta `redirect` con `AuthRouteGuard` y `refreshListenable` con `authRouterRefreshProvider`.
  - Añade las rutas `/inicio` y `/cambiar-clave`.
- **`AuthRouterRefresh`** solo avisa al router cuando cambia algo que afecta al acceso: autenticado, cambio obligatorio o reintento pendiente.
  - Antes avisaba en cualquier cambio de estado.
  - Un refresco en mitad de una navegación volvía a evaluar la ubicación anterior y deshacía el `pop()` del registro. Lo detectó la prueba de integración.

### Restauración sin conexión

- **`AuthState.canRetryRestore`** indica que la restauración falló por un error temporal y que la sesión guardada se conservó.
  - Errores temporales: sin red, HTTP 429, 5xx o un fallo de lectura del almacenamiento.
  - En ese estado el guard mantiene la pantalla de carga, que ofrece **Reintentar** (vuelve a ejecutar `authBootstrapProvider`) o **Cerrar sesión**.
  - Antes, sin conexión se enviaba al usuario al login aunque su sesión siguiera siendo válida.

### Pantallas y avisos

- **Logout:** en la pestaña Perfil de `MainShell`, con confirmación. La pestaña muestra la cuenta activa; el perfil completo sigue siendo PER-001 (Charleny).
- **Cambio obligatorio de contraseña:** `PasswordChangeRequiredScreen` bloquea el resto de la aplicación y solo permite cerrar la sesión. El formulario de cambio es AUTH-003 y no se implementó.
- **HTTP 429:** el aviso incluye la espera, por ejemplo «Podrás reintentar en 45 s.».
- **`API_NOT_CONFIGURED`:** si la APK se compiló sin `API_MATRICULA`, `AuthInterceptor` rechaza la solicitud sin enviarla y muestra un aviso claro.
- **Registro:** los avisos los muestra el listener global, así que ya no se duplican. Tras un registro correcto se vuelve al login.
- **Login:** la navegación tras autenticar la decide el guard.

## 4. Ajustes visuales (identidad de UI-001 conservada)

Se conservaron la paleta (azul marino `#0B1E3C`, verde `#2FA84F`, fondo `#F4F6F9`), la cabecera con degradado, la tarjeta superpuesta, los botones redondeados y los textos de Charleny.

| Ajuste | Motivo |
|---|---|
| `AuthFormLayout`: estructura común de cabecera y tarjeta | Login, registro y cambio de contraseña repetían el mismo bloque de unas 40 líneas |
| Color de superficie del tema en lugar de `Colors.white` fijo | Consistencia con `AppTheme` |
| Ancho máximo de 480 px para la tarjeta | En tabletas o en horizontal los campos ocupaban todo el ancho |
| El teclado se oculta al desplazar | Mejor manejo del teclado en pantallas pequeñas |
| Botón para ver u ocultar la contraseña, con tooltip accesible | Usabilidad y accesibilidad |
| `textInputAction` (Siguiente / Listo) y envío con Enter | El teclado avanza entre campos y envía el formulario |
| `AutofillGroup` y `autofillHints` | Compatibilidad con gestores de contraseñas |
| Sin autocorrección ni sugerencias en correo y contraseñas | Evita alteraciones del texto y sugerencias de contraseñas |
| Mayúscula inicial en nombre y apellido | Datos más limpios |
| Campos y enlaces desactivados durante la carga | Evita cambios o navegación mientras se envía el formulario |
| Enlace «¿Ya tienes cuenta? Inicia sesión» bajo el botón del registro | El registro no tenía AppBar ni botón visible para volver; mismo patrón que el enlace del login |
| `SplashScreen` con la marca (cuadro verde, fondo azul) | Pantalla de carga coherente con la cabecera de UI-001 |
| Nombre del lanzador «Facturación» (antes `facturacion_electronica`) | Nombre legible en Android |
| Iconos claros en la barra de estado en login, registro, cambio de contraseña y carga | En el emulador, los iconos oscuros apenas se veían sobre la cabecera azul |

`AppTextField` conserva su API original: los parámetros nuevos son opcionales.

## 5. Pruebas

- `test/app/app_session_integration_test.dart`: 15 pruebas de widget con la aplicación completa, el almacenamiento en memoria y fuentes remotas simuladas, sin llamadas reales. Cubren:
  - el arranque sin sesión y la restauración;
  - el 401 al restaurar y en una solicitud con sesión;
  - el reintento y el logout sin conexión;
  - el login correcto, un error único, el 429 y la validación;
  - el error de registro sin duplicar y el registro correcto;
  - las rutas protegidas, el logout con confirmación y el cambio obligatorio.
- `test/features/auth/application/auth_restore_retry_test.dart`: `canRetryRestore`, el refresco del router y `API_NOT_CONFIGURED`.
- `test/features/auth/presentation/auth_feedback_test.dart`: qué avisos se muestran y el formato de la espera.
- `integration_test/android_session_test.dart`: 6 pruebas (7 desde AUTH-003) en el dispositivo o emulador con el Android Keystore real; ver `docs/ANDROID_SETUP.md` §5.2.
- `test/widget_test.dart`: actualizado con `AppTestHarness`. Antes intentaba usar el almacenamiento seguro real, que no existe en las pruebas.

### Revisión visual

Se generaron capturas temporales de todas las pantallas con las fuentes Roboto y Material Icons, a tamaño de Pixel 7 (393 × 852) y de tableta horizontal (1280 × 800). Se eliminaron tras la revisión.

- Detectaron que el enlace de vuelta en la cabecera de la tarjeta del registro partía el título «Registro»; se movió bajo el botón.
- En el emulador `Pixel_7_Pro` (Android 17) la APK se ve igual que el diseño, con Roboto real. Allí se detectó y corrigió el contraste de la barra de estado. Resultados en `docs/ANDROID_SETUP.md` §5.3.
- La verificación final del ajuste visual se hará en un teléfono físico (DEV-003, prueba 13 de `docs/ANDROID_SETUP.md`).

## 6. Fuera de alcance

- Formulario de cambio de contraseña: implementado después en AUTH-003 (`docs/PASSWORD_MANAGEMENT.md`).
- Perfil, clientes, productos, historial, adjuntos y comprobantes: tareas de Charleny (PER-001, CLI-001, PRO-001, HIS-*, ADJ-001, COM-001/003).
- Dashboard: DASH-001.
