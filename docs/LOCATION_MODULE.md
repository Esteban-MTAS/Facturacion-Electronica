# FAC-002 — Ubicación GPS real del dispositivo

Responsable: Esteban. Rama: `feature/fac-002-gps` (base `develop`, `c5da124`).

## 1. Criterios de aceptación (Trello)

| Criterio | Estado | Evidencia |
|---|---|---|
| Ubicación real enviada | ⏳ Parcial | La lectura real funciona (emulador, §8) y `toRequestFields()` da los campos de `POST /facturas`. El envío llega con FAC-003 |
| No se inventan coordenadas | ✅ | Solo lecturas nuevas del GPS; sin coordenadas fijas ni última posición conocida; se rechazan las simuladas y las imposibles |
| Errores claros | ✅ | GPS apagado, permiso rechazado o bloqueado, tiempo agotado, ubicación simulada, coordenadas no válidas y error de la plataforma, cada uno con su mensaje y su acción |
| Emisión bloqueada si falta la ubicación | ⏳ Preparado | `LocationController.obtain()` devuelve `null` sin ubicación; FAC-003 no debe enviar la factura en ese caso (§5) |
| Evidencia (PR, captura o prueba) | ✅ | Pruebas y capturas. PR #11 (fusionado por error en `main`) y PR #12 hacia `develop` (`470f276`) |
| Revisión cruzada | ⏳ | Pendiente (Charleny) |

Dependencias de la tarjeta: DEV-003 (completada) y FAC-001. El módulo se entregó independiente, con una pantalla de comprobación provisional; desde FAC-001 la tarjeta de ubicación está en el formulario de factura y esa pantalla se eliminó.

## 2. Requisitos

- **Mandato:** las facturas deben llevar la «ubicación real» del teléfono, pidiendo el permiso de ubicación. En la defensa se puede pedir emitir una factura en vivo con la ubicación real.
- **OpenAPI 1.5.0:**
  - `POST /facturas`: `latitud` y `longitud` (number) **obligatorias**.
  - Notas de crédito y débito (`NotaNueva`): `latitud` y `longitud` obligatorias.
  - `POST /borradores/{id}/emitir`: opcionales; si se envían, tienen prioridad sobre las del borrador.
  - `GET /facturas/cercanas`: `latitud` y `longitud` en la consulta (mapa, HIS-003).
  - El contrato no fija rango ni precisión.

## 3. Dependencia

| Paquete | Versión | Motivo |
|---|---|---|
| `geolocator` | 14.2.0 | Plugin de Baseflow, «Flutter Favorite». Pide el permiso, comprueba si el GPS está activo y lee la posición (FusedLocationProvider en Android). No hace falta `permission_handler` |

- Compatibilidad: exige Dart ≥3.12 y Flutter ≥3.44; el proyecto usa 3.13.7 y 3.47.9.
- Se eligió 14.2.0 (publicada el 7 de diciembre de 2026) frente a 14.1.2 porque su implementación Android (`geolocator_android` 5.3.0) corrige un cierre de la app al responder dos veces a una petición de permiso. El resto del cambio es solo la subida de versión mínima de Dart y Flutter.
- `pubspec.lock` solo ganó entradas (`geolocator_*`, y en Linux `dbus`, `geoclue`, `gsettings`…); ninguna versión existente cambió.

## 4. Permisos de Android

`android/app/src/main/AndroidManifest.xml`:

- `ACCESS_COARSE_LOCATION` y `ACCESS_FINE_LOCATION`: Android 12+ exige pedirlas juntas, y el usuario puede conceder solo la aproximada.
- **No** se pide la ubicación en segundo plano (`ACCESS_BACKGROUND_LOCATION`) ni servicio en primer plano: solo se lee con la app abierta, al emitir.

## 5. Arquitectura

```
lib/features/location/
├── domain/
│   ├── entities/geo_location.dart       latitud, longitud, precisión, hora, aproximada
│   ├── location_failure.dart            motivos, mensajes y ajustes que los resuelven
│   └── services/location_service.dart   interfaz
├── data/
│   ├── geolocator_location_service.dart implementación con geolocator
│   └── geo_location_request.dart        {latitud, longitud} para la API
├── application/
│   ├── location_providers.dart          locationServiceProvider, locationClockProvider
│   └── location_controller.dart         locationControllerProvider (autoDispose)
└── presentation/
    └── widgets/location_status_card.dart  usada en el formulario de factura (FAC-001)
```

**Flujo de `GeolocatorLocationService.currentLocation()`:**

1. Si la ubicación del sistema está apagada → `serviceDisabled` (no se pide permiso).
2. Si falta el permiso, se pide. Rechazado → `permissionDenied`; bloqueado → `permissionDeniedForever` (sin diálogo).
3. Lectura nueva con precisión alta y límite de **30 s** → `timeout` si no llega.
4. Se rechazan las lecturas simuladas (`isMocked`) y las coordenadas imposibles: fuera de rango, no finitas o (0, 0).
5. Si solo se concedió la ubicación aproximada, se marca `aproximada` y la pantalla avisa.

**`LocationController`:**

- `obtain()`: devuelve la lectura actual si tiene menos de **2 minutos**; si no, pide una nueva. Es lo que debe llamar FAC-003 justo antes de emitir:

  ```dart
  final location = await ref.read(locationControllerProvider.notifier).obtain();
  if (location == null) return; // La tarjeta ya muestra el motivo.
  body.addAll(location.toRequestFields());
  ```

- `refresh()`: lectura nueva. Las llamadas simultáneas comparten una sola (Android no admite dos peticiones de permiso a la vez).
- `openSettings()`: abre los ajustes de ubicación o de la app según el error. Al volver a la app (`AppLifecycleListener.onResume` en la tarjeta), se repite la lectura.
- Es `autoDispose`: la ubicación no queda en memoria cuando ninguna pantalla la usa.

**`LocationStatusCard`** muestra los estados (sin leer, obteniendo, obtenida, error) con sus acciones: «Obtener ubicación», «Actualizar», «Reintentar», «Activar ubicación» y «Abrir ajustes».

**Acceso:** pestaña Facturas → «Nueva factura» (FAC-001). El formulario pide la ubicación al abrirse. Hasta FAC-001 había un botón provisional «Comprobar ubicación (GPS)» con su propia pantalla (`/ubicacion`), que se eliminó.

**Privacidad:** las coordenadas no se registran en los logs; la prueba de integración solo imprime la precisión.

## 6. Decisiones

- **Sin última posición conocida:** puede ser de horas antes o de otro lugar; se pide siempre una lectura nueva.
- **Ubicación simulada rechazada:** una app de ubicación falsa permitiría emitir con coordenadas inventadas. El GPS del emulador (`adb emu geo fix`) no se marca como simulado (§8).
- **Ubicación aproximada aceptada con aviso:** es real y el contrato no exige precisión; se informa al usuario para que active la precisa.
- **(0, 0) se rechaza:** es la lectura típica sin señal; en la práctica nadie factura en el golfo de Guinea.

## 7. Pruebas

En el PC (GPS simulado):

```powershell
flutter test test/features/location test/app/location_app_test.dart
```

En Android (GPS real). Hay que preparar el escenario antes (ver el script de §8):

```powershell
flutter test integration_test/android_location_test.dart -d emulator-5554 --dart-define=LOCATION_SCENARIO=granted
```

- `granted`: permiso concedido (`adb shell pm grant com.example.facturacion_electronica android.permission.ACCESS_FINE_LOCATION`) y GPS activo. En el emulador, la posición se fija con `adb emu geo fix <longitud> <latitud>`; con `EXPECTED_LAT`/`EXPECTED_LON` se comprueba que coincide.
- `disabled`: ubicación del sistema desactivada (`adb shell cmd location set-location-enabled false`).
- El diálogo de permiso es del sistema y no se puede pulsar desde la prueba: el rechazo y el bloqueo se prueban con dobles en el PC y a mano en el teléfono.

## 8. Resultados

Fecha: 7 de diciembre de 2026.

| Tipo | Dónde | GPS | Resultado |
|---|---|---|---|
| Unitarias, de controlador y de widget | PC | Simulado | **32 nuevas**; batería completa: **276 aprobadas** (244 previas + 32), 4 omitidas (pruebas reales) |
| `android_location_test`, escenario `granted` | Emulador `Pixel_7_Pro`, Android 17 | **Real** (`geolocator` + posición fijada con `geo fix`) | Aprobada: posición leída igual a la fijada (±0,001°), precisión 5 m, no aproximada y **no marcada como simulada** |
| `android_location_test`, escenario `disabled` | Emulador | Ubicación del sistema apagada | Aprobada: mensaje y botón «Activar ubicación» |
| Repetición con FAC-001 (la tarjeta dentro del formulario), `granted` | Emulador | Real | Aprobada: precisión 5 m, no aproximada |
| Repetición con FAC-001, `disabled` | Emulador | Apagado | Aprobada en 2 de 4 ejecuciones; las 2 primeras agotaron el tiempo por la sobrecarga del emulador (ver abajo) |
| Teléfono físico | — | — | **PENDIENTE** |

Las 32 pruebas nuevas cubren:

- Servicio (14): lectura correcta con precisión alta y límite; GPS apagado sin pedir permiso; permiso pedido y concedido, rechazado o bloqueado; bloqueado sin diálogo; tiempo agotado; errores de la plataforma; ubicación simulada; coordenadas imposibles; aproximada; campos para la API; vigencia; mensajes y ajustes.
- Controlador (9): estado inicial sin lectura; lectura; reutilización de una lectura vigente y renovación de una antigua; error con `null`; error inesperado; reintento; solicitudes simultáneas; ajustes y repetición al volver; sin repetición si no se pasó por los ajustes.
- App completa (9): acceso desde Facturas (desde FAC-001, dentro del formulario de factura); carga visible; aviso de aproximada; permiso rechazado y reintento; permiso bloqueado, ajustes y repetición al volver; GPS apagado; ubicación simulada; actualizar; liberación al salir de la pantalla.

**Hallazgo:** en la primera ejecución con el emulador recién arrancado, la lectura agotó los 20 s que había entonces: el servicio de ubicación de Google aún se estaba iniciando y el registro de ubicación del sistema no mostró ninguna solicitud de la app al GPS. La repetición obtuvo la posición en pocos segundos. Como un GPS en frío también puede tardar en un teléfono, el límite se subió a 30 s; el usuario ve «Obteniendo la ubicación…» y puede reintentar.

**Repetición con FAC-001 (7 de diciembre):** las 2 primeras ejecuciones de `disabled` agotaron los 50 s de espera de la prueba con el emulador saturado (CPU al 85 %, un ANR registrado en esa sesión). Según el registro del sistema, la respuesta del GPS llegó tarde: cuando la llamada por fin se ejecutó, el script ya había vuelto a activar la ubicación, y entonces apareció el diálogo de permiso (61 s después de abrir la app). El orden del código no cambió (primero se comprueba el servicio, después el permiso) y la prueba del PC «GPS apagado sin pedir permiso» lo cubre. Con el emulador ya estable, la prueba pasó 2 veces seguidas. La prueba ahora informa el estado del controlador cuando se agota el tiempo.

**Llamadas a la API:** ninguna (la autenticación usa dobles).

Capturas (no versionadas) en `build/evidencias/fac-002/`:

1. Ubicación obtenida: coordenadas, precisión y hora.
2. Ubicación desactivada: mensaje, «Activar ubicación» y «Reintentar».

Con FAC-001, en `build/evidencias/fac-001/` (capturas 6 y 7): la misma tarjeta dentro del formulario de factura.

## 9. Limitaciones

- La ubicación todavía no se envía: falta la emisión (FAC-003). Desde FAC-001 se obtiene en el formulario de factura.
- Sin teléfono físico: falta probar la lectura con GPS real a la intemperie, el diálogo de permiso y la ubicación aproximada (DEV-003 está completada en Trello, pero esta tarea no tiene evidencia de un teléfono).
- `isMocked` detecta las apps de ubicación falsa de Android, no un dispositivo modificado.
