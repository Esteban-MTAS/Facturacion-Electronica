# AUTH-003 — Recuperación y cambio de contraseña

## 1. Información general

- Responsable: Esteban (implementación con Claude).
- Rama: `feature/auth-003-password-recovery` (base `develop`, `9ce0e91`).
- Dependencias: AUTH-001, AUTH-002 e integración DEV-003.
- Fecha: 6 de diciembre de 2026.
- Estado: implementado y probado con la API simulada y con la **API real** (6 de diciembre de 2026, 18:42, con la autorización expresa de Esteban). La prueba real pasó y la bitácora del portal registra todas las llamadas.

### Criterios de aceptación (Trello)

| Criterio | Estado |
|---|---|
| Clave temporal visible al usuario | ✅ Se muestra en pantalla, con un botón para ocultarla |
| Cambio obligatorio antes de continuar | ✅ El guard bloquea todas las rutas protegidas hasta cambiarla |
| Cambio normal funcional | ✅ Desde Perfil (acceso provisional hasta PER-001) |
| Bitácora y errores validados | ✅ Errores validados con la API simulada y con 404/401 reales; la bitácora del portal registra el ciclo real completo (sección 6) |
| Evidencia (PR, commit, captura o prueba) | ✅ Pruebas automatizadas y capturas del emulador; el PR lo abre Esteban |
| Revisión por el otro integrante | ⏳ Pendiente (Charleny) |

## 2. Contratos (OpenAPI 1.5.0)

| Método | Endpoint | Autorización | Cuerpo | Respuestas declaradas |
|---|---|---|---|---|
| POST | `/auth/reset` | Matrícula | `{correo}` | 200 `{ok, mensaje, clave_temporal}`; 404 «Correo no registrado» |
| POST | `/auth/cambiar-clave` | Token de sesión | `{nueva (mín. 6), actual?}` | 200 «Clave actualizada» (sin esquema); 401 |

- La clave temporal dura **1 hora** y es de **un solo uso** (descripción del contrato).
- `actual` no es necesaria si la sesión se abrió con una clave temporal.
- `/auth/reset` no declara 429 en su ruta, pero la sección general de OpenAPI agrupa login, recuperación y registro en un límite de 20 por minuto. El 429 se trata igual que en el resto de la API (`Retry-After` / `reintentar_en`, bloqueo compartido).
- **El contrato no indica si la sesión sigue siendo válida tras el cambio.** La aplicación lo comprueba (sección 4). **En la API real la sesión se conserva**: `GET /auth/me` devolvió 200 tras el cambio obligatorio y tras el voluntario. La rama que pide un nuevo login se mantiene como defensa.
- No se inventaron códigos ni campos. Un 200 sin `clave_temporal` se trata como respuesta inválida (`INVALID_RESPONSE`).
- **Observado en la API real (6 de diciembre de 2026):** con un correo sin cuenta para la matrícula, `/auth/reset` responde 404 con `codigo: USUARIO_NO_EXISTE`. OpenAPI no declara ese código. La aplicación muestra el mensaje del servidor y no necesita tratarlo de forma especial. El registro HTTP solo mostró `POST` y `404`, sin correo ni ruta.

## 3. Flujos

```
Login ──«¿Olvidaste tu contraseña?»──► /recuperar-clave (pública)
   correo ──► POST /auth/reset ──► clave temporal en pantalla
   «Entrar con la clave temporal» ──► login ──► debe_cambiar_clave
                                               │
                                               ▼
                         /cambiar-clave (obligatorio, bloquea la app)
                         nueva + confirmación ──► POST /auth/cambiar-clave
                                               │
                     ┌─────────────────────────┴─────────────────────────┐
             GET /auth/me 200 o error temporal                    GET /auth/me 401
             sesión conservada ──► /home                 cierre local ──► /login con aviso

Perfil ──«Cambiar contraseña»──► /cuenta/cambiar-clave (protegida)
   actual + nueva + confirmación ──► POST /auth/cambiar-clave ──► vuelve al inicio
```

| Ruta | Pantalla | Acceso |
|---|---|---|
| `/recuperar-clave` | `PasswordRecoveryScreen` | Pública |
| `/cambiar-clave` | `PasswordChangeRequiredScreen` | Solo con `debe_cambiar_clave` |
| `/cuenta/cambiar-clave` | `ChangePasswordScreen` | Sesión autenticada sin cambio pendiente |

## 4. Decisiones técnicas

- **Controladores propios con `autoDispose`:**
  - `PasswordRecoveryController` guarda la clave temporal solo en memoria y la descarta al salir de la pantalla.
  - `PasswordChangeController` gestiona el formulario.
  - Ninguno modifica `AuthState` mientras se envía la solicitud, así que el router no se refresca durante el cambio.
- **Sin solicitudes duplicadas:** la recuperación ignora nuevos envíos mientras carga o después del éxito (`startOver()` permite otra). Los botones se desactivan durante la carga.
- **`cambiar-clave` usa `ApiAuth.explicitSession(token)`:** un 401 ahí es ambiguo (contraseña actual incorrecta o sesión inválida). Por eso no dispara el cierre global de sesión. `AuthController.verifySessionAfterPasswordRejection` consulta `GET /auth/me`:
  - con 401 se invalida la sesión;
  - en otro caso la sesión se conserva y se muestra «La contraseña actual no es correcta.».
- **Tras un 200** (`AuthController.applyPasswordChange`), se consulta `GET /auth/me` con el mismo token:
  - Con 200 o un error temporal, la sesión se conserva, se guarda con `debe_cambiar_clave = false` y se va al inicio (`PasswordChangeOutcome.sessionKept`).
  - Con 401, la sesión se cierra en local sin revocación remota y se vuelve al login con «Contraseña actualizada. Inicia sesión con tu nueva contraseña.» (`reloginRequired`).
- **Cambio obligatorio:** solo pide la nueva contraseña y su confirmación, porque el contrato no exige `actual`. Ofrece «Cerrar sesión» con confirmación.
- **Cambio voluntario:** pide la contraseña actual. La nueva debe tener al menos 6 caracteres, ser distinta de la actual y coincidir con la confirmación.
- **Clave temporal en pantalla:** se muestra visible por defecto, en tipografía monoespaciada, con un botón para ocultarla. No se ofrece copiarla al portapapeles.
- **404 de `/auth/reset`:** se muestra el mensaje del servidor. Si no trae mensaje: «No hay ninguna cuenta registrada con ese correo.».
- **Avisos:** los errores se muestran en `SnackBar` con la espera del 429 (`messageWithRetry`). El aviso de éxito lo muestra el formulario con el `ScaffoldMessenger` raíz capturado antes del `await`, porque la pantalla obligatoria desaparece durante la redirección.
- **Barra de estado de `MainShell`:** se fijaron iconos oscuros (`SystemUiOverlayStyle.dark`). Antes heredaba el estilo claro de las pantallas de autenticación y los iconos no se veían sobre el fondo claro. El defecto venía de DEV-003 y se detectó en las capturas de esta tarea.

## 5. Seguridad

- Las contraseñas y la clave temporal **nunca** se guardan en almacenamiento persistente. La prueba en el emulador lee el contenido cifrado del Keystore y comprueba que no las contiene.
- El registro HTTP solo incluye método y código. Las pruebas comprueban que no aparecen el correo, la clave temporal ni la contraseña.
- `PasswordReset.toString()` omite la clave temporal.
- Los modos de autorización son los del contrato: matrícula para `/auth/reset` y token para `/auth/cambiar-clave`.
- No hay credenciales reales en el código ni en las pruebas. Los valores simulados son `20240000`, `token_simulado`, `clave_simulada` y `TmpSim42`.

## 6. Pruebas

| Archivo | Tipo | Pruebas |
|---|---|---:|
| `test/features/auth/data/password_repository_test.dart` | Modelos, servicio remoto y repositorio (adaptador HTTP simulado) | 15 |
| `test/features/auth/application/password_flows_test.dart` | Validadores, guard, controladores y regresión | 30 |
| `test/app/password_flows_app_test.dart` | Widget con la aplicación completa | 14 |
| `integration_test/android_session_test.dart` (grupo AUTH-003) | Emulador, Keystore real, API simulada | 1 |
| `test/features/auth/data/auth_password_live_test.dart` | **Real**, omitida por defecto | 1 (ejecutada una vez: aprobada) |

Escenarios cubiertos:

- **Recuperación:** éxito, correo inválido, 404, sin conexión, 429 con espera, respuesta sin clave y envíos duplicados.
- **Cambio obligatorio:** bloqueo de rutas, sesión restaurada, contraseñas distintas, fallo del servidor, éxito con sesión conservada y éxito con nuevo login.
- **Cambio voluntario:** éxito, contraseña actual incorrecta, sesión invalidada, cancelación y acceso sin sesión.
- **Regresión de AUTH-001 y AUTH-002:** todas las pruebas anteriores siguen aprobadas.

### Prueba real

**Resultado (6 de diciembre de 2026, 18:42): aprobada.**

- Pasos 1 a 5 correctos. Sesión tras el cambio obligatorio y tras el voluntario: `sessionKept`.
- La contraseña de la cuenta quedó en el valor final elegido por Esteban, que no se registra aquí.
- El registro local solo mostró método y código, sin datos sensibles.
- Bitácora del portal, en orden:
  1. `POST /auth/reset` 200
  2. `POST /auth/login` 200
  3. `POST /auth/cambiar-clave` 200
  4. `GET /auth/me` 200
  5. `POST /auth/cambiar-clave` 200
  6. `GET /auth/me` 200
  7. `POST /auth/logout` 200
  8. `POST /auth/login` 200
  9. `POST /auth/logout` 200
- Intentos previos fallidos, sin efectos sobre ninguna cuenta:
  - uno se detuvo en la validación local;
  - cuatro `POST /auth/reset` devolvieron 404 `USUARIO_NO_EXISTE` porque se usaron correos sin cuenta en la matrícula;
  - un `POST /auth/login` de diagnóstico devolvió 401 `CREDENCIALES`.
- La cuenta de pruebas vigente es el usuario creado el 6 de diciembre; el portal muestra su correo.

Requisitos para volver a ejecutarla:

Modifica la contraseña de la cuenta de pruebas y la restaura al final, en unas 9 llamadas sin bucles. Solo se ejecuta si se definen estas variables de entorno:

- `AUTH_TEST_ENABLED=1`
- `AUTH003_LIVE_ENABLED=1`
- `AUTH_TEST_MATRICULA`
- `AUTH_TEST_EMAIL`
- `AUTH_TEST_PASSWORD`
- `AUTH_TEST_NEW_PASSWORD` (contraseña intermedia: mínimo 6 caracteres y distinta de la actual)

```powershell
flutter test test/features/auth/data/auth_password_live_test.dart --reporter expanded
```

Registra si la API conserva o cierra la sesión tras el cambio. Si falla después del cambio obligatorio, la cuenta queda con `AUTH_TEST_NEW_PASSWORD` y el aviso final lo indica.

## 7. Riesgos y limitaciones

- **Sesión tras el cambio:** verificada en la API real (se conserva). Si el profesor cambiara ese comportamiento, la aplicación ya cubre el caso contrario.
- **El token emitido antes del cambio sigue siendo válido después.** Es probable que otras sesiones abiertas de la cuenta tampoco se cierren al cambiar la contraseña; no se ha comprobado. La aplicación no puede cerrarlas: depende de la API.
- **Enumeración de cuentas:** el 404 de `/auth/reset` revela si un correo está registrado. Es un comportamiento de la API; la aplicación solo muestra el mensaje.
- **Clave temporal visible:** puede aparecer en capturas de pantalla o en la miniatura de aplicaciones recientes, porque no se activó `FLAG_SECURE`. Es una decisión consciente: el mandato exige mostrar la clave.
- **Acceso provisional desde Perfil:** la pestaña Perfil de `MainShell` es provisional hasta PER-001 (Charleny). PER-001 puede mover el acceso con `context.push(AuthRoutes.accountPassword)`.
