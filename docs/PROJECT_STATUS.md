# Estado del proyecto — FACTURACION-ITLA

Última actualización: 7 de diciembre de 2026.

## Tarea actual

**COM-002 — Videos: miniatura y reproducción** (Esteban). Implementado y probado: en el PC con la API simulada y con una lectura real, y en el emulador Android con el catálogo real y la reproducción real de YouTube. Publicado con el **PR #9**, que se fusionó por error en `main` el 7 de diciembre; falta llevarlo a `develop`.

- Rama: `feature/com-002-videos` (base `develop`, `071f44e`). Commit `20d70f4`, subido a `origin`.
- `main` contiene COM-002 y `develop` no. Se corrige con un PR de `feature/com-002-videos` hacia `develop`, sin revertir nada en `main`.
- Detalle técnico: `docs/VIDEO_MODULE.md`.
- Hecho:
  - Catálogo `GET /videos` (matrícula) con miniaturas, estados de carga, vacío y error, reintento y actualización.
  - Reproducción en la app (IFrame Player API de YouTube en un WebView) con reproducir y pausar, errores, pausa en segundo plano y liberación de recursos.
  - Alternativa «Abrir en YouTube».
  - Acceso provisional: botón «Ver videos de facturación» en la pestaña Dashboard.
- Dependencias nuevas: `youtube_player_iframe` 6.0.4 y `url_launcher` 6.3.3. Sin permisos Android nuevos.
- **APK de depuración** recompilada tras las pruebas de integración: `build\app\outputs\flutter-apk\app-debug.apk` (unos 246 MB), sin matrícula.
- Capturas del emulador (no versionadas): `build\evidencias\com-002\`, rehechas el 7 de diciembre sobre el código final.

### Pruebas por tipo (COM-002)

| Tipo | Dónde | API | Resultado |
|---|---|---|---|
| Unitarias y de widget (`flutter test`) | PC | Simulada | 244 aprobadas (206 previas + 38 de COM-002), 4 omitidas (pruebas reales) |
| Lectura real (`videos_live_test`) | PC | **Real** | Aprobada: 200, 8 videos de YouTube con el formato del contrato |
| `android_video_test` con `.env` | Emulador `Pixel_7_Pro`, Android 17 | **Real** (catálogo) + YouTube | 2 de 2 aprobadas: catálogo real, miniaturas, reproducción, pausa, segundo plano, liberación y error real. Repetida el 7 de diciembre sobre el código final: 2 de 2 |
| `integration_test` completa sin matrícula | Emulador | Simulada + YouTube | 8 aprobadas (incluye las 7 de sesión), 1 omitida |
| Físicas (DEV-003) | Teléfono | Real | **PENDIENTES**: no hay dispositivo |

Validaciones de código: `dart format` sin cambios, `flutter analyze` sin observaciones y `git diff --check` limpio.

### Criterios de aceptación de COM-002 (Trello)

| Criterio | Estado |
|---|---|
| Miniaturas visibles | ✅ Cumplido (emulador, catálogo real) |
| Reproducción funcional en Android | ✅ Cumplido en el emulador; falta el teléfono físico (DEV-003) |
| Errores manejados | ✅ Cumplido (catálogo y reproductor; error real de YouTube en el emulador) |
| Bitácora | ⏳ Cinco `GET /videos` reales con 200 (6 y 7 de diciembre); falta confirmarlas en «Llamadas al API» del portal |
| Evidencia | ✅ Pruebas y capturas; falta el PR |
| Revisión cruzada | ⏳ PENDIENTE (Charleny) |

### AUTH-003

Integrada en `develop` con el **PR #8** (`071f44e`). La revisión cruzada de Charleny sigue **pendiente**: no hay evidencia todavía. El detalle de sus pruebas está en `docs/PASSWORD_MANAGEMENT.md`.

## Estado del tablero (consulta del 6 de diciembre de 2026)

| Lista | Tarjetas |
|---|---|
| Completado | REQ-001, DEV-001, DEV-002, GIT-001, ADM-001, ARC-001, API-001, AUTH-001, AUTH-002, UI-001 |
| En progreso (Charleny) | CLI-001, PRO-001, HIS-001, HIS-002, HIS-003, PER-001, ADJ-001, COM-001, COM-003 |
| Por hacer | DEV-003 (Ambos), AUTH-003, COM-002, FAC-001, FAC-002, FAC-003, DASH-001 (Esteban), UI-002 (Ambos) |
| Backlog | QA-001, ENT-001, ENT-003, EXT-001 (Ambos), REL-001 (Esteban), ENT-002 (Charleny) |

Las tarjetas no se han movido: lo decide Esteban.

## Siguientes actividades (en orden)

1. **Llevar COM-002 a `develop`** (Esteban): PR de `feature/com-002-videos` hacia **`develop`** (corrige el #9, que fue a `main`) y revisión de Charleny. Comprobar en el portal («Llamadas al API») los `GET /videos` del 6 y 7 de diciembre.
2. **Revisión cruzada de AUTH-003** (Charleny) sobre el PR #8.
3. **Confirmar la prueba real de AUTH-002** (Esteban): la bitácora muestra un ciclo completo el 6 de diciembre a las 14:39.
4. **Retirar el archivo basura `t --reporter expanded`** de la raíz del repositorio (Esteban, `git rm`). Entró por error en el commit `c3321fd` de UI-001.
5. **Acordar el menú de contenido** (noticias, videos, foro) con Charleny (COM-001 y COM-003) y DASH-001. Hoy los videos se abren desde el marcador de Dashboard.
6. **Pruebas físicas de DEV-003** (Esteban y Charleny), cuando haya un teléfono: `docs/ANDROID_SETUP.md` §6 y `flutter test integration_test -d <id>`.
7. FAC-001, DASH-001…: según prioridades y dependencias.

## Dependencias y bloqueos

- Cerrar DEV-003 depende de tener un dispositivo físico. No bloquea el desarrollo, porque se valida en el emulador.
- FAC-001 depende de CLI-001 y PRO-001 (Charleny).
- La pestaña Perfil es provisional (cuenta activa, cambio de contraseña y logout) hasta PER-001 (Charleny).

## Limitaciones conocidas

- `youtube_player_iframe` está marcado como «no longer maintained»; su sucesor exige Flutter ≥3.50. Ver `docs/VIDEO_MODULE.md` §10.
- La reproducción depende de YouTube: si un video no se puede insertar, queda la opción «Abrir en YouTube».

- No se ha probado ninguna operación real contra la API desde la APK.
- Tras el cambio de contraseña, el token anterior sigue siendo válido en la API real. Otras sesiones abiertas probablemente tampoco se cierran; no se ha comprobado.
- La clave temporal se ve en pantalla sin `FLAG_SECURE`: puede quedar en capturas o en la vista de aplicaciones recientes.
- El 404 de `/auth/reset` revela si un correo está registrado (comportamiento de la API).
- Persistencia en el Android Keystore verificada solo en el emulador; falta el teléfono físico.
- La APK de depuración pesa unos 245 MB; con `--target-platform android-arm64` se reduce.
- El arranque en frío muestra la pantalla de inicio nativa de Android (blanca, con el icono de Flutter) antes de la pantalla de carga azul. El icono del lanzador sigue siendo el de Flutter.
- Varios archivos de trabajo usan LF y el equipo tiene `core.autocrlf=true`: Git muestra avisos de conversión a CRLF, pero el índice guarda LF y el contenido versionado no cambia.
