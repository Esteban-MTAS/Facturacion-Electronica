# Estado del proyecto — FACTURACION-ITLA

Última actualización: 6 de diciembre de 2026.

## Tarea actual

**AUTH-003 — Recuperación y cambio de contraseña** (Esteban). Implementado, probado contra la API real y listo para publicarse.

- Rama: `feature/auth-003-password-recovery` (base `develop`, `9ce0e91`). Cambios sin commit.
- Detalle técnico: `docs/PASSWORD_MANAGEMENT.md`.
- Hecho:
  - Recuperación desde el login, con la clave temporal en pantalla.
  - Formulario de cambio obligatorio, que sustituye al bloqueo provisional.
  - Cambio voluntario desde Perfil (acceso provisional hasta PER-001).
  - Corrección de la barra de estado de `MainShell`.
- **APK de depuración** recompilada tras las pruebas de integración: `build\app\outputs\flutter-apk\app-debug.apk` (unos 245 MB), compilada sin matrícula.

### Pruebas por tipo

| Tipo | Dónde | API | Resultado |
|---|---|---|---|
| Unitarias y de widget (`flutter test`) | PC | Simulada | 206 aprobadas (147 previas + 59 de AUTH-003) |
| Reales (`auth_live_test`, `auth_password_live_test`) | PC | **Real** | Omitidas en `flutter test` (3). `auth_password_live_test` se ejecutó con autorización: **aprobada** |
| `integration_test` (7 pruebas) | Emulador `Pixel_7_Pro`, Android 17, Keystore real | Simulada | 7 de 7 aprobadas sobre el código final |
| Capturas de los flujos de AUTH-003 (9 pantallas) | Emulador | Simulada | Sin fallos; se detectó y corrigió la barra de estado de `MainShell` |
| Físicas de DEV-003 (13 pruebas) | Teléfono | **Real** | **PENDIENTES**: no hay dispositivo; `docs/ANDROID_SETUP.md` §6 |

**Prueba real de AUTH-003 (autorizada por Esteban): aprobada** el 6 de diciembre de 2026 a las 18:42.

- Recorrido completo: reset → login con la clave temporal → cambio obligatorio → cambio voluntario → logout y login con la contraseña final.
- La API **conserva la sesión** tras el cambio (`/auth/me` 200).
- La bitácora del portal registra las 9 llamadas, todas con 200. Detalle en `docs/PASSWORD_MANAGEMENT.md` §6.
- Intentos previos, sin efectos sobre ninguna cuenta:
  - uno se detuvo en la validación local;
  - cuatro `POST /auth/reset` devolvieron 404 `USUARIO_NO_EXISTE` porque se usaron correos sin cuenta en la matrícula;
  - un login de diagnóstico devolvió 401.
  - La causa se encontró en el portal del estudiante (consulta de solo lectura): la matrícula tiene 2 usuarios de prueba. El de AUTH-001 tiene un dígito de más en el correo, y el otro se creó el 6 de diciembre.
- **Cuenta de pruebas vigente:** el usuario creado el 6 de diciembre. Su contraseña es la «final» elegida por Esteban en esta prueba, y es la que deben usar desde ahora las pruebas reales.
- La bitácora también muestra, el 6 de diciembre a las 14:39, un ciclo real completo: `POST /usuarios` 201 → login 200 → `/auth/me` 200 → logout 200 → `/auth/me` 401. Corresponde a la prueba real de AUTH-001/002 con registro, que esta documentación daba como no ejecutada; falta que Esteban lo confirme.

Validaciones de código: `dart format` sin cambios, `flutter analyze` sin observaciones y `git diff --check` limpio.

### Criterios de aceptación de AUTH-003 (Trello)

| Criterio | Estado |
|---|---|
| Clave temporal visible al usuario | ✅ Cumplido |
| Cambio obligatorio antes de continuar | ✅ Cumplido |
| Cambio normal funcional | ✅ Cumplido (acceso provisional desde Perfil) |
| Bitácora y errores validados | ✅ Ciclo real registrado en la bitácora; errores validados con la API simulada y con 404/401 reales |
| Evidencia | ✅ Pruebas, prueba real, bitácora y capturas del emulador; falta el PR |
| Revisión por el otro integrante | ⏳ PENDIENTE (Charleny) |

## Estado del tablero (consulta del 6 de diciembre de 2026)

| Lista | Tarjetas |
|---|---|
| Completado | REQ-001, DEV-001, DEV-002, GIT-001, ADM-001, ARC-001, API-001, AUTH-001, AUTH-002, UI-001 |
| En progreso (Charleny) | CLI-001, PRO-001, HIS-001, HIS-002, HIS-003, PER-001, ADJ-001, COM-001, COM-003 |
| Por hacer | DEV-003 (Ambos), AUTH-003, COM-002, FAC-001, FAC-002, FAC-003, DASH-001 (Esteban), UI-002 (Ambos) |
| Backlog | QA-001, ENT-001, ENT-003, EXT-001 (Ambos), REL-001 (Esteban), ENT-002 (Charleny) |

Las tarjetas no se han movido: lo decide Esteban.

## Siguientes actividades (en orden)

1. **Publicar AUTH-003** (Esteban): commit, push de `feature/auth-003-password-recovery`, PR hacia **`develop`** y revisión de Charleny.
2. **Confirmar la prueba real de AUTH-002** (Esteban): la bitácora muestra un ciclo completo el 6 de diciembre a las 14:39. Si no fue esa prueba, ejecutarla con la cuenta vigente y `AUTH_TEST_REGISTER=0`.
3. **Retirar el archivo basura `t --reporter expanded`** de la raíz del repositorio (Esteban, `git rm`). Entró por error en el commit `c3321fd` de UI-001.
4. **Pruebas físicas de DEV-003** (Esteban y Charleny), cuando haya un teléfono: `docs/ANDROID_SETUP.md` §6 y `flutter test integration_test -d <id>`.
5. COM-002, FAC-001…: según prioridades y dependencias.

## Dependencias y bloqueos

- Cerrar DEV-003 depende de tener un dispositivo físico. No bloquea el desarrollo, porque se valida en el emulador.
- FAC-001 depende de CLI-001 y PRO-001 (Charleny).
- La pestaña Perfil es provisional (cuenta activa, cambio de contraseña y logout) hasta PER-001 (Charleny).

## Limitaciones conocidas

- No se ha probado ninguna operación real contra la API desde la APK.
- Tras el cambio de contraseña, el token anterior sigue siendo válido en la API real. Otras sesiones abiertas probablemente tampoco se cierran; no se ha comprobado.
- La clave temporal se ve en pantalla sin `FLAG_SECURE`: puede quedar en capturas o en la vista de aplicaciones recientes.
- El 404 de `/auth/reset` revela si un correo está registrado (comportamiento de la API).
- Persistencia en el Android Keystore verificada solo en el emulador; falta el teléfono físico.
- La APK de depuración pesa unos 245 MB; con `--target-platform android-arm64` se reduce.
- El arranque en frío muestra la pantalla de inicio nativa de Android (blanca, con el icono de Flutter) antes de la pantalla de carga azul. El icono del lanzador sigue siendo el de Flutter.
- Varios archivos de trabajo usan LF y el equipo tiene `core.autocrlf=true`: Git muestra avisos de conversión a CRLF, pero el índice guarda LF y el contenido versionado no cambia.
