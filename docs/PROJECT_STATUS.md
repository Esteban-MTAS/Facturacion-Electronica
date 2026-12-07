# Estado del proyecto — FACTURACION-ITLA

Última actualización: 7 de diciembre de 2026 (FAC-002).

## Tarea actual

**FAC-002 — Ubicación GPS real del dispositivo** (Esteban). Módulo implementado y probado: en el PC con GPS simulado y en el emulador Android con el GPS real. Publicado con el **PR #11**, que se fusionó por error en `main` el 7 de diciembre; falta llevarlo a `develop`.

- Rama: `feature/fac-002-gps` (base `develop`, `c5da124`). Commit `5f9a814`, subido a `origin`.
- `main` contiene FAC-002 y `develop` no. Se corrige con un PR de `feature/fac-002-gps` hacia `develop`, sin revertir nada en `main`.
- Detalle técnico: `docs/LOCATION_MODULE.md`.
- Hecho:
  - Permiso de ubicación, comprobación del GPS y lectura nueva con límite de 30 s (`geolocator` 14.2.0).
  - Errores con mensaje y acción: GPS apagado («Activar ubicación»), permiso rechazado, permiso bloqueado («Abrir ajustes»), tiempo agotado, ubicación simulada y coordenadas no válidas. Al volver de los ajustes se repite la lectura.
  - `LocationController.obtain()` para FAC-003: lectura de menos de 2 minutos o una nueva; `null` si no hay ubicación, y entonces no se emite.
  - Acceso provisional: botón «Comprobar ubicación (GPS)» en la pestaña Facturas, hasta FAC-001.
- Permisos Android nuevos: `ACCESS_FINE_LOCATION` y `ACCESS_COARSE_LOCATION` (sin segundo plano).
- Capturas del emulador (no versionadas): `build\evidencias\fac-002\`.

### Pruebas por tipo (FAC-002)

| Tipo | Dónde | GPS | Resultado |
|---|---|---|---|
| Unitarias, de controlador y de widget (`flutter test`) | PC | Simulado | 276 aprobadas (244 previas + 32 de FAC-002), 4 omitidas (pruebas reales) |
| `android_location_test`, permiso concedido | Emulador `Pixel_7_Pro`, Android 17 | **Real** (posición fijada con `geo fix`) | Aprobada: coordenadas iguales a las fijadas, 5 m, no simulada |
| `android_location_test`, ubicación desactivada | Emulador | Apagado | Aprobada: mensaje y «Activar ubicación» |
| Físicas | Teléfono | Real | **PENDIENTES**: diálogo de permiso, rechazo, aproximada y lectura a la intemperie |

Validaciones de código: `dart format` sin cambios, `flutter analyze` sin observaciones y `git diff --check` limpio. Ninguna llamada a la API.

### Criterios de aceptación de FAC-002 (Trello)

| Criterio | Estado |
|---|---|
| Ubicación real enviada | ⏳ Lectura real lista (emulador); el envío llega con FAC-003 |
| No se inventan coordenadas | ✅ Cumplido |
| Errores claros | ✅ Cumplido |
| Emisión bloqueada si falta la ubicación | ⏳ Preparado (`obtain()` devuelve `null`); se aplica en FAC-003 |
| Evidencia | ✅ Pruebas y capturas. PR #11 (a `main` por error); falta el PR de corrección hacia `develop` |
| Revisión cruzada | ⏳ PENDIENTE (Charleny) |

### COM-002 y AUTH-003

- **COM-002** está en `develop` con el **PR #10** (`c5da124`); el **PR #9** se fusionó antes por error en `main`. Faltan confirmar los `GET /videos` en «Llamadas al API» del portal y la revisión cruzada. Detalle en `docs/VIDEO_MODULE.md`.
- **AUTH-003** está en `develop` con el **PR #8**. La revisión cruzada de Charleny sigue sin evidencia.
- En Trello, COM-002, AUTH-003 y DEV-003 ya están en «Completado» (decisión de Esteban). La documentación no tiene evidencia de una prueba en teléfono físico para DEV-003.

## Estado del tablero (consulta del 7 de diciembre de 2026)

| Lista | Tarjetas |
|---|---|
| Completado (13) | REQ-001, DEV-001, DEV-002, GIT-001, ADM-001, ARC-001, API-001, AUTH-001, AUTH-002, AUTH-003, UI-001, DEV-003, COM-002 |
| En progreso (Charleny) | CLI-001, PRO-001, HIS-001, HIS-002, HIS-003, PER-001, ADJ-001, COM-001, COM-003 |
| Por hacer | FAC-001, FAC-002, FAC-003, DASH-001 (Esteban), UI-002 (Ambos) |
| Backlog | QA-001, ENT-001, ENT-003, EXT-001 (Ambos), REL-001 (Esteban), ENT-002 (Charleny) |

Dependencias de la cola de Esteban: FAC-001 ← CLI-001 y PRO-001 (Charleny); FAC-002 ← DEV-003 y FAC-001; FAC-003 ← FAC-001 y FAC-002; DASH-001 ← API-001 y FAC-003. Las tarjetas no se han movido: lo decide Esteban.

## Siguientes actividades (en orden)

1. **Llevar FAC-002 a `develop`** (Esteban): PR de `feature/fac-002-gps` hacia **`develop`** con `gh pr create --base develop` (corrige el #11, que fue a `main`) y revisión de Charleny. Conviene cambiar la rama por defecto del repositorio a `develop`.
2. **Probar FAC-002 en un teléfono**: diálogo de permiso, rechazo, bloqueo, ubicación aproximada y lectura real (`docs/LOCATION_MODULE.md` §7).
3. **COM-002:** confirmar en el portal los `GET /videos` del 6 y 7 de diciembre; revisión cruzada de Charleny.
4. **Revisión cruzada de AUTH-003** (Charleny) sobre el PR #8.
5. **Retirar el archivo basura `t --reporter expanded`** de la raíz del repositorio (Esteban, `git rm`). Entró por error en el commit `c3321fd` de UI-001.
6. **Acordar el menú de contenido** (noticias, videos, foro) con Charleny (COM-001 y COM-003) y DASH-001.
7. **FAC-001** cuando estén CLI-001 y PRO-001 (Charleny); integrar ahí la tarjeta de ubicación. Después FAC-003 y DASH-001.

## Dependencias y bloqueos

- DEV-003 figura como completada en Trello, pero COM-002 y FAC-002 no tienen prueba en un teléfono físico. No bloquea el desarrollo, porque se valida en el emulador.
- FAC-002 queda como módulo independiente hasta FAC-001; FAC-003 depende de ambas.
- FAC-001 depende de CLI-001 y PRO-001 (Charleny).
- La pestaña Perfil es provisional (cuenta activa, cambio de contraseña y logout) hasta PER-001 (Charleny).

## Limitaciones conocidas

- `youtube_player_iframe` está marcado como «no longer maintained»; su sucesor exige Flutter ≥3.50. Ver `docs/VIDEO_MODULE.md` §10.
- La reproducción depende de YouTube: si un video no se puede insertar, queda la opción «Abrir en YouTube».
- FAC-002: la ubicación todavía no se envía (falta FAC-003); sin prueba en teléfono físico. `isMocked` no detecta un dispositivo modificado.

- No se ha probado ninguna operación real contra la API desde la APK.
- Tras el cambio de contraseña, el token anterior sigue siendo válido en la API real. Otras sesiones abiertas probablemente tampoco se cierran; no se ha comprobado.
- La clave temporal se ve en pantalla sin `FLAG_SECURE`: puede quedar en capturas o en la vista de aplicaciones recientes.
- El 404 de `/auth/reset` revela si un correo está registrado (comportamiento de la API).
- Persistencia en el Android Keystore verificada solo en el emulador; falta el teléfono físico.
- La APK de depuración pesa unos 245 MB; con `--target-platform android-arm64` se reduce.
- El arranque en frío muestra la pantalla de inicio nativa de Android (blanca, con el icono de Flutter) antes de la pantalla de carga azul. El icono del lanzador sigue siendo el de Flutter.
- Varios archivos de trabajo usan LF y el equipo tiene `core.autocrlf=true`: Git muestra avisos de conversión a CRLF, pero el índice guarda LF y el contenido versionado no cambia.
