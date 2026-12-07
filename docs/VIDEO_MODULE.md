# COM-002 — Videos: miniatura y reproducción

Responsable: Esteban. Prioridad: Alta. Dependencias: API-001 y UI-001.
Rama: `feature/com-002-videos` (base `develop`, `071f44e`).

> Mandato (módulo VII, «Contenido y comunidad»): «videos (miniatura y reproducción)» con `GET /videos`. Cada módulo cuenta si funciona en la APK y sus llamadas aparecen en la bitácora del portal.

## 1. Criterios de aceptación (Trello)

| Criterio | Estado | Evidencia |
|---|---|---|
| Miniaturas visibles | ✅ | Catálogo real en el emulador con las miniaturas de `img.youtube.com` (prueba de integración y captura 1) |
| Reproducción funcional en Android | ✅ | Emulador `Pixel_7_Pro`, Android 17: reproducción automática, pausa, reanudación, pausa en segundo plano y liberación al volver (capturas 2 y 3) |
| Errores manejados | ✅ | Catálogo: carga, vacío, error de conexión, respuesta inválida, 429 y reintento. Reproductor: error real de YouTube con «Reintentar» y «Abrir en YouTube» (captura 4) |
| Bitácora | ⏳ | La lectura real `GET /videos` devolvió 200; falta que Esteban confirme las llamadas en «Llamadas al API» del portal |
| Evidencia (PR, captura o prueba) | ✅ | Pruebas y capturas. PR #9 (fusionado por error en `main`) y PR #10 → `develop` (`c5da124`), ambos del 7 de diciembre |
| Revisión cruzada | ⏳ | Pendiente (Charleny) |

## 2. Contrato de la API

`GET /videos` — OpenAPI 1.5.0, etiqueta «Noticias y videos».

- **Autenticación:** matrícula (`ApiAuthMode.matricula`). Aunque haya sesión, se envía la matrícula, como indica el contrato.
- **Parámetros:** ninguno. Sin paginación.
- **Respuesta 200:**

  ```json
  {"ok": true, "videos": [{"id": "…", "nombre": "…", "codigo_youtube": "oPc71x6FSCE",
    "url": "https://www.youtube.com/watch?v=…", "embed": "https://www.youtube.com/embed/…",
    "miniatura": "https://img.youtube.com/vi/oPc71x6FSCE/hqdefault.jpg"}]}
  ```

- **Límites:** «cualquier otra llamada», 120 por minuto. El 429 trae `RATE_LIMIT`, `reintentar_en` y `Retry-After`.
- El contrato no declara campos obligatorios ni errores propios de esta ruta.

**Respuesta real (6 de diciembre de 2026, una sola lectura):** HTTP 200, claves `ok` y `videos`, 8 videos, cada uno con `id`, `nombre`, `codigo_youtube`, `url`, `embed` y `miniatura`. Todas las miniaturas son de `img.youtube.com` y todas las URL de `www.youtube.com`. Coincide con el contrato.

### Validación aplicada (`VideoModel`)

| Caso | Tratamiento |
|---|---|
| Sin `ok: true` o `videos` no es una lista | `INVALID_RESPONSE` |
| Video sin `codigo_youtube` válido (11 caracteres `[A-Za-z0-9_-]`) | Se descarta (no se puede reproducir) |
| Lista con elementos y ninguno válido | `INVALID_RESPONSE` |
| `miniatura` ausente, vacía o sin `https` | Marcador «Miniatura no disponible» |
| `url` ausente o sin `https` | No se ofrece «Abrir en YouTube» |
| `nombre` vacío | «Video sin título» |
| `id` ausente | Se usa el código de YouTube |
| `id` repetido | Se conserva el primero |

No se usa `embed`: el reproductor carga el video por su código.

## 3. Formato multimedia y estrategia de reproducción

Los videos son **de YouTube**: no hay archivos ni streams directos. `video_player` no sirve para URL de YouTube y descargar el video iría contra las condiciones de YouTube y contra el mandato (no se pide almacenamiento).

Estrategia:

1. **Reproductor integrado:** IFrame Player API oficial de YouTube dentro de un WebView, con `youtube_player_iframe`. Se abre desde el catálogo y empieza a reproducirse solo.
2. **Alternativa externa:** «Abrir en YouTube» (`url_launcher`, modo `externalApplication`). Se ofrece siempre que la API envía una `url` https y, sobre todo, cuando YouTube no permite la reproducción integrada.

Comportamiento:

| Situación | Resultado |
|---|---|
| Abrir un video | Reproducción automática; botón «Pausar» / «Reproducir» y estado visible |
| Carga | Indicador sobre el reproductor; «Cargando el reproductor…» |
| Sin respuesta del reproductor en 25 s | Error «El reproductor no respondió…» con «Reintentar» |
| Error de YouTube | Mensaje en español según el código (2, 5, 100, 101, 105, 150, 152) |
| «Reintentar» | Se crea un WebView nuevo de inmediato y el anterior se libera en paralelo |
| Aplicación en segundo plano | Se pausa (`AppLifecycleListener.onHide`); al volver no se reanuda sola |
| Otra pantalla encima | Se pausa (`ModalRoute.isCurrent`) |
| Volver, logout, expiración o 401 | La pantalla se desmonta: se detiene el video, se cierra el controlador y se cancela la suscripción |
| Dos reproductores | `VideoPlaybackRegistry`: al reproducir uno, el anterior se pausa |

## 4. Arquitectura

```text
lib/features/videos/
├── domain/
│   ├── entities/video.dart                 Video (id, nombre, codigoYoutube, url, miniatura)
│   └── repositories/video_repository.dart  Contrato del catálogo
├── data/
│   ├── models/video_model.dart             Validación del contrato
│   ├── datasources/video_remote_data_source.dart   GET /videos (matrícula)
│   ├── repositories/video_repository_impl.dart     DioException → ApiException
│   └── player/youtube_iframe_playback.dart         Adaptador de YouTube y de url_launcher
├── application/
│   ├── video_providers.dart                Providers (repositorio, reproductor, registro, lanzador)
│   ├── video_catalog_controller.dart       Estado del catálogo
│   └── video_playback.dart                 Interfaz del reproductor, estados y registro
└── presentation/
    ├── video_routes.dart                   /videos y /videos/:videoId
    ├── screens/videos_screen.dart          Catálogo
    ├── screens/video_player_screen.dart    Reproducción
    └── widgets/video_card.dart, video_thumbnail.dart
```

- **HTTP:** `apiClientProvider` con `ApiAuth.options(ApiAuthMode.matricula)`. Se conservan el control de destino, el bloqueo por 429 y el registro seguro (solo método y código).
- **Catálogo (`videoCatalogProvider`):** `Notifier` con estado propio (`loading`, `loaded`, `failure`, `videos`).
  - Se carga una vez y se conserva mientras la app está abierta: volver a la pantalla no repite la solicitud.
  - `load()` reutiliza la solicitud en curso: varios toques en «Reintentar» o «Actualizar» hacen una sola llamada.
  - Si una actualización falla, se conservan los videos y el error se muestra en un `SnackBar`.
  - No hay reintentos automáticos. El `build` es síncrono, así que el reintento automático de Riverpod 3 no se activa.
  - Se actualiza con el botón de la barra o deslizando hacia abajo.
- **Reproductor:** la interfaz `VideoPlayback` aísla el WebView. Las pantallas lo crean con `videoPlaybackFactoryProvider`, así que las pruebas usan un doble sin WebView.
- **Navegación:** `/videos` y `/videos/:videoId` son rutas protegidas (`AuthRouteGuard`). El reproductor busca el video por `id` en el catálogo; si la ruta se abre directamente, primero carga el catálogo.
- **Acceso provisional:** botón «Ver videos de facturación» en el marcador de la pestaña Dashboard de `MainShell` (DASH-001, Esteban). No se tocaron las pestañas ni las pantallas de Charleny.

### Interfaz

- Identidad de UI-001: `AppBar` azul marino, tarjetas blancas de 24 px, botón principal verde y `LoadingView`, `ErrorView` y `EmptyStateView` compartidos.
- Cuadrícula adaptable: 1 columna en teléfono, 2 o 3 en tableta u horizontal. La altura de cada tarjeta tiene en cuenta el tamaño de texto del sistema.
- Miniaturas decodificadas al ancho mostrado (`cacheWidth`) para ahorrar memoria; fondo neutro mientras cargan.
- Reproductor limitado al 70 % del alto en horizontal y a 960 px de ancho.
- Las tarjetas se anuncian como «Reproducir <título>» en el lector de pantalla.

## 5. Dependencias incorporadas

| Paquete | Versión | Motivo |
|---|---|---|
| `youtube_player_iframe` | ^6.0.4 (6.0.4) | IFrame Player API oficial en WebView: reproducir y pausar, estados, errores con código y `close()` |
| `url_launcher` | ^6.3.3 (6.3.3) | «Abrir en YouTube». Ya era dependencia transitiva de `youtube_player_iframe`; se declara porque la app la usa directamente |

Compatibilidad comprobada en pub.dev y en la caché local:

- `youtube_player_iframe` 6.0.4 exige Dart ^3.11 y Flutter ≥3.38; el proyecto usa 3.13.7 y 3.47.9.
- `url_launcher` 6.3.3 exige Dart ^3.11 y Flutter ≥3.41.
- Se descartó `youtube_player` 4.0.x (sucesor nativo) porque exige **Flutter ≥3.50 y Dart ^3.14**.
- `pubspec.lock` solo ganó 14 entradas nuevas (`url_launcher_*`, `webview_flutter*`, `youtube_player_iframe*`). Ninguna dependencia existente cambió de versión.

**Android:**

- Sin permisos nuevos: basta `INTERNET`, que ya estaba.
- Sin `<queries>`: solo se usa `launchUrl`, no `canLaunchUrl`.
- `usesCleartextTraffic="false"` se mantiene; todo es `https`.
- `minSdk` 24 se mantiene.

## 6. Seguridad y rendimiento

- **Sin credenciales fuera de la API:** el WebView solo recibe el código del video, en modo de privacidad mejorada (`youtube-nocookie.com`). Las miniaturas son peticiones públicas sin cabeceras. «Abrir en YouTube» abre la `url` https de la API.
- **429:** el cliente compartido bloquea las solicitudes hasta que vence `Retry-After` o `reintentar_en`. «Reintentar» durante el bloqueo no llega a la red.
- **Sin solicitudes duplicadas:** solicitud compartida y catálogo conservado.
- **Recursos del reproductor:** el controlador se cierra, la suscripción se cancela, el temporizador se detiene y el registro se libera en `dispose`. El paquete detiene el video al cerrar.
- **Bitácora local:** solo método y código HTTP. Nunca la matrícula ni el token.
- No se descargan ni almacenan videos.

## 7. Ejecución

```powershell
flutter test test/features/videos test/app/videos_app_test.dart
```

Prueba real de la API (una sola solicitud; requiere la variable de entorno):

```powershell
$env:API_TEST_MATRICULA = '<matrícula>'; flutter test test/features/videos/data/videos_live_test.dart; Remove-Item Env:API_TEST_MATRICULA
```

En Android (emulador o teléfono). Sin `--dart-define-from-file`, la prueba del catálogo real se omite:

```powershell
flutter test integration_test/android_video_test.dart -d emulator-5554 --dart-define-from-file=.env
```

Esta prueba sobrescribe `app-debug.apk`: hay que recompilar la APK después.

## 8. Resultados de las pruebas (6 de diciembre de 2026)

| Tipo | Dónde | API | Resultado |
|---|---|---|---|
| Unitarias y de widget (`flutter test`) | PC | Simulada | **244 aprobadas** (206 previas + 38 de COM-002), 4 omitidas (pruebas reales) |
| Lectura real `GET /videos` (`videos_live_test`) | PC | **Real** | Aprobada: 200, 8 videos válidos, formato del contrato |
| `integration_test/android_video_test.dart` con `.env` | Emulador `Pixel_7_Pro`, Android 17, WebView 156 | **Real** (catálogo) + YouTube real | 2 de 2 aprobadas; repetida el 7 de diciembre sobre el código final: 2 de 2 |
| `integration_test` completa sin matrícula (sesión + videos) | Emulador | Simulada + YouTube real | 8 aprobadas, 1 omitida (catálogo real) |

Las 38 pruebas nuevas cubren:

- Contrato y validación: 10 pruebas.
- Repositorio con HTTP simulado: matrícula, vacío, inválida, sin conexión, tiempo agotado, mensaje `error` de la API y 429 sin segunda llamada (8 pruebas).
- Controlador: éxito, vacío, error y reintento, sin duplicados, error al actualizar y error inesperado; registro de reproducción (7 pruebas).
- Mensajes de error de YouTube (1 prueba).
- App completa (12 pruebas):
  - acceso desde Dashboard, miniaturas y marcador, sin repetir la solicitud;
  - vacío, error y reintento, error al actualizar;
  - reproducir y pausar, error con reintento y apertura externa, apertura fallida;
  - liberación al volver, segundo plano, pantalla encima, logout y video inexistente.

**Regresión de autenticación:** las 206 pruebas anteriores siguen aprobadas y las 7 de `android_session_test` también, en el emulador.

**Evidencia de Android:**

- Prueba 1, catálogo real: 3 tarjetas visibles en pantalla con miniaturas de YouTube.
- El primer video («¿Qué es la Facturación Electrónica?») empezó solo: 0:02 de 3:50.
- Se pausó y reanudó, se pausó al pasar a segundo plano y se liberó al volver.
- Prueba 2: un código con formato válido pero inexistente produjo un error real del reproductor, mostrado con «Reintentar» y «Abrir en YouTube». «Reintentar» volvió a cargar y terminó otra vez en error.
- Capturas (no versionadas) en `build/evidencias/com-002/`:
  1. Catálogo con miniaturas reales.
  2. Reproduciendo.
  3. En pausa.
  4. Error de reproducción, con el mensaje neutral («YouTube no permite reproducir este video dentro de la aplicación…»).

  Las cuatro se rehicieron el 7 de diciembre de 2026 al repetir la prueba sobre el código final (mensaje neutral, sin `ClipRRect` y recarga en paralelo).

## 9. Bitácora y hallazgos

- **Primera ejecución en Android:** tras «Reintentar», el indicador de carga no aparecía hasta terminar de liberar el WebView anterior. Se corrigió: el reproductor nuevo se crea primero y el anterior se libera en paralelo. Segunda ejecución: 2 de 2.
- **YouTube devuelve 150/152 («no insertable») para un video inexistente**, no 100. El mensaje de esos códigos ya no culpa al propietario.
- **El WebView no respeta `ClipRRect`:** el video salía con esquinas rectas y el panel de error con esquinas redondeadas. Se quitó el redondeo.
- **Capturas con Git Bash:** `adb pull /sdcard/...` necesita `MSYS_NO_PATHCONV=1`; si no, la ruta del dispositivo se convierte en una de Windows y no se guarda nada.
- **Repetición sobre el código final (7 de diciembre de 2026):** el primer intento falló porque el reproductor de YouTube no se inició en 30 s. El emulador acababa de arrancar en frío y estaba saturado (carga media de 14 a 17, latencia de 470 ms hacia YouTube); la segunda prueba falló en cadena. Se esperó a que la carga bajara de 4 y se repitió una vez: 2 de 2. Con el emulador recién arrancado conviene esperar unos minutos antes de probar la reproducción.
- **Llamadas reales a la API de esta tarea:** cinco `GET /videos`, todas con 200: una desde la PC (`videos_live_test`) y cuatro desde el emulador (las cuatro ejecuciones de la prueba de integración con `.env`). Ninguna escritura ni emisión.

## 10. Limitaciones conocidas

- **`youtube_player_iframe` está marcado como «no longer maintained»** (6.0.4, 21 de noviembre de 2026). Su sucesor, `youtube_player`, exige Flutter ≥3.50. Migrar cuando el proyecto actualice Flutter; la interfaz `VideoPlayback` limita el cambio a `youtube_iframe_playback.dart`.
- Depende del servicio de YouTube y de su política de inserción. Si YouTube bloquea un video dentro del WebView, queda la opción «Abrir en YouTube».
- Sin pantalla completa, para no dejar bloqueada la orientación al salir. El video se puede ver en horizontal dentro de la pantalla.
- El catálogo se conserva en memoria durante la sesión de la app. No hay caché sin conexión: sin red se muestra el error y «Reintentar».
- El acceso es provisional desde la pestaña Dashboard. El menú de contenido (noticias, videos y foro) debe acordarse con COM-001 y COM-003 (Charleny) y con DASH-001.
- Probado en el emulador, no en un teléfono físico (DEV-003 sigue pendiente).
- Las miniaturas no tienen caché en disco: se usa la caché en memoria de Flutter.
