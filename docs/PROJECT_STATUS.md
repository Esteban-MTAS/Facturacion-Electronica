# Estado del proyecto — FACTURACION-ITLA

Última actualización: 6 de diciembre de 2026.

## Tarea actual

**Integración de UI-001 con AUTH-002 y preparación de DEV-003** (Ambos). Lista para publicarse; las pruebas físicas de DEV-003 siguen **pendientes**.

- Rama: `feature/dev-003-android-apk` (base `develop`, `ce6f04b`). Cambios sin commit.
- Integración de las pantallas de Charleny con la sesión: **terminada**. Ver `docs/UI_INTEGRATION.md`.
- **Auditoría de preintegración: aprobada**, sin cambios de código; solo se corrigieron datos de la documentación.
- **APK de depuración: compila.**
  - Está en `build\app\outputs\flutter-apk\app-debug.apk` (unos 234 MB): `minSdk` 24, `targetSdk` 36, sin copias de seguridad ni tráfico HTTP sin cifrar.
  - La APK final se compiló después de la corrección de la barra de estado y se verificó en el emulador.
- **Emulador:** `Pixel_7_Pro` operativo con `-gpu swiftshader_indirect -no-snapshot-load`; arranca en unos 30-54 s. Con la GPU automática se quedaba en `offline`.
- **Matrícula:** se entrega con `.env` y `--dart-define-from-file=.env`. Esteban ya creó `.env`; Git lo ignora (`.gitignore:2`) y no lo rastrea. Su contenido no se ha leído ni usado: la APK probada se compiló sin matrícula.

### Pruebas por tipo

| Tipo | Dónde | API | Resultado |
|---|---|---|---|
| Unitarias y de widget (`flutter test`) | PC | Simulada | 147 aprobadas |
| Reales de AUTH-001/002 (`auth_live_test`) | PC | **Real** | 2 omitidas: requieren las variables de entorno de Esteban; **no ejecutadas** |
| `integration_test` (6 pruebas) | Emulador Android 17, Keystore real | Simulada | 6 de 6 aprobadas sobre el código final |
| Manuales de la APK (instalación, apertura, segundo plano, cierre forzado, validación, navegación, barra de estado) | Emulador | Ninguna llamada | Sin fallos; `docs/ANDROID_SETUP.md` §5.3 |
| Físicas de DEV-003 (13 pruebas) | Teléfono | **Real** | **PENDIENTES**: no hay dispositivo; `docs/ANDROID_SETUP.md` §6 |

Ninguna prueba se ha ejecutado contra la API real en esta tarea.

Validaciones de código: `dart format` sin cambios, `flutter analyze` sin observaciones y `git diff --check` limpio.

### Criterios de aceptación de DEV-003 (Trello)

| Criterio | Estado |
|---|---|
| APK de depuración compilada | ✅ Cumplido |
| APK instalada | ⚠️ Solo en el emulador; falta el teléfono físico |
| Dispositivo Android real reconocido | ⏳ PENDIENTE: no hay dispositivo físico |
| Ambos integrantes pueden probar | ⏳ PENDIENTE: Charleny debe repetir la instalación con `docs/ANDROID_SETUP.md` |
| Evidencia | ⚠️ Capturas y resultados del emulador; faltan las del teléfono |
| Hot reload probado | ⏳ PENDIENTE: `flutter run --dart-define-from-file=.env` con un dispositivo |
| Revisión por el otro integrante | ⏳ PENDIENTE |

**DEV-003 no puede cerrarse** hasta ejecutar las pruebas físicas. La tarjeta debe seguir abierta en Trello.

## Estado del tablero (consulta del 6 de diciembre de 2026)

| Lista | Tarjetas |
|---|---|
| Completado | REQ-001, DEV-001, DEV-002, GIT-001, ADM-001, ARC-001, API-001, AUTH-001, AUTH-002, UI-001 |
| En progreso (Charleny) | CLI-001, PRO-001, HIS-001, HIS-002, HIS-003, PER-001, ADJ-001, COM-001, COM-003 |
| Por hacer | DEV-003 (Ambos), AUTH-003, COM-002, FAC-001, FAC-002, FAC-003, DASH-001 (Esteban), UI-002 (Ambos) |
| Backlog | QA-001, ENT-001, ENT-003, EXT-001 (Ambos), REL-001 (Esteban), ENT-002 (Charleny) |

## Siguientes actividades (en orden)

1. **Publicar la integración** (Esteban): commit, push de `feature/dev-003-android-apk`, PR hacia **`develop`** y revisión de Charleny.
2. **AUTH-003 — Recuperación y cambio de contraseña** (Claude), en una rama nueva que prepara Esteban. Sustituye el bloqueo provisional de `/cambiar-clave`.
3. **Pruebas físicas de DEV-003** (Esteban y Charleny), cuando haya un teléfono: compilar con `--dart-define-from-file=.env`, instalar y ejecutar `docs/ANDROID_SETUP.md` §6 y `flutter test integration_test -d <id>`.
4. **Prueba real de AUTH-002** contra la API (pendiente desde AUTH-002): con las variables de entorno de Esteban y `AUTH_TEST_REGISTER=0`.
5. COM-002, FAC-001…: según prioridades y dependencias.

## Dependencias y bloqueos

- Cerrar DEV-003 depende de tener un dispositivo físico. No bloquea el desarrollo, porque se valida en el emulador.
- FAC-001 depende de CLI-001 y PRO-001 (Charleny).
- La pestaña Perfil es provisional (cuenta activa y logout) hasta PER-001 (Charleny).

## Limitaciones conocidas

- Persistencia en el Android Keystore verificada solo en el emulador; falta el teléfono físico.
- No se ha probado ninguna operación real contra la API desde la APK.
- La APK de depuración pesa unos 234 MB; con `--target-platform android-arm64` se reduce.
- El arranque en frío muestra la pantalla de inicio nativa de Android (blanca, con el icono de Flutter) antes de la pantalla de carga azul. El icono del lanzador sigue siendo el de Flutter.
- Varios archivos de trabajo usan LF y el equipo tiene `core.autocrlf=true`: Git muestra avisos de conversión a CRLF, pero el índice guarda LF y el contenido versionado no cambia.
- En tabletas horizontales la tarjeta de login está centrada y el texto de la cabecera, alineado a la izquierda (diseño de UI-001).
