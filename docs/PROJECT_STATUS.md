# Estado del proyecto — FACTURACION-ITLA

Última actualización: 7 de diciembre de 2026 (FAC-001, parte 1).

## Tarea actual

**FAC-001 (parte 1) — Formulario y cálculo de factura 31/32** (Esteban). Implementado y probado; pendiente de commit y PR hacia `develop`.

- Rama: `feature/fac-001-invoice-form` (base `develop`, `470f276`). Esteban la crea con `git checkout -b` antes del commit.
- Detalle técnico: `docs/INVOICE_FORM.md`.
- **Por qué en dos partes:** Trello pone FAC-001 detrás de CLI-001 y PRO-001 (Charleny), que no están en `develop`. El contrato permite facturar con el cliente (`rnc_receptor`, `razon_social_receptor`) y los productos (`descripcion` + `precio_unitario`) escritos a mano. La parte 2 añade la selección desde los catálogos. No se tocan `clients` ni `products`.
- Hecho:
  - Pestaña Facturas → «Nueva factura» (`/facturas/nueva`). Reemplaza al botón provisional «Comprobar ubicación (GPS)» de FAC-002, cuya pantalla se eliminó: la tarjeta de ubicación está ahora en el formulario.
  - Tipo 31 o 32 con los nombres de `GET /catalogos`; cliente con reglas por tipo (31: RNC y razón social; 32: RNC desde RD$250,000).
  - Productos y servicios con editor, vista previa, edición y eliminación. Se validan la cantidad (> 0, 2 decimales), el precio y el descuento (≤ monto de la línea).
  - Totales exactos en centavos en el teléfono, comprobados con `POST /facturas/calcular` 800 ms después de cada cambio. Las diferencias se muestran; al emitir mandan los montos de la API.
  - Tipo y forma de pago del catálogo, notas y «Antes de emitir» con lo que falta.
  - `InvoiceRequest.issue(draft)` deja listos los campos de `FacturaNueva` para FAC-003.
- Reglas de cálculo comprobadas con 9 llamadas a la API (sin emitir): el descuento es un monto, el subtotal de la línea se redondea al centavo y el ITBIS sale del subtotal redondeado.
- Capturas del emulador (no versionadas): `build\evidencias\fac-001\`.

### Pruebas por tipo (FAC-001)

| Tipo | Dónde | API / GPS | Resultado |
|---|---|---|---|
| Unitarias, de controlador y de widget (`flutter test`) | PC | Simulados | 334 aprobadas (276 previas + 58 de FAC-001), 5 omitidas (pruebas reales) |
| `invoice_live_test` | PC | **API real** (matrícula) | Aprobada: 2 solicitudes (`GET /catalogos` y `POST /facturas/calcular`); total 180.28 igual al del teléfono |
| `android_invoice_form_test` | Emulador `Pixel_7_Pro` | API simulada, GPS **real** | Aprobada: total 412.10 sin diferencias, ubicación real y pendientes de la 31. Antes falló 1 vez por la espera del editor (corregida en la prueba) y 1 ejecución tuvo un ANR por la sobrecarga del emulador |
| `android_location_test` (concedido y desactivado), ahora dentro del formulario | Emulador | GPS real / apagado | Aprobadas. Con la ubicación apagada, 2 de 4 ejecuciones agotaron el tiempo con el emulador saturado; con él estable, 2 aprobadas seguidas |
| Físicas | Teléfono | Real | **PENDIENTES** (también las de FAC-002) |

La PC estaba casi sin memoria (33 de 34.7 GB comprometidos): una compilación tardó 77 min y el emulador se cayó. Se reinició con 2 GB. Detalle en `docs/INVOICE_FORM.md` §9.

Validaciones de código: `dart format` sin cambios, `flutter analyze` sin observaciones y `git diff --check` limpio.

### Criterios de aceptación de FAC-001 (Trello)

| Criterio | Estado |
|---|---|
| Ambos tipos disponibles | ✅ Cumplido |
| Reglas por tipo verificadas | ✅ Cumplido (comprobadas con la API) |
| Subtotales, ITBIS y total correctos antes de emitir | ✅ Cumplido (teléfono + `calcular`) |
| Validación de cantidades | ✅ Cumplido |
| Elegir cliente y productos de los catálogos | ⏳ Parte 2 (CLI-001 y PRO-001) |
| Evidencia | ✅ Pruebas, prueba real y capturas; falta el PR |
| Revisión cruzada | ⏳ PENDIENTE (Charleny) |

### FAC-002 y anteriores

- **FAC-002** está en `develop` con el **PR #12** (`470f276`); el **PR #11** se fusionó antes por error en `main`. Faltan la prueba en teléfono y la revisión cruzada. Detalle en `docs/LOCATION_MODULE.md`.
- **COM-002** está en `develop` con el **PR #10**; faltan confirmar los `GET /videos` en el portal y la revisión cruzada.
- **AUTH-003** está en `develop` con el **PR #8**; falta la revisión cruzada.

## Estado del tablero (consulta del 7 de diciembre de 2026)

| Lista | Tarjetas |
|---|---|
| Completado (13) | REQ-001, DEV-001, DEV-002, GIT-001, ADM-001, ARC-001, API-001, AUTH-001, AUTH-002, AUTH-003, UI-001, DEV-003, COM-002 |
| En pruebas | FAC-002 |
| En progreso (Charleny) | CLI-001, PRO-001, HIS-001, HIS-002, HIS-003, PER-001, ADJ-001, COM-001, COM-003 |
| Por hacer | FAC-001, FAC-003, DASH-001 (Esteban), UI-002 (Ambos) |
| Backlog | QA-001, ENT-001, ENT-003, EXT-001 (Ambos), REL-001 (Esteban), ENT-002 (Charleny) |

Dependencias de la cola de Esteban: FAC-001 parte 2 ← CLI-001 y PRO-001 (Charleny); FAC-003 ← FAC-001 y FAC-002; DASH-001 ← API-001 y FAC-003. Las tarjetas no se han movido: lo decide Esteban.

## Siguientes actividades (en orden)

1. **Publicar FAC-001 parte 1** (Esteban): commit, push y PR hacia **`develop`** con `gh pr create --base develop`. Avisar a Charleny de la división de FAC-001 y pedirle la revisión cruzada.
2. **FAC-003 — Emisión y estado DGII**: ya no depende de CLI/PRO. Emitir con `InvoiceRequest.issue(draft)` + la ubicación, `uid` para la idempotencia, sin reintentos automáticos, y consulta del estado cada 3 s.
3. **FAC-001 parte 2** cuando CLI-001 y PRO-001 estén en `develop`: selectores de cliente (`cliente_id`) y productos (`producto_id`).
4. **Pruebas en teléfono físico** de FAC-002 y FAC-001 (permiso, rechazo, lectura real y teclado numérico).
5. **Revisiones cruzadas** de Charleny: AUTH-003 (PR #8), COM-002 (PR #10), FAC-002 (PR #12) y FAC-001.
6. **Retirar el archivo basura `t --reporter expanded`** de la raíz (Esteban, `git rm`). Entró por error en el commit `c3321fd` de UI-001.
7. **Cambiar la rama por defecto del repositorio a `develop`** en GitHub, para que los PR no vuelvan a apuntar a `main`.
8. Acordar con Charleny el menú de contenido (COM-001 y COM-003) y DASH-001.

## Dependencias y bloqueos

- La pestaña Facturas muestra «Mis facturas — próximamente» y el botón «Nueva factura» hasta que HIS-001 (Charleny) ponga la lista.
- FAC-001 parte 2 depende de CLI-001 y PRO-001 (Charleny).
- DEV-003 figura como completada en Trello, pero ningún módulo tiene prueba en un teléfono físico. No bloquea el desarrollo.
- La pestaña Perfil es provisional hasta PER-001 (Charleny).

## Limitaciones conocidas

- FAC-001: cliente y productos escritos a mano; el RNC solo se valida por formato (la consulta `GET /rnc/{rnc}` es de CLI-001). Todavía no se emite (FAC-003).
- FAC-002: la ubicación todavía no se envía (falta FAC-003); sin prueba en teléfono físico. `isMocked` no detecta un dispositivo modificado.
- `youtube_player_iframe` está marcado como «no longer maintained»; su sucesor exige Flutter ≥3.50. Ver `docs/VIDEO_MODULE.md` §10.
- La reproducción depende de YouTube: si un video no se puede insertar, queda la opción «Abrir en YouTube».
- Las únicas operaciones reales contra la API se han hecho desde el PC (pruebas reales); ninguna desde la APK.
- Tras el cambio de contraseña, el token anterior sigue siendo válido en la API real. Otras sesiones abiertas probablemente tampoco se cierran; no se ha comprobado.
- La clave temporal se ve en pantalla sin `FLAG_SECURE`: puede quedar en capturas o en la vista de aplicaciones recientes.
- El 404 de `/auth/reset` revela si un correo está registrado (comportamiento de la API).
- Persistencia en el Android Keystore verificada solo en el emulador; falta el teléfono físico.
- La APK de depuración pesa unos 245 MB; con `--target-platform android-arm64` se reduce.
- El arranque en frío muestra la pantalla de inicio nativa de Android (blanca, con el icono de Flutter) antes de la pantalla de carga azul. El icono del lanzador sigue siendo el de Flutter.
- Varios archivos de trabajo usan LF y el equipo tiene `core.autocrlf=true`: Git muestra avisos de conversión a CRLF, pero el índice guarda LF y el contenido versionado no cambia.
