# Estado del proyecto — FACTURACION-ITLA

Última actualización: 8 de diciembre de 2026 (EXT-001: Mi empresa y tasas de cambio; QA-001 y guías de defensa en el PR #20).

## Tarea actual

**QA-001, EXT-001 y preparación de la defensa** (encargo de Esteban del 8 de diciembre). Rama `feature/qa-001-revision`, **PR #20** (abierto): commit `89b5109` (QA, extras evaluados y guías) y, pendiente de commit, Mi empresa y tasas.

- **QA-001** (`docs/QA_REPORT.md`): `dart format`, `flutter analyze` y `flutter test` limpios (469 aprobadas, 5 omitidas, con Mi empresa y tasas); matriz de los 8 módulos con evidencias; revisión de seguridad.
  - Corregido QA-S1: la app solo abre enlaces `https`, `mailto` y `whatsapp` (`isAllowedExternalUrl` en `lib/shared/media/device_services.dart`, con prueba).
  - Se elimina el archivo suelto `t --reporter expanded` (QA-R3).
  - **Para Esteban antes de la entrega:** el repositorio es privado (QA-R1) y la rama por defecto `main` está muy atrasada respecto a `develop` (QA-R2).
  - Falta el recorrido de evidencia en el teléfono físico (§5 del informe), que deja en la bitácora las llamadas que escriben datos, y revisar la bitácora.
  - Corregido QA-S7: sin reintentos automáticos de Riverpod (`noAutomaticRetry` en `ProviderScope`).
- **EXT-001** (`docs/EXTRAS.md`): ya estaban modo oscuro, visor de PDF y productos vs. servicios. Esteban eligió añadir **Mi empresa** (`/empresa`: datos y logo de los PDF, arregla QA-R4) y **Tasas de cambio** (`/tasas` con conversor), en Perfil → Herramientas. Detalle en `docs/APP_MODULES.md` §8 bis. Sin escrituras reales todavía: se harán desde la APK en el recorrido de evidencia.
- **Defensa (ENT-001/ENT-003):** guías en PDF para cada integrante en `docs/defensa/` (reparto del video, guion, cómo funciona la app, dónde está el código, problemas y preguntas probables). Se generan con `docs/defensa/build_guias.py` (HTML) e impresión a PDF con Chrome sin cabeceras; no contienen secretos.

**REL-001 — APK final y descarga** (fusionado con el PR #19) (detalle en `docs/RELEASE.md`):

- `android/app/build.gradle.kts` firma la release con la clave propia si existe `android/key.properties` (no se versiona); si no existe, usa la de depuración.
- APK universal `Facturacion-ITLA-1.0.0.apk`, compilada el 8 de diciembre a las 13:36 con `--dart-define-from-file=.env`: versión 1.0.0 (1), 60 408 358 bytes, SHA-1 `8d2a7c4fe6915b409e6a2303d8a9f6a07101fc5a`.
- Comprobado: firma v2 con el certificado propio (no `CN=Android Debug`), matrícula presente en las tres ABI, sin JWT, `Bearer` ni valores ficticios de las pruebas.
- Enlace público (Google Drive, «Cualquier persona con el enlace»): https://drive.google.com/file/d/1d-ijrwYoJFeNC6PCX9mch1nB-yr0LRv5/view?usp=sharing
  - Probado sin sesión: la página abre y la descarga sirve el mismo archivo (mismo tamaño). Drive avisa de que no puede analizarlo en busca de virus; «Descargar de todos modos» lo baja.
- Falta para completar la tarjeta: instalarla en un teléfono **distinto** al de desarrollo y probarla (desinstalar antes cualquier versión anterior, porque cambió la firma). Esteban pasó la tarjeta a «En pruebas».

**Anterior — terminar la aplicación** (encargo de Esteban del 8 de diciembre, que incluye las tarjetas de Charleny). Implementado en el commit `61755c0` y fusionado en `develop` con el **PR #16**. El PR se fusionó solo con ese commit. Los tres commits siguientes de la misma rama entraron con el **PR #17**, ya fusionado: `463c871` (ajustes del recorrido), `cd49607` (icono y rediseño) y `9cc57d5` (tablero).

- Rama: `feature/fac-003-emission` (base `develop`, `29a7a9a`).
- **FAC-003**: emisión con ubicación y `uid`, resultado y estado DGII. Detalle en `docs/INVOICE_ISSUE.md`. Prueba real autorizada: 32 `E320000002032` y 31 `E310000002013`, ambas aceptadas.
- **Módulos nuevos** (`docs/APP_MODULES.md`):
  - PRO-001 productos.
  - FAC-001 parte 2: clientes y productos del catálogo en la factura.
  - HIS-001/002/003: lista, detalle, PDF, compartir, mapa y verificación.
  - ADJ-001 adjuntos con cámara.
  - DASH-001 dashboard con gráfico.
  - COM-001 noticias, COM-003 foro y PER-001 perfil con foto.
- Navegación de cinco pestañas: Dashboard, Facturas, Clientes, Productos y Perfil.
- Pruebas nuevas: dobles de todos los módulos en el arnés, más datos, controladores y app completa (`docs/APP_MODULES.md` §10).
- Verificación del 8 de diciembre:
  - `dart format`, `flutter analyze` (sin issues), `flutter test` (449 pasan tras las correcciones del recorrido, 5 omitidas por ser pruebas reales) y `git diff --check`, todo limpio.
  - La APK release arm64 se recompiló el 8 de diciembre a las 10:37 con `--dart-define-from-file=.env` (21 MB, SHA-1 `e90b6a5f…`); se comprobó que lleva la matrícula. Una APK anterior a esa hora no la lleva y falla con `API_NOT_CONFIGURED`. Va firmada con la clave de depuración.
- Recorrido en el emulador (Pixel 7 Pro, APK de depuración con `.env`), API real y **solo lectura**:
  - Funcionan: dashboard, lista y detalle de facturas, visor del PDF con QR, mapa (2 marcadores), verificación de `E310000002013`, productos, perfil, noticias con detalle y foro con detalle.
  - No se probó lo que escribe en la API: crear productos, compartir, adjuntar, subir foto, preguntar y responder.
  - Corregido tras el recorrido:
    - Campos invisibles sobre el fondo (formulario de producto, verificar y preguntar en el foro): `shared/widgets/fields_on_background.dart`.
    - La atribución de OpenStreetMap quedaba bajo la barra de gestos.
    - El detalle repetía «Aceptado» debajo de «Aceptada por la DGII»; el motivo de un rechazo sí se muestra. Prueba nueva en `test/app/modules_app_test.dart`.
  - El PDF muestra un logo de relleno porque la empresa no tiene logo configurado en `/empresa`.

### Icono y rediseño visual (tercer commit de la rama)

- **Icono** con las caras de Esteban y Charleny, variante «Claro» elegida por Esteban. Es un icono adaptable de Android; la imagen maestra está en `docs/branding/`.
- **Rediseño** con el estilo minimalista de la plantilla de Figma que pasó Esteban (solo el estilo): tarjetas y botones en relieve, degradado cian-índigo en la acción principal, iconos de color por sección y barra inferior propia.
- **Modo claro y oscuro** según el teléfono (`ThemeMode.system`).
- Detalle en `docs/VISUAL_STYLE.md`.
- Se eliminó `FieldsOnBackground`: el tema nuevo resuelve los campos sobre el fondo.
- El detalle de factura pasó a `SingleChildScrollView`, porque con las tarjetas nuevas sus botones quedaban fuera de la ventana de prueba.

### Integrado hoy en `develop`

| PR | Contenido | Commit |
|---|---|---|
| #14 | CLI-001 parcial de Charleny (rama general `feature/charleny-integracion`) | `a1674ba` |
| #15 | Corrección de CLI-001: contrato `rnc`, rutas, búsqueda, consulta de RNC y pruebas | `e325585` |
| #13 | FAC-001 parte 1 (con `develop` fusionado y conflictos resueltos) | `29a7a9a` |

### FAC-002 y anteriores

- **FAC-002** está en `develop` con el **PR #12** (`470f276`); el **PR #11** se fusionó antes por error en `main`. Faltan la prueba en teléfono y la revisión cruzada. Detalle en `docs/LOCATION_MODULE.md`.
- **COM-002** está en `develop` con el **PR #10**; faltan confirmar los `GET /videos` en el portal y la revisión cruzada.
- **AUTH-003** está en `develop` con el **PR #8**; falta la revisión cruzada.

## Estado del tablero (8 de diciembre de 2026, tras fusionar el PR #17)

| Lista | Tarjetas |
|---|---|
| Completado (27) | REQ-001, DEV-001, DEV-002, DEV-003, GIT-001, ADM-001, ARC-001, API-001, AUTH-001, AUTH-002, AUTH-003, UI-001, UI-002, COM-001, COM-002, COM-003, FAC-001, FAC-002, FAC-003, CLI-001, PRO-001, HIS-001, HIS-002, HIS-003, PER-001, ADJ-001, DASH-001 |
| En pruebas | REL-001 (Esteban) |
| Por hacer | QA-001, ENT-001, ENT-003, EXT-001 (Ambos), ENT-002 (Charleny) |

- Por encargo de Esteban, Claude pasó FAC-003, DASH-001 y UI-002 a Completado después de los PR #16 y #17.
- Como Charleny no estaba disponible, la revisión de código del PR #17 la hizo Claude. No hay revisión cruzada de Charleny.
- Falta revisar en un teléfono físico el login y el formulario de factura con el diseño nuevo. El emulador se quedó sin memoria.

Dependencias de la cola de Esteban: FAC-001 parte 2 ← CLI-001 y PRO-001 (Charleny); FAC-003 ← FAC-001 y FAC-002; DASH-001 ← API-001 y FAC-003. Las tarjetas no se han movido: lo decide Esteban.

## Siguientes actividades (en orden)

1. **Subir la APK 1.0.1 a Drive** reemplazando la 1.0.0 con «Administrar versiones» (mismo enlace). PR #20 fusionado (`958f03d`); APK compilada el 8 de diciembre a las 14:20: 60 605 462 bytes, SHA-1 `385eacbba0f054a8a8c1e8a842ecf8dcc1190097`, firma propia v2, matrícula presente, sin JWT, `Bearer` ni valores de prueba. Después, comprobar el enlace sin sesión.
2. **Recorrido de evidencia en un teléfono distinto** con la APK de Drive (`docs/QA_REPORT.md` §5): cierra REL-001 y deja todas las llamadas en la bitácora. Escribe datos y emite una factura: lo autoriza Esteban.
3. **Revisar la bitácora** en «Llamadas al API» del portal.
4. **Repositorio para la entrega:** hacerlo accesible al profesor y fusionar `develop` en `main` (QA-R1 y QA-R2).
5. **Ensayar con las guías** de `docs/defensa/` y **grabar el video** (ENT-001).
6. **PDF de entrega con los tres QR** (ENT-002, Charleny; Esteban se encarga de la entrega final) y **defensa** (ENT-003).
7. **Revisión cruzada** de Charleny: `docs/QA_REPORT.md` y su guía de defensa.

## Dependencias y bloqueos

- Si Charleny tiene trabajo local de PRO-001, HIS-*, PER-001, ADJ-001 o COM-001/003, puede chocar con esta entrega. Hay que coordinarlo antes de fusionar.
- `lib/features/clientes` (en español) convive con `lib/features/clients` vacía: decidir el renombre.
- Ningún módulo tiene prueba en un teléfono físico. No bloquea el desarrollo.

## Limitaciones conocidas

- FAC-003: probada en emulador, no en teléfono físico. Al cerrar un diálogo, el foco vuelve al último campo de texto.
- Módulos nuevos: ver `docs/APP_MODULES.md` §11. El mapa necesita internet para las teselas de OpenStreetMap.
- FAC-002: sin prueba en teléfono físico. `isMocked` no detecta un dispositivo modificado.
- `youtube_player_iframe` está marcado como «no longer maintained»; su sucesor exige Flutter ≥3.50. Ver `docs/VIDEO_MODULE.md` §10.
- La reproducción depende de YouTube: si un video no se puede insertar, queda la opción «Abrir en YouTube».
- Las operaciones reales que escriben en la API se han hecho desde el PC o con la emisión autorizada de FAC-003; desde la APK solo se han hecho consultas.
- Tras el cambio de contraseña, el token anterior sigue siendo válido en la API real. Otras sesiones abiertas probablemente tampoco se cierran; no se ha comprobado.
- La clave temporal se ve en pantalla sin `FLAG_SECURE`: puede quedar en capturas o en la vista de aplicaciones recientes.
- El 404 de `/auth/reset` revela si un correo está registrado (comportamiento de la API).
- Persistencia en el Android Keystore verificada solo en el emulador; falta el teléfono físico.
- La APK de depuración pesa unos 245 MB; la release universal, unos 58 MB. Desde REL-001 la release se firma con la clave propia de Esteban si existe `android/key.properties`; el keystore está fuera del repositorio y necesita copia de seguridad: sin él, una APK nueva no puede actualizar la instalada.
- El arranque en frío muestra la pantalla de inicio nativa de Android (blanca, con el icono de Flutter) antes de la pantalla de carga azul. El icono del lanzador sigue siendo el de Flutter.
- Varios archivos de trabajo usan LF y el equipo tiene `core.autocrlf=true`: Git muestra avisos de conversión a CRLF, pero el índice guarda LF y el contenido versionado no cambia.
