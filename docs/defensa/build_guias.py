# Genera las guías de defensa (HTML) para Esteban y Charleny.
# Uso: python docs/defensa/build_guias.py <carpeta_salida> <icono_png> <num_pruebas>
# Luego: chrome --headless=new --no-pdf-header-footer --print-to-pdf=<pdf> file:///<html>
import base64
import html
import sys
from pathlib import Path

out_dir = Path(sys.argv[1])
icon_b64 = base64.b64encode(Path(sys.argv[2]).read_bytes()).decode()
N_TESTS = sys.argv[3]

CSS = """
@page { size: A4; margin: 18mm 17mm 18mm 17mm; }
* { box-sizing: border-box; }
html { -webkit-print-color-adjust: exact; print-color-adjust: exact; }
body { font-family: "Segoe UI", "Segoe UI Variable Text", Arial, sans-serif; color: #1d2433;
       font-size: 10.4pt; line-height: 1.5; margin: 0; }
h1, h2, h3 { font-family: "Segoe UI Variable Display", "Segoe UI", sans-serif; color: #141a2b; }
h1 { font-size: 25pt; line-height: 1.15; margin: 0 0 6pt; font-weight: 700; }
h2 { font-size: 15pt; margin: 22pt 0 8pt; padding-bottom: 5pt; font-weight: 700;
     border-bottom: 2.5pt solid; border-image: linear-gradient(90deg,#34C8E8,#4E4AF2) 1; break-after: avoid; }
h3 { font-size: 11.5pt; margin: 14pt 0 4pt; font-weight: 650; break-after: avoid; }
p { margin: 0 0 7pt; }
ul, ol { margin: 0 0 8pt; padding-left: 17pt; }
li { margin-bottom: 3pt; }
code { font-family: "Cascadia Mono", Consolas, monospace; font-size: 8.8pt; background: #eef1f8;
       padding: 0.5pt 3pt; border-radius: 3pt; color: #2b2f6b; }
table { width: 100%; border-collapse: collapse; margin: 4pt 0 10pt; font-size: 9.4pt; }
th { text-align: left; font-weight: 650; background: #eef1f8; color: #141a2b; }
th, td { padding: 5pt 7pt; border-bottom: 0.6pt solid #d6dbe8; vertical-align: top; }
tr { break-inside: avoid; }
.cover { display: flex; gap: 18pt; align-items: center; padding: 8pt 0 14pt;
         border-bottom: 0.6pt solid #d6dbe8; margin-bottom: 6pt; }
.cover img { width: 92pt; height: 92pt; border-radius: 22pt; box-shadow: 0 6pt 18pt rgba(78,74,242,.25); }
.cover .who { font-size: 12pt; color: #4a5168; margin: 0; }
.cover .meta { font-size: 9pt; color: #6b7287; margin-top: 6pt; }
.lead { font-size: 11.2pt; color: #2a3147; }
.say { border-left: 3pt solid #4E4AF2; background: #f4f5ff; padding: 7pt 10pt; margin: 4pt 0 9pt;
       border-radius: 0 6pt 6pt 0; break-inside: avoid; }
.say b.t { display: block; color: #4E4AF2; font-size: 8.8pt; margin-bottom: 2pt; font-weight: 650; }
.note { background: #fff7e8; border: 0.6pt solid #f1d49b; padding: 7pt 10pt; border-radius: 6pt;
        margin: 6pt 0 10pt; break-inside: avoid; }
.qa { break-inside: avoid; margin-bottom: 8pt; }
.qa .q { font-weight: 650; color: #141a2b; margin-bottom: 1pt; }
.qa .a { color: #2a3147; }
.me td:first-child { white-space: nowrap; }
.mine { background: #f0fbfe; }
.tag { display: inline-block; font-size: 8pt; padding: 0 5pt; border-radius: 8pt; background: #e3f6fb;
       color: #0f6c80; font-weight: 600; }
.check li { list-style: none; margin-left: -14pt; }
.check li::before { content: "☐  "; color: #4E4AF2; }
.foot { margin-top: 18pt; font-size: 8.6pt; color: #6b7287; border-top: 0.6pt solid #d6dbe8; padding-top: 6pt; }
.pb { break-before: page; }
"""


def esc(s):
    return html.escape(s, quote=False)


def page(title, body):
    return f"""<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><title>{esc(title)}</title>
<style>{CSS}</style></head><body>{body}</body></html>"""


def cover(nombre, rol, resumen):
    return f"""
<div class="cover">
  <img src="data:image/png;base64,{icon_b64}" alt="Icono de la app">
  <div>
    <h1>Guía de defensa y video</h1>
    <p class="who"><b>{esc(nombre)}</b> · {esc(rol)}</p>
    <p class="meta">Facturación Electrónica (FACTURACION-ITLA) · Desarrollo de Aplicaciones Móviles, ITLA · diciembre de 2026</p>
  </div>
</div>
<p class="lead">{resumen}</p>
"""


# ---------------------------------------------------------------------------
# Secciones compartidas
# ---------------------------------------------------------------------------

REPARTO = [
    # (bloque, quién, qué se ve, duración)
    ("1. Presentación", "Esteban", "Nombre del grupo, integrantes y qué hace la app (emite facturas electrónicas reales en TesteCF con la API del curso).", "0:20"),
    ("2. Acceso", "Charleny", "Pantalla de carga, inicio de sesión y registro. Explica que diseñó estas pantallas y los componentes compartidos.", "1:00"),
    ("3. Clientes", "Charleny", "Lista con búsqueda, crear un cliente consultando el RNC en la DGII, editar y eliminar. Explica su módulo.", "1:30"),
    ("4. Productos y nueva factura", "Esteban", "Catálogo de productos. Factura 32: elegir cliente y productos, ver los totales confirmados por la API, la ubicación GPS, emitir y la respuesta de la DGII.", "2:00"),
    ("5. Mis facturas", "Esteban", "Detalle con estado DGII, PDF dentro de la app, compartir por WhatsApp, mapa con un marcador por factura, adjuntar foto y verificar una factura.", "1:30"),
    ("6. Dashboard y perfil", "Esteban", "Resumen (total, ITBIS, cantidad) con el gráfico. Perfil con foto, Mi empresa (datos y logo de los PDF), tasas de cambio, cambiar clave y cerrar sesión.", "1:15"),
    ("7. Contenido", "Charleny", "Noticias con detalle, videos con reproducción y foro (ver, preguntar, responder). Aclara que los programó Esteban y explica cómo se usan.", "1:00"),
    ("8. Cierre", "Ambos", "Cómo se organizaron (Trello, ramas y PR hacia develop), un problema resuelto cada uno y el modo oscuro.", "0:40"),
]


def reparto_table(yo):
    rows = []
    for bloque, quien, que, dur in REPARTO:
        cls = ' class="mine"' if quien in (yo, "Ambos") else ""
        rows.append(f"<tr{cls}><td><b>{esc(bloque)}</b></td><td>{esc(quien)}</td><td>{esc(que)}</td><td>{dur}</td></tr>")
    return f"""
<h2>Reparto del video</h2>
<p>El mandato pide que se vea la app funcionando (emitir, respuesta DGII, PDF, mapa y demás módulos), que <b>los dos aparezcan</b>
y que <b>cada uno explique lo que hizo</b>. Este es el reparto propuesto (unos 9 minutos). Tus bloques están resaltados.</p>
<table><tr><th>Bloque</th><th>Quién</th><th>Qué se ve</th><th>Min.</th></tr>{''.join(rows)}</table>
<div class="note"><b>Antes de grabar:</b> la cuenta de pruebas con al menos un cliente y dos productos; el GPS encendido; el teléfono en modo claro
(cambiar a oscuro al final para mostrarlo); notificaciones silenciadas. Emitir <b>una sola</b> factura en el video: cada emisión consume un NCF real.</div>
"""


COMO_FUNCIONA = """
<h2>Cómo funciona la app (lo que cualquiera de los dos debe saber explicar)</h2>
<p>El profesor puede elegir a cualquiera para defender todo el proyecto. Esta es la explicación corta de cada pieza.</p>
<h3>Arquitectura</h3>
<ul>
<li><b>Feature-First:</b> cada módulo vive en <code>lib/features/&lt;módulo&gt;/</code> con cuatro capas: <code>domain</code> (entidades y reglas),
<code>data</code> (llamadas a la API y modelos JSON), <code>application</code> (controladores Riverpod con el estado) y <code>presentation</code> (pantallas).
Lo común está en <code>lib/core</code> (red, errores, almacenamiento) y <code>lib/shared</code> (widgets, navegación).</li>
<li><b>Riverpod</b> maneja el estado; <b>GoRouter</b> la navegación; <b>Dio</b> las llamadas HTTP.</li>
<li>Las pantallas no tienen lógica: llaman al controlador, el controlador al repositorio y el repositorio a la API.</li>
</ul>
<h3>Sesión y seguridad</h3>
<ul>
<li>Antes del login la cabecera <code>Authorization</code> lleva la <b>matrícula</b>; después, el <b>token</b>, sin «Bearer». Lo pone
<code>AuthInterceptor</code> (<code>lib/core/network/interceptors/auth_interceptor.dart</code>), que además solo deja salir solicitudes hacia la API del curso.</li>
<li>El token se guarda cifrado con <code>flutter_secure_storage</code> (Android Keystore). No está escrito en el código: sale del login.</li>
<li>Al abrir la app se restaura la sesión; si la API responde <b>401</b>, se borra la sesión y se vuelve al login.</li>
<li>Recuperar clave muestra la clave temporal y obliga a cambiarla. <code>AuthRouteGuard</code> decide a qué pantalla se puede ir.</li>
<li>Si se pasa el límite de la API (<b>429</b>), la app muestra el mensaje y espera los segundos de <code>reintentar_en</code>; no reintenta en bucle.</li>
</ul>
<h3>Emitir una factura</h3>
<ol>
<li>El formulario (tipo 31 o 32) toma el cliente y los productos del catálogo o escritos a mano. Los catálogos salen de <code>GET /catalogos</code>.</li>
<li>El teléfono calcula los totales con enteros (centavos) en <code>InvoiceCalculator</code>, y <code>POST /facturas/calcular</code> los confirma. Si difieren, mandan los de la API.</li>
<li>Justo antes de emitir se lee la <b>ubicación real</b> con <code>geolocator</code>. Se rechazan ubicaciones simuladas y (0,0). Sin ubicación no se emite.</li>
<li><code>POST /facturas</code> envía la factura con un <code>uid</code>: si se reintenta la misma factura, la API no la emite dos veces.</li>
<li>La DGII responde <i>aceptado</i> (32 pequeña) o <i>enviado</i> (31). La app consulta <code>GET /facturas/{id}/estado</code> <b>cada 3 s</b> hasta <code>es_final</code> (máximo 40 veces).</li>
</ol>
<h3>Lo demás</h3>
<ul>
<li><b>Mis facturas:</b> lista paginada, detalle, PDF (<code>pdfx</code>, dentro de la app), compartir (enlace de 72 h para WhatsApp o correo) y mapa (<code>flutter_map</code> con OpenStreetMap, sin clave).</li>
<li><b>Dashboard:</b> <code>GET /estadisticas</code>; el gráfico de barras está hecho con widgets propios.</li>
<li><b>Cámara:</b> foto de perfil y adjuntos con <code>image_picker</code> (cámara o galería), comprimidos antes de subirlos (máx. 6 MB).</li>
<li><b>Contenido:</b> noticias con detalle, videos de YouTube dentro de la app y foro con preguntas y respuestas.</li>
<li><b>Extras:</b> modo oscuro, PDF dentro de la app, productos y servicios, <b>Mi empresa</b> (datos y logo que salen en los PDF, <code>/empresa</code>) y <b>tasas de cambio</b> con conversor (<code>GET /tasas</code>).</li>
<li><b>Diseño:</b> estilo en relieve, icono con las caras del equipo y modo claro u oscuro según el teléfono.</li>
</ul>
"""

PROBLEMAS = """
<h2>Problemas que resolvimos (para «¿qué problemas tuvieron?»)</h2>
<table>
<tr><th>Problema</th><th>Cómo se resolvió</th></tr>
<tr><td>El módulo de clientes enviaba <code>rnc_cedula</code>, pero el contrato de la API usa <code>rnc</code>; además no buscaba ni paginaba (solo llegaban 20).</td>
<td>Se revisó contra el OpenAPI y se corrigió en el PR #15: campo <code>rnc</code>, búsqueda, paginación, rutas y pruebas.</td></tr>
<tr><td>Los totales podían no coincidir con la API por los decimales.</td>
<td>Se comprobó con pocas llamadas reales cómo redondea <code>calcular</code> y se calcula con enteros (centavos). Coincide al centavo.</td></tr>
<tr><td>La APK fallaba con <code>API_NOT_CONFIGURED</code>.</td>
<td>La matrícula entra al compilar con <code>--dart-define-from-file=.env</code>; el archivo <code>.env</code> no se sube a GitHub.</td></tr>
<tr><td>Varios Pull Requests se abrieron hacia <code>main</code> por error.</td>
<td>Se corrigieron con otro PR hacia <code>develop</code>, que es la rama de integración.</td></tr>
<tr><td>El emulador era muy lento en la PC.</td>
<td>Pruebas automáticas con dobles (no tocan la API) y el emulador solo para recorridos puntuales.</td></tr>
<tr><td>Al perder la conexión, la app podía sacar del login a un usuario con sesión válida.</td>
<td>Si el error es temporal, se conserva la sesión y se ofrece reintentar.</td></tr>
<tr><td>Campos de texto invisibles sobre el fondo en algunos formularios.</td>
<td>El rediseño les dio su propio color (<code>AppPalette.field</code>) en modo claro y oscuro.</td></tr>
</table>
"""

PREGUNTAS_COMUNES = [
    ("¿Cómo se organizó el equipo?",
     "Con un tablero de Trello: una tarjeta por tarea con responsable, criterios y dependencias. En GitHub, una rama por tarea y un Pull Request hacia <code>develop</code>. Esteban coordinó e integró; Charleny hizo el diseño inicial y el módulo de clientes. Las decisiones quedan en <code>docs/</code>."),
    ("¿Dónde se guarda el token? ¿Está en el código?",
     "No está en el código: sale del login y se guarda cifrado con <code>flutter_secure_storage</code>, que usa el Android Keystore. Comprobamos que la APK no contiene ningún token."),
    ("¿Qué pasa si el token expira?",
     "Cualquier respuesta 401 borra la sesión guardada y lleva al login con el aviso «Tu sesión ha expirado»."),
    ("¿Por qué la factura lleva ubicación? ¿Se puede falsear?",
     "El mandato exige la ubicación real del teléfono. Se pide el permiso, se hace una lectura nueva y se rechazan las simuladas y (0,0). Sin ubicación, la app no emite."),
    ("¿Cómo evitan emitir dos veces la misma factura?",
     "Cada factura lleva un <code>uid</code> que solo cambia si cambia la factura. La API no emite dos veces el mismo <code>uid</code>, y la app no reintenta sola."),
    ("¿Cómo saben si la DGII la aceptó?",
     "Consultando <code>/facturas/{id}/estado</code> cada 3 segundos hasta que la respuesta es final; se detiene al salir de la pantalla o tras 40 consultas."),
    ("¿Qué hacen con el límite de llamadas (429)?",
     "Se muestra el mensaje y se bloquean las llamadas durante los segundos que indica la API. No hay reintentos en bucle."),
    ("¿Cómo probaron la app?",
     f"Con {N_TESTS} pruebas automáticas que usan dobles (no llaman a la API) y con pocas pruebas reales controladas: una emisión 31 y una 32, ambas aceptadas por la DGII."),
    ("¿Usaron inteligencia artificial?",
     "Respondan con la verdad: sí, usamos Claude como asistente de programación. Las decisiones, la revisión y las pruebas fueron del equipo, y entendemos el código que entregamos. Esto ya consta en la documentación del repositorio."),
]


def preguntas(extra):
    items = PREGUNTAS_COMUNES + extra
    body = "".join(f'<div class="qa"><div class="q">{q}</div><div class="a">{a}</div></div>' for q, a in items)
    return f"<h2>Preguntas probables y cómo responderlas</h2>{body}"


def dia_defensa():
    return """
<h2>El día de la defensa</h2>
<p>El profesor puede pedir emitir en vivo, mostrar código, explicar una pantalla o enseñar las llamadas en la bitácora.</p>
<ul class="check">
<li>Teléfono cargado, con la APK final instalada, la sesión iniciada, GPS encendido e internet.</li>
<li>Un cliente y dos productos ya creados, para emitir una factura 32 en menos de un minuto.</li>
<li>La PC con el repositorio abierto en <code>develop</code>. Saber abrir rápido los archivos de la tabla «Dónde está tu código».</li>
<li>El portal del estudiante abierto, con sesión, en «Llamadas al API».</li>
<li>Los tres enlaces del PDF de entrega probados ese día: repositorio, APK y video.</li>
<li>No emitir varias facturas para «probar»: cada una consume un NCF y queda en la bitácora.</li>
</ul>
"""


def footer():
    return '<p class="foot">Preparado a partir del código del repositorio, de <code>docs/</code> y del mandato del proyecto final. Repasen juntos el reparto antes de grabar.</p>'


# ---------------------------------------------------------------------------
# Esteban
# ---------------------------------------------------------------------------

esteban_mine = """
<h2>Tu parte en el proyecto</h2>
<p>Coordinaste el equipo y el repositorio, y programaste la base técnica y la mayoría de los módulos. Según el historial de Git y el tablero:</p>
<table class="me">
<tr><th>Tarea</th><th>Qué hiciste</th></tr>
<tr><td>GIT-001, ADM-001</td><td>Repositorio, ramas (<code>develop</code> como integración), README y registro del equipo en el foro.</td></tr>
<tr><td>ARC-001, API-001</td><td>Arquitectura Feature-First con Riverpod y GoRouter; cliente Dio con interceptores (matrícula/token, destino permitido, 429, registro seguro).</td></tr>
<tr><td>AUTH-001/002/003</td><td>Registro, login, sesión guardada y restaurada, expiración (401), logout, recuperar y cambiar la clave.</td></tr>
<tr><td>FAC-001/002/003</td><td>Formulario 31/32 con cálculo exacto, ubicación GPS real, emisión con <code>uid</code> y consulta del estado DGII.</td></tr>
<tr><td>DASH-001, COM-002</td><td>Dashboard con gráfico; videos con reproducción dentro de la app.</td></tr>
<tr><td>Módulos de la app completa</td><td>Productos, «Mis facturas» (PDF, compartir, mapa, verificar), adjuntos, perfil con foto, noticias y foro. Eran tarjetas de Charleny; los hiciste con su acuerdo para terminar a tiempo.</td></tr>
<tr><td>Integración, UI-002, REL-001</td><td>Integraste el diseño de Charleny con la sesión, corregiste el módulo de clientes (PR #15), hiciste el rediseño, el icono y la APK firmada.</td></tr>
</table>
"""

esteban_guion = """
<h2>Tu guion para el video</h2>
<p>Habla con tus palabras; esto es una guía de qué decir mientras se ve cada pantalla.</p>
<div class="say"><b class="t">Bloque 1 · Presentación</b>
«Somos el grupo [nombre]: Charlenys Puello y Esteban Mata. Hicimos una app Android que emite facturas electrónicas reales en el ambiente de pruebas de la DGII usando la API del curso. Yo coordiné el equipo y programé la base de la app y la mayoría de los módulos; Charleny hizo el diseño inicial y el módulo de clientes.»</div>
<div class="say"><b class="t">Bloque 4 · Productos y nueva factura</b>
Muestra el catálogo y abre «Nueva factura». «Elijo el cliente y los productos. Los totales los calcula el teléfono con enteros, en centavos, y la API los confirma con <i>calcular</i>; si no coinciden, mandan los de la API. Aquí está mi ubicación real: sin GPS la app no deja emitir.» Emite. «La DGII respondió; la app consulta el estado cada 3 segundos hasta que es final.»</div>
<div class="say"><b class="t">Bloque 5 · Mis facturas</b>
«En el detalle se ven los productos y el estado DGII. El PDF se abre dentro de la app, con su código QR. Puedo compartirla por WhatsApp con un enlace que dura 72 horas. En el mapa cada factura tiene un marcador donde se emitió. También puedo adjuntar una foto y verificar una factura.»</div>
<div class="say"><b class="t">Bloque 6 · Dashboard y perfil</b>
«El inicio resume el total, el ITBIS y la cantidad, con un gráfico. En el perfil cambio la foto con la cámara. En Mi empresa están los datos y el logo que salen en el PDF, y en Tasas de cambio convierto un monto con la API. También cambio la clave o cierro sesión. La sesión queda guardada cifrada; si el token expira, la app vuelve al login.»</div>
<div class="say"><b class="t">Bloque 8 · Cierre (con Charleny)</b>
«Nos organizamos con Trello y GitHub: una rama por tarea y Pull Requests hacia develop. Un problema que resolví fue que los totales coincidieran al centavo con la API: comprobé cómo redondea y calculé con enteros.» Cambia el teléfono a modo oscuro para mostrarlo.</div>
"""

esteban_codigo = """
<h2>Dónde está tu código</h2>
<p>Si el profesor pide «muéstrame cómo…», abre estos archivos.</p>
<table>
<tr><th>Te pueden pedir</th><th>Archivo</th></tr>
<tr><td>La cabecera Authorization (matrícula / token)</td><td><code>lib/core/network/interceptors/auth_interceptor.dart</code></td></tr>
<tr><td>Manejo de 429 y mensajes de error de la API</td><td><code>lib/core/errors/api_error_handler.dart</code>, <code>api_error_interceptor.dart</code></td></tr>
<tr><td>Login, sesión guardada, 401 y logout</td><td><code>lib/features/auth/application/auth_controller.dart</code></td></tr>
<tr><td>A qué pantalla se puede ir</td><td><code>lib/features/auth/application/auth_route_guard.dart</code></td></tr>
<tr><td>Cálculo de totales</td><td><code>lib/features/invoices/domain/services/invoice_calculator.dart</code></td></tr>
<tr><td>Formulario de factura</td><td><code>lib/features/invoices/application/invoice_form_controller.dart</code></td></tr>
<tr><td>Ubicación GPS</td><td><code>lib/features/location/application/location_controller.dart</code>, <code>data/geolocator_location_service.dart</code></td></tr>
<tr><td>Emitir con <code>uid</code></td><td><code>lib/features/invoices/application/invoice_issue_controller.dart</code></td></tr>
<tr><td>Estado DGII cada 3 s</td><td><code>lib/features/invoices/application/invoice_status_controller.dart</code></td></tr>
<tr><td>PDF, mapa y detalle</td><td><code>lib/features/invoices/presentation/screens/invoice_pdf_screen.dart</code>, <code>invoice_map_screen.dart</code>, <code>invoice_detail_screen.dart</code></td></tr>
<tr><td>Dashboard y gráfico</td><td><code>lib/features/dashboard/presentation/dashboard_screen.dart</code>, <code>bar_chart.dart</code></td></tr>
<tr><td>Mi empresa y tasas (extras)</td><td><code>lib/features/company/</code>, <code>lib/features/rates/</code></td></tr>
<tr><td>Tema claro/oscuro</td><td><code>lib/app/app_theme.dart</code> (<code>AppPalette</code>)</td></tr>
</table>
"""

esteban_extra_q = [
    ("¿Por qué Riverpod y no setState?",
     "Porque separa el estado de las pantallas: los controladores se prueban sin interfaz y varias pantallas comparten el mismo estado (por ejemplo, la sesión)."),
    ("¿Qué pasa al cerrar sesión sin internet?",
     "Primero se marca el cierre y se borra la sesión del teléfono; luego se avisa a la API. Si no se pudo avisar, la marca impide restaurar esa sesión y se completa en el siguiente arranque."),
    ("¿Por qué hiciste módulos que eran de Charleny?",
     "Por tiempo: con su acuerdo terminé esos módulos para llegar a la entrega. Su aporte está en el diseño inicial y en el módulo de clientes, que se integraron y siguen en la app."),
]

esteban_body = (
    cover("Esteban Josue Mata Acosta", "Coordinación técnica",
          "Esta guía resume qué explicar en el video y en la defensa: tu parte, el guion de tus bloques, cómo funciona la app, dónde está tu código y las preguntas que puede hacer el profesor.")
    + esteban_mine + reparto_table("Esteban") + esteban_guion
    + '<div class="pb"></div>' + COMO_FUNCIONA + esteban_codigo + PROBLEMAS
    + preguntas(esteban_extra_q) + dia_defensa() + footer()
)

# ---------------------------------------------------------------------------
# Charleny
# ---------------------------------------------------------------------------

charleny_mine = """
<h2>Tu parte en el proyecto</h2>
<p>Tu código está en el repositorio con tu nombre (commits <code>c3321fd</code> y <code>bfb9c36</code>) y sigue en la app final. Según el historial de Git y el tablero:</p>
<table class="me">
<tr><th>Tarea</th><th>Qué hiciste</th></tr>
<tr><td>REQ-001, DEV-001</td><td>Con Esteban: análisis del mandato y la rúbrica, y diagnóstico del entorno (Flutter, Git, Android).</td></tr>
<tr><td>DEV-002</td><td>Instalación del SDK de Flutter en <code>C:\\src\\flutter</code> y corrección del PATH.</td></tr>
<tr><td>UI-001 · Diseño inicial</td><td>Pantallas de <b>inicio de sesión</b> y <b>registro</b>, el encabezado de acceso, el primer tema de colores, la primera barra de pestañas y los componentes compartidos: <code>AppTextField</code>, <code>PrimaryButton</code>, <code>LoadingView</code>, <code>ErrorView</code> y <code>EmptyStateView</code>.</td></tr>
<tr><td>CLI-001 · Clientes</td><td>El módulo completo por capas: entidad <code>Cliente</code>, repositorio, fuente de datos que llama a la API, controlador con buscar, crear, editar y eliminar, y las pantallas de lista y formulario.</td></tr>
<tr><td>ENT-002</td><td>El PDF de entrega con los datos del equipo y los tres códigos QR (pendiente).</td></tr>
</table>
<div class="note">Después, el diseño se integró con la sesión y se rediseñó, y al módulo de clientes se le corrigieron detalles (PR #15). Conviene que sepas qué cambió: ver «Lo que se corrigió en tu módulo».</div>
"""

charleny_guion = """
<h2>Tu guion para el video</h2>
<p>Habla con tus palabras; esto es una guía de qué decir mientras se ve cada pantalla.</p>
<div class="say"><b class="t">Bloque 2 · Acceso</b>
Abre la app desde el icono. «Yo hice el diseño inicial de la app: las pantallas de inicio de sesión y de registro, y los componentes que se repiten en todas las pantallas, como los campos de texto, el botón principal y las vistas de carga, error y lista vacía.» Muestra el registro (sin enviarlo) y entra con la cuenta. «Los campos validan el correo y la clave antes de llamar a la API, y los errores muestran el mensaje que devuelve la API.»</div>
<div class="say"><b class="t">Bloque 3 · Clientes</b>
«Mi módulo es el de clientes. Aquí está la lista con búsqueda.» Crea uno: escribe un RNC y pulsa consultar. «Este botón consulta el RNC en la DGII con <i>GET /rnc</i> y llena el nombre.» Guarda, edita un dato y elimina uno de prueba. «Por dentro está por capas: la pantalla llama al controlador, el controlador al repositorio y el repositorio a la API: <i>GET, POST, PUT y DELETE /clientes</i>.»</div>
<div class="say"><b class="t">Bloque 7 · Contenido</b>
«Estos módulos los programó Esteban; yo muestro cómo se usan.» Abre una noticia, reproduce un video y entra al foro: abre una pregunta y, si acordaron hacerlo, publica una respuesta corta.</div>
<div class="say"><b class="t">Bloque 8 · Cierre (con Esteban)</b>
«Un problema que tuvimos en mi módulo fue que enviaba el campo <i>rnc_cedula</i> y la API esperaba <i>rnc</i>; lo encontramos comparando con el contrato de la API y se corrigió.»</div>
"""

charleny_codigo = """
<h2>Dónde está tu código</h2>
<p>Si el profesor pide «muéstrame tu parte», abre estos archivos.</p>
<table>
<tr><th>Qué es</th><th>Archivo</th></tr>
<tr><td>Inicio de sesión</td><td><code>lib/features/auth/presentation/screens/login_screen.dart</code></td></tr>
<tr><td>Registro</td><td><code>lib/features/auth/presentation/screens/register_screen.dart</code></td></tr>
<tr><td>Encabezado de las pantallas de acceso</td><td><code>lib/features/auth/presentation/widgets/auth_header.dart</code></td></tr>
<tr><td>Componentes compartidos</td><td><code>lib/shared/widgets/</code>: <code>app_text_field.dart</code>, <code>primary_button.dart</code>, <code>loading_view.dart</code>, <code>error_view.dart</code>, <code>empty_state_view.dart</code></td></tr>
<tr><td>Entidad Cliente</td><td><code>lib/features/clientes/domain/entities/cliente.dart</code></td></tr>
<tr><td>Llamadas a la API de clientes y RNC</td><td><code>lib/features/clientes/data/datasources/cliente_remote_data_source.dart</code></td></tr>
<tr><td>Repositorio</td><td><code>lib/features/clientes/data/repositories/cliente_repository_impl.dart</code></td></tr>
<tr><td>Controlador (buscar, crear, actualizar, eliminar)</td><td><code>lib/features/clientes/application/clientes_controller.dart</code></td></tr>
<tr><td>Pantallas</td><td><code>lib/features/clientes/presentation/screens/clientes_list_screen.dart</code>, <code>cliente_form_screen.dart</code></td></tr>
</table>
<h3>Cómo explicar tu módulo en 30 segundos</h3>
<p><code>ClientesListScreen</code> observa <code>clientesControllerProvider</code>. Al escribir en la búsqueda se llama a <code>buscar(texto)</code>; al guardar el formulario,
a <code>crear(...)</code> o <code>actualizar(...)</code>; al borrar, a <code>eliminar(id)</code>. El controlador usa el repositorio, y el repositorio usa
<code>ClienteRemoteDataSource</code>, que hace <code>GET/POST /clientes</code>, <code>PUT/DELETE /clientes/{id}</code> y <code>GET /rnc/{rnc}</code>.
Después de crear, editar o eliminar, el controlador actualiza la lista que ya tiene en memoria (agrega, reemplaza o quita ese cliente) sin volver a pedirla a la API.</p>
<h3>Lo que se corrigió en tu módulo (PR #15)</h3>
<ul>
<li>El campo del RNC se llama <code>rnc</code> en la API (se enviaba <code>rnc_cedula</code>), y es opcional.</li>
<li>Se añadieron la búsqueda en la API y la paginación (antes solo llegaban 20 clientes).</li>
<li>Se conectaron las rutas y se añadieron pruebas automáticas.</li>
<li>El botón de consultar RNC llena el nombre vacío; si ya había otro nombre, ofrece usar el de la DGII.</li>
</ul>
"""

charleny_extra_q = [
    ("¿Qué hiciste tú exactamente?",
     "El diseño inicial (login, registro y los componentes compartidos) y el módulo de clientes completo por capas. Abre <code>clientes_controller.dart</code> y explica <code>buscar</code>, <code>crear</code>, <code>actualizar</code> y <code>eliminar</code>."),
    ("¿Cómo funciona la consulta del RNC?",
     "El formulario llama a <code>GET /rnc/{rnc}</code> con la matrícula. Si la DGII lo encuentra, devuelve la razón social y la app la pone en el campo del nombre."),
    ("¿Qué pasa si la API devuelve un error al crear un cliente?",
     "La API responde con <code>ok: false</code> y un mensaje; el formulario lo captura como <code>ApiException</code>, lo muestra en un aviso y se queda abierto para corregir."),
    ("Emite una factura en vivo.",
     "Ve a Facturas → Nueva factura, elige tipo 32, el cliente y un producto, espera que aparezca la ubicación y pulsa Emitir. Practícalo antes con Esteban: también te puede tocar a ti."),
]

charleny_body = (
    cover("Charlenys Puello", "Diseño inicial y módulo de clientes",
          "Esta guía resume qué explicar en el video y en la defensa: tu parte, el guion de tus bloques, cómo funciona la app, dónde está tu código y las preguntas que puede hacer el profesor. Cualquiera de los dos puede ser elegido para defender todo el proyecto, así que repasa también la parte general.")
    + charleny_mine + reparto_table("Charleny") + charleny_guion
    + '<div class="pb"></div>' + charleny_codigo + COMO_FUNCIONA + PROBLEMAS
    + preguntas(charleny_extra_q) + dia_defensa() + footer()
)

out_dir.mkdir(parents=True, exist_ok=True)
(out_dir / "guia_defensa_esteban.html").write_text(page("Guía de defensa · Esteban", esteban_body), encoding="utf-8")
(out_dir / "guia_defensa_charleny.html").write_text(page("Guía de defensa · Charleny", charleny_body), encoding="utf-8")
print("ok")
