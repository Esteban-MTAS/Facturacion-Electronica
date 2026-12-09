# APK final y descarga — REL-001

Tarjeta: «Generar APK release, instalar en otro celular y publicar descarga accesible».

Criterios de aceptación:

- La APK release instala y funciona en un teléfono distinto.
- El enlace público funciona sin iniciar sesión.
- La APK no contiene ningún token fijo.

## 1. Decisiones (8 de diciembre de 2026)

- **Firma:** clave propia de Esteban. `android/app/build.gradle.kts` la usa si existe `android/key.properties`. Si no existe, la release se firma con la clave de depuración, como antes.
- **Paquete:** se mantiene `com.example.facturacion_electronica`. Solo importa si la app se publica en Play Store.
- **Descarga:** Google Drive, compartida con «Cualquier persona con el enlace». El repositorio de GitHub es privado, así que un Release no sería público.

## 2. Crear la clave (una sola vez, la crea Esteban)

El keystore y sus contraseñas **nunca** se suben al repositorio: `.gitignore` excluye `*.jks`, `*.keystore` y `key.properties`. Hay que guardarlo fuera del proyecto y con copia de seguridad. Si se pierde, ninguna APK nueva podrá actualizar la instalada: habrá que desinstalar primero.

```powershell
New-Item -ItemType Directory -Force "$env:USERPROFILE\keys"
keytool -genkeypair -v -keystore "$env:USERPROFILE\keys\facturacion-itla.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias facturacion
```

`keytool` pide las contraseñas y los datos del certificado (nombre, organización, país). Después hay que crear `android/key.properties` con este contenido. La ruta del keystore se escribe con barras `/`:

```properties
storePassword=<contraseña del keystore>
keyPassword=<contraseña de la clave>
keyAlias=facturacion
storeFile=C:/Users/<usuario>/keys/facturacion-itla.jks
```

## 3. Compilar y comprobar

```powershell
flutter build apk --release --dart-define-from-file=.env
```

- Sale `build\app\outputs\flutter-apk\app-release.apk`, universal: arm64, armv7 y x86_64, unos 58 MB. Es la que se comparte porque instala en cualquier teléfono con Android 7 o superior.
- Sin `--dart-define-from-file=.env`, la app falla con `API_NOT_CONFIGURED`.

Comprobaciones antes de publicar:

- Firma: `apksigner verify --print-certs` debe mostrar el certificado de la clave propia, no `CN=Android Debug`. `apksigner` está en `Android/Sdk/build-tools/<versión>/`.
- Matrícula: debe estar dentro de `lib/*/libapp.so`. Se comprueba comparando con `.env`, sin imprimir el valor.
- Sin token fijo: no hay JWT (`eyJ…`), ni `Bearer …`, ni los valores ficticios de las pruebas. La sesión se obtiene al iniciar sesión y se guarda en `flutter_secure_storage`.

## 4. Instalar y publicar

1. En un teléfono que ya tenga una versión anterior, **desinstalarla primero**: la firma cambió y Android rechaza la actualización.
2. Instalar la APK en un teléfono **distinto** al de desarrollo (criterio de REL-001). Probar el login, la lista de facturas, el formulario y el mapa, en modo claro y en modo oscuro.
3. Subirla a Google Drive y compartirla con «Cualquier persona con el enlace» como lector.
4. Probar el enlace sin sesión iniciada. Drive muestra un aviso porque no puede analizar archivos tan grandes en busca de virus; «Descargar de todos modos» la baja.
5. Anotar en `docs/PROJECT_STATUS.md` el enlace, la fecha y el SHA-1 de la APK publicada.

## 5. Versión publicada

| Fecha | Versión | Archivo | SHA-1 | Enlace |
|---|---|---|---|---|
| 8 de diciembre de 2026 | 1.0.0 (1) | `Facturacion-ITLA-1.0.0.apk`, 60 408 358 bytes | `8d2a7c4fe6915b409e6a2303d8a9f6a07101fc5a` | [Google Drive](https://drive.google.com/file/d/1d-ijrwYoJFeNC6PCX9mch1nB-yr0LRv5/view?usp=sharing) |
| 8 de diciembre de 2026 | 1.0.1 (2): Mi empresa, tasas, enlaces seguros y sin reintentos automáticos | `Facturacion-ITLA-1.0.1.apk`, 60 605 462 bytes | `385eacbba0f054a8a8c1e8a842ecf8dcc1190097` | El mismo enlace, reemplazando el archivo con «Administrar versiones» |

Si se publica una APK nueva, añadir una fila y subir `version` en `pubspec.yaml` para que Android la acepte como actualización.
