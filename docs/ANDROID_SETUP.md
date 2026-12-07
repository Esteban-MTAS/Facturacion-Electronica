# Configuración Android y APK de depuración (DEV-003)

Guía para compilar la APK de depuración, instalarla en un teléfono real y probarla. No contiene credenciales.

## 1. Entorno verificado (6 de diciembre de 2026, equipo de Esteban)

| Componente | Versión | Estado |
|---|---|---|
| Flutter / Dart | 3.47.9 (stable) / 3.13.7 | `flutter doctor -v` sin incidencias |
| Android SDK | Platform android-37.2, build-tools 37.0.0 | Licencias aceptadas |
| JDK de Gradle | OpenJDK 21 (incluido en Android Studio) | Compila con destino Java 17 |
| Gradle / AGP / Kotlin | 9.3.1 / 9.1.0 / 2.4.0 | Compila |
| `minSdk` / `targetSdk` / `compileSdk` | 24 / 36 / 36 | `minSdk` 24 es el mínimo de flutter_secure_storage 11.2.0 |
| flutter_secure_storage | 11.2.0 | AES-GCM con claves del Android Keystore |
| ADB | 37.0.1, en `%LOCALAPPDATA%\Android\sdk\platform-tools` | No está en el PATH |
| Emulador | `Pixel_7_Pro` (Android 17, API 37, x86_64, Play Store, páginas de 16 KB) | Operativo con GPU por software (sección 5.1) |

`adb` no está en el PATH. Para usarlo en PowerShell:

```powershell
$adb = "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe"
```

Opcional: añadir esa carpeta al PATH del usuario desde Configuración de Windows › Variables de entorno.

## 2. Configurar la matrícula (sin subirla a Git)

La aplicación lee la matrícula de `API_MATRICULA` en tiempo de compilación (`String.fromEnvironment`). No se escribe en el código.

1. Copia la plantilla:

   ```powershell
   Copy-Item .env.example .env
   ```

2. Abre `.env` y escribe tu matrícula después de `API_MATRICULA=`, sin comillas ni espacios.
3. Comprueba que Git lo ignora. Debe mostrar la regla `.gitignore:2:.env`:

   ```powershell
   git check-ignore -v .env
   ```

Notas:

- `.env` y `.env.*` están en `.gitignore`; solo `.env.example` se versiona.
- Nunca pongas contraseñas ni tokens en `.env`: la aplicación solo necesita la matrícula.
- La matrícula queda dentro de la APK compilada. **No compartas la APK fuera del equipo.**
- Si compilas sin `.env`, la aplicación funciona, pero al iniciar sesión muestra «Esta versión de la aplicación no tiene configurada la matrícula de la API» (`API_NOT_CONFIGURED`) y no envía nada.

## 3. Compilar la APK de depuración

```powershell
flutter pub get
```

```powershell
flutter build apk --debug --dart-define-from-file=.env
```

- Resultado: `build\app\outputs\flutter-apk\app-debug.apk`, de unos 234 MB porque incluye todas las arquitecturas y el modo depuración.
- La carpeta `build/` y los `*.apk` están en `.gitignore`.
- Para una APK más pequeña, solo para teléfonos ARM de 64 bits, que son casi todos los actuales:

  ```powershell
  flutter build apk --debug --target-platform android-arm64 --dart-define-from-file=.env
  ```

## 4. Preparar el teléfono

1. **Activar las opciones de desarrollador:** Ajustes › Acerca del teléfono › toca 7 veces **Número de compilación**. En Xiaomi, toca **Versión de MIUI/HyperOS**; en Samsung, entra en Información de software.
2. **Activar la depuración USB:** Ajustes › Sistema › Opciones de desarrollador › **Depuración USB**. En Xiaomi activa también **Instalar vía USB**.
3. **Conectar** con un cable **de datos**; algunos cables solo cargan.
4. **Autorizar:** en el teléfono aparece «¿Permitir depuración USB?». Marca «Permitir siempre desde este equipo» y acepta.
5. **Comprobar:**

   ```powershell
   & $adb devices -l
   ```

   Debe aparecer el teléfono como `device`. Si aparece `unauthorized`, desbloquea el teléfono y acepta el aviso. Si no aparece nada, cambia de cable o de puerto USB, o instala el controlador USB del fabricante.

### Depuración inalámbrica (Android 11 o superior, opcional)

1. Teléfono y PC en la misma red Wi-Fi.
2. Opciones de desarrollador › **Depuración inalámbrica** › **Vincular dispositivo con código de vinculación**.
3. En la PC:

   ```powershell
   & $adb pair IP:PUERTO_DE_VINCULACION
   ```

   Escribe el código de 6 dígitos que muestra el teléfono.
4. Después:

   ```powershell
   & $adb connect IP:PUERTO
   ```

   Usa el puerto que aparece en la pantalla principal de Depuración inalámbrica.

## 5. Instalar y ejecutar

Instalar la APK compilada:

```powershell
& $adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

O ejecutar con recarga en caliente (hot reload) desde el código:

```powershell
flutter run --dart-define-from-file=.env
```

Con `flutter run` activo: `r` hace hot reload, `R` hace hot restart y `q` sale.

Desinstalar (también borra la sesión guardada):

```powershell
& $adb uninstall com.example.facturacion_electronica
```

### 5.1 Emulador (alternativa mientras no haya teléfono)

La aceleración WHPX de Windows está operativa (`emulator -accel-check`). Con la GPU automática, el emulador se quedaba en `offline` más de 10 minutos; con GPU por software arranca en unos 54 s:

```powershell
& "$env:LOCALAPPDATA\Android\sdk\emulator\emulator.exe" -avd Pixel_7_Pro -no-snapshot-load -no-boot-anim -gpu swiftshader_indirect -no-audio
```

Para comprobar que arrancó, `& $adb devices` debe listar `emulator-5554  device`. Para apagarlo:

```powershell
& $adb -e emu kill
```

### 5.2 Pruebas automatizadas en Android (`integration_test`)

`integration_test/android_session_test.dart` ejecuta la aplicación en el dispositivo o emulador con el **almacenamiento seguro real** (Android Keystore). Sustituye la API por dobles, así que no hace llamadas de red ni necesita credenciales:

```powershell
flutter test integration_test -d emulator-5554
```

Con un teléfono, se usa su identificador de `flutter devices` en lugar de `emulator-5554`.

Son **7 pruebas** (6 de DEV-003 y 1 de AUTH-003); la tercera recorre dos escenarios (restauración y logout):

| # | Prueba (`testWidgets`) | Escenarios que cubre |
|---|---|---|
| 1 | Guarda, lee y elimina la sesión cifrada | Escritura, lectura y borrado de `auth.session.v1` en el Keystore |
| 2 | Guarda y elimina la marca de cierre pendiente | Persistencia de `auth.session.revoked.v1` |
| 3 | Login, cierre de la app y restauración | Login → nuevo arranque restaura sin credenciales → logout con confirmación borra el token → nuevo arranque muestra el login |
| 4 | Sin conexión conserva la sesión y permite reintentar | Restauración sin red: la sesión sigue guardada y «Reintentar» entra al inicio |
| 5 | Una sesión rechazada (401) se elimina del Keystore | 401 al restaurar: borrado del almacenamiento y login |
| 6 | Clave temporal, cambio obligatorio y reinicio sin la obligación (AUTH-003) | Recuperación → login con la clave temporal → cambio obligatorio → el Keystore guarda `debe_cambiar_clave = false` y no contiene ni la clave temporal ni la nueva contraseña → nuevo arranque entra al inicio |
| 7 | Sin matrícula avisa y no envía la solicitud | `API_NOT_CONFIGURED` sin solicitud de red |

**COM-002:** `integration_test/android_video_test.dart` añade 2 pruebas con el **reproductor real** de YouTube (WebView), así que necesita internet:

- Catálogo real, miniaturas y reproducción: solo con `--dart-define-from-file=.env`, porque hace un `GET /videos` real.
- Video inexistente: error de reproducción y reintento.

Sin `.env`, `flutter test integration_test` ejecuta 8 pruebas y omite 1. Detalle en `docs/VIDEO_MODULE.md` §7 y §8.

**FAC-002:** `integration_test/android_location_test.dart` añade 2 pruebas con el **GPS real** (`geolocator`). Cada una exige preparar su escenario y pasar `--dart-define=LOCATION_SCENARIO=granted` o `disabled`; sin esa variable se omiten. Detalle en `docs/LOCATION_MODULE.md` §7 y §8.

**Importante:** `flutter test integration_test` sustituye `build\app\outputs\flutter-apk\app-debug.apk` por la versión de prueba. Después hay que volver a ejecutar `flutter build apk --debug ...` antes de instalar o compartir la APK.

### 5.3 Resultados en el emulador (6 de diciembre de 2026)

Entorno: emulador `Pixel_7_Pro`, Android 17 (API 37), APK de depuración compilada **sin `--dart-define-from-file`**, es decir, sin matrícula. Todas las pruebas usan la API simulada o ninguna llamada de red; **ninguna se ejecutó contra la API real**.

La batería de `integration_test` se repitió sobre el código final, después de la corrección de la barra de estado: 6 de 6 aprobadas. La APK se recompiló después de esa ejecución, se reinstaló y se comprobaron los iconos claros.

**AUTH-003 (6 de diciembre de 2026):** con la prueba nueva, 7 de 7 aprobadas sobre el código final. Las capturas del flujo detectaron que `MainShell` heredaba los iconos claros de la barra de estado; se corrigió con iconos oscuros y se volvió a verificar. La APK se recompiló después (unos 245 MB).

| Verificación | Resultado |
|---|---|
| `integration_test` 1: guardar, leer y eliminar la sesión en el Keystore | ✅ |
| `integration_test` 2: marca de cierre pendiente en el Keystore | ✅ |
| `integration_test` 3: login, cierre de la app, restauración y logout que borra el token | ✅ |
| `integration_test` 4: sin conexión, la sesión se conserva y «Reintentar» entra al inicio | ✅ |
| `integration_test` 5: sesión rechazada (401) eliminada del Keystore | ✅ |
| `integration_test` 6: sin matrícula avisa `API_NOT_CONFIGURED` y no envía la solicitud | ✅ |
| Instalación de la APK (`adb install`) y apertura desde el lanzador | ✅ |
| Envío a segundo plano y regreso | ✅ sin errores |
| Cierre forzado (`am force-stop`) y reapertura | ✅ sin errores |
| Validación del formulario vacío | ✅ mensajes en ambos campos |
| Login → Registro → botón Atrás del sistema | ✅ |
| Fallos de la aplicación en logcat (`FATAL EXCEPTION` / búfer `crash`) | ✅ ninguno (*) |
| Contraste de la barra de estado sobre la cabecera azul | Corregido: iconos claros (`SystemUiOverlayStyle.light`), verificado en la APK final |

(*) Logcat muestra `SIGABRT` de `android.hardware.uwb-service`, un servicio de la imagen del emulador ajeno a la aplicación.

Observación: durante el arranque en frío, Android muestra su pantalla de inicio nativa (fondo blanco con el icono de Flutter) antes de la pantalla de carga azul. El icono del lanzador sigue siendo el de Flutter. No afecta al funcionamiento; queda para una tarea de identidad visual.

**No verificado en el emulador:** el login, la restauración y el logout contra la **API real**, que requieren `.env` y la cuenta de pruebas. Tampoco se verificaron el reinicio del dispositivo ni el modo avión real.

## 6. Pruebas en el dispositivo físico (PENDIENTES)

**Estado: ninguna ejecutada.** No hay un dispositivo físico disponible (6 de diciembre de 2026). Siguen siendo obligatorias para cerrar DEV-003.

Usar la cuenta de pruebas existente: **no registrar usuarios nuevos sin necesidad** y no repetir operaciones contra la API.

| # | Prueba | Pasos | Resultado esperado |
|---|---|---|---|
| 1 | Apertura | Abrir «Facturación» | Carga breve y luego el login |
| 2 | Navegación | Login › «Regístrate» › «Ya tengo cuenta» | Navega sin errores |
| 3 | Validaciones | «Entrar» con campos vacíos | Errores en los campos sin consumir la API |
| 4 | Login real | Credenciales de la cuenta de pruebas | Entra a Dashboard |
| 5 | Persistencia | Cerrar la aplicación desde Recientes y volver a abrirla | Entra directamente, sin pedir credenciales |
| 6 | Reinicio | Reiniciar el teléfono y abrir la aplicación | Sesión restaurada |
| 7 | Segundo plano | Enviar a segundo plano unos minutos y volver | Sigue en la pantalla, con la sesión activa |
| 8 | Sin Internet | Modo avión, cerrar y abrir la aplicación | Pantalla de carga con «Reintentar»; la sesión sigue guardada |
| 9 | Reconexión | Quitar el modo avión y pulsar «Reintentar» | Entra a Dashboard |
| 10 | Logout | Perfil › «Cerrar sesión» › confirmar | Vuelve al login con «Sesión cerrada correctamente.» |
| 11 | Token eliminado | Cerrar y abrir la aplicación tras el logout | Muestra el login: no hay sesión guardada |
| 12 | Errores | Login con una contraseña incorrecta | Un único aviso con el mensaje del servidor |
| 13 | Ajuste visual | Revisar el teclado, el giro de pantalla y el texto grande | Nada cortado ni tapado por el teclado |

Evidencia sugerida para Trello: capturas del teléfono (botón de encendido + bajar volumen) o, desde la PC:

```powershell
& $adb shell screencap -p /sdcard/captura.png
```

```powershell
& $adb pull /sdcard/captura.png captura.png
```

No uses `adb exec-out screencap -p > captura.png` en PowerShell: la redirección corrompe la imagen.

Antes de compartir las capturas, comprueba que no muestran contraseñas.

## 7. Problemas frecuentes

| Síntoma | Solución |
|---|---|
| `adb` no se reconoce | Usar `$adb` (sección 1) o añadir `platform-tools` al PATH |
| El dispositivo aparece `unauthorized` | Desbloquear el teléfono y aceptar el aviso; si no aparece, Opciones de desarrollador › Revocar autorizaciones y reconectar |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Desinstalar la versión anterior (firma distinta) y reinstalar |
| `INSTALL_FAILED_USER_RESTRICTED` (Xiaomi) | Activar «Instalar vía USB» |
| Aviso `API_NOT_CONFIGURED` | Falta `.env` o `API_MATRICULA`; recompilar con `--dart-define-from-file=.env` |
| «No se pudo establecer conexión.» | Revisar Internet del teléfono; la API exige HTTPS |
| Sesión perdida tras restaurar una copia de seguridad | Comportamiento esperado: la sesión se excluye de las copias (`dataExtractionRules`) |
