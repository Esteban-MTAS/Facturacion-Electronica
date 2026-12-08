# Funcionalidades opcionales — EXT-001

Tarjeta: «Evaluar funcionalidades opcionales» (Ambos).

Criterios de aceptación:

- Decisión documentada.
- Los extras no comprometen la entrega ni exceden los límites de la API.

Evaluación del 8 de diciembre de 2026, con los ocho módulos obligatorios terminados.

## 1. Qué dice el mandato

Los puntos extra son «a criterio del profesor, sin pasar de 20». No suben la nota por encima de 20: **compensan** puntos perdidos en un módulo. Por eso conviene elegir extras baratos que se vean en la defensa y que no arriesguen lo que ya funciona.

## 2. Estado de cada extra

| Extra del mandato | Estado | Endpoint | Esfuerzo | Riesgo |
|---|---|---|---|---|
| Modo oscuro | **Hecho** (`ThemeMode.system`, `AppPalette`) | — | — | — |
| Visor de PDF dentro de la app | **Hecho** (`pdfx`) | `GET /facturas/{id}/pdf` | — | — |
| Productos vs. servicios | **Hecho** (`bien_servicio` en productos y líneas) | `/productos` | — | — |
| Mi empresa (datos y logo en los PDF) | No | `GET/PUT /empresa`, `POST /empresa/logo` | Bajo: una pantalla de formulario y reutilizar `ImagePickerService` | Bajo. Escribe datos de la empresa (se pueden restablecer con `DELETE /empresa`) |
| Tasas de cambio con conversión | No | `GET /tasas?monto&de&a` (solo lectura) | Bajo: una pantalla con lista y conversor | Muy bajo: solo lectura |
| Borradores (guardar, retomar, proforma) | No | `/borradores`, `/borradores/{id}/pdf`, `/borradores/{id}/emitir` | Medio: reutiliza el formulario de FAC-001, pero hay que guardar y restaurar su estado | Medio: toca el formulario de emisión, ya probado |
| Notas de débito | No | `POST /facturas/{id}/nota-debito` | Medio | Medio: cada nota es un e-CF real en TesteCF |
| Tipos 44/45 | No | `POST /facturas` | Medio: reglas nuevas de cálculo y validación | Alto: emitir para probar consume NCF |
| Firma dibujada en pantalla | No | `POST /facturas/{id}/adjuntos` | Medio: lienzo propio y exportar a PNG | Bajo |
| Escaneo QR con la cámara | No (hoy se escribe el NCF o el enlace) | `GET /facturas/verificar` | Medio: dependencia nueva (`mobile_scanner`) y permiso `CAMERA` | Medio: permiso nuevo y dependencia sin revisar |
| Uso offline con caché | No | — | Alto: almacenamiento local e invalidación | Alto: afecta a todos los módulos |

## 3. Recomendación

Hacer **solo dos**, en este orden, antes de grabar el video:

1. **Mi empresa.** Además de ser un extra, arregla el defecto QA-R4: hoy el PDF de las facturas sale con un logo de relleno, y el profesor lo verá al abrir cualquier PDF. La pantalla iría en Perfil («Mi empresa»): razón social, nombre comercial, dirección, teléfono, correo, sitio web y logo con cámara o galería. El RNC impreso lo fija la API (`rnc_impreso`, el de la empresa de pruebas) y solo se muestra.
2. **Tasas de cambio.** Solo lectura, sin riesgo para la API y fácil de mostrar: lista de monedas contra el peso y un conversor. También iría en Perfil.

No hacer los demás: el esfuerzo o el riesgo no compensan a pocos días de la entrega. Notas de débito y tipos 44/45 obligarían a emitir documentos reales solo para probarlos.

## 4. Condiciones

- Una rama con PR hacia `develop`, como el resto. Al final se usó la de QA-001 (`feature/qa-001-revision`, PR #20).
- Pruebas con dobles, sin llamar a la API.
- Prueba real mínima con autorización de Esteban: un `PUT /empresa` y un `POST /empresa/logo` (con el logo del equipo), y un `GET /tasas`. Ninguna emisión.
- Si algo falla cerca de la entrega, se deja fuera sin afectar a los ocho módulos.

## 5. Decisión

Esteban eligió **Mi empresa y Tasas** el 8 de diciembre de 2026. Implementados en la rama `feature/qa-001-revision` (detalle en `docs/APP_MODULES.md` §8 bis):

- Pantallas `/empresa` y `/tasas`, con accesos en Perfil → Herramientas.
- Pruebas con dobles: contrato, controladores y flujo en la app.
- Lecturas reales: dos `GET /tasas` con la matrícula para confirmar el formato. **No** se hizo ningún `PUT /empresa` ni se subió el logo: se harán desde la APK en el recorrido de evidencia (`docs/QA_REPORT.md` §5), para que queden en la bitácora.
