# Estilo visual — FACTURACION-ITLA

Rediseño del 8 de diciembre de 2026, pedido por Esteban. Se tomó como referencia el estilo minimalista de una plantilla de la comunidad de Figma («Online Bike Shopping App»): botones en relieve, un degradado para la acción principal y pocas cosas por pantalla. De la plantilla solo se copió el estilo, no su contenido.

## 1. Modo claro y oscuro

- La app sigue el modo del teléfono: `MaterialApp` usa `theme: AppTheme.light`, `darkTheme: AppTheme.dark` y `themeMode: ThemeMode.system` (`lib/app/app.dart`).
- Ningún color de pantalla va fijo. Los colores salen de `AppPalette.of(context)`, una `ThemeExtension` con una versión clara y otra oscura.
- La barra de estado también cambia: `MainShell` aplica `AppPalette.overlayStyle`. Las pantallas de acceso usan iconos claros porque van sobre el degradado.

## 2. Tokens (`lib/app/app_theme.dart`)

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `background` | `#EDF0F5` | `#242C3B` | Fondo de las pantallas |
| `surface` → `surfaceEnd` | `#F5F7FA` | `#353D50` → `#2A3242` | Tarjetas (degradado suave) |
| `field` | `#E2E7EE` | `#1D2431` | Campos y zonas hundidas |
| `shadowDark` / `shadowLight` | `#C5CEDB` / blanco | `#181D27` / `#38445A` | Las dos sombras del relieve |
| `text` / `muted` | `#141B2B` / `#657084` | blanco / `#A4ABBA` | Texto principal y secundario |
| `success`, `warning`, `danger` | verde, ámbar, rojo | versiones más claras | Estados DGII y avisos |

- **Degradado principal** (`AppColors.primaryGradient`): `#34C8E8` → `#4E4AF2`. Se usa en el botón principal (`FilledButton`), el botón flotante, la pestaña activa, el resumen del Dashboard y las pantallas de acceso.
- **Color por sección** (`AppSection`): Dashboard violeta, Facturas azul, Clientes naranja, Productos verde azulado, Perfil rosa. También hay colores para verificar, mapa, noticias, foro, videos, Mi empresa (cian), tasas (ámbar) y cuenta. Cada sección usa el mismo color en la barra inferior, en los accesos y en los menús.

## 3. Piezas compartidas (`lib/shared/widgets/soft_ui.dart`)

- `SoftCard`: tarjeta en relieve que reemplaza a `Card`. Acepta los mismos parámetros (`margin`, `clipBehavior`, `color`) más `padding`, `radius` y `onTap`.
- `IconTile`: cuadro con el color de una sección y un icono blanco. Puede llevar un texto debajo (el tipo de comprobante en «Mis facturas»). Con `IconTile.text` muestra iniciales (clientes).
- `SoftIconButton`: botón cuadrado en relieve con un icono de color, como «Verificar» y «Mapa» en «Mis facturas».
- `GradientFab`: botón flotante con el degradado («Nueva factura», «Nuevo cliente», «Nuevo producto»).
- `ScreenHeader`: título grande, subtítulo y acciones de una pestaña.

## 4. Tema global

- `FilledButton` dibuja el degradado con `ButtonStyle.backgroundBuilder`, con borde blanco translúcido y un resplandor. Cuando está desactivado usa el color `field`.
- `OutlinedButton` se dibuja en relieve, sin borde. En el reproductor de video, sobre fondo negro, se anula con `backgroundBuilder: (context, states, child) => child!`.
- Los campos se rellenan con `field` (aspecto hundido) y se ven igual dentro de una tarjeta que sobre el fondo. Por eso ya no existe `FieldsOnBackground`.
- La barra inferior (`MainShell`) es propia: la pestaña activa se eleva en un cuadro con el degradado, un poco inclinado. Las etiquetas siguen siendo texto, como esperan las pruebas.

## 5. Icono de la app

- El icono lleva las caras de Esteban y Charleny a color sobre un degradado radial claro. Fue la variante «Claro», elegida por Esteban.
- La imagen maestra está en `docs/branding/icono_equipo_1080.png`.
- Android usa un icono adaptable (`mipmap-anydpi-v26/ic_launcher.xml`), formado por una capa `ic_launcher_foreground` de 108 dp y un fondo blanco (`values/ic_launcher_background.xml`).
- Para Android 7 (minSdk 24) hay un `ic_launcher.png` redondo en cada densidad.
- La pantalla nativa de arranque (`launch_background.xml`) sigue siendo la de Flutter.

## 6. Reglas

- No escribir colores fijos en las pantallas: usar `AppPalette`, `AppSection` o `AppColors.primaryGradient`.
- Usar las piezas de `soft_ui.dart` antes de crear otras.
- Revisar cada cambio visual en los dos modos. En el emulador:
  - `adb shell cmd uimode night yes` activa el modo oscuro.
  - `adb shell cmd uimode night no` vuelve al claro.
