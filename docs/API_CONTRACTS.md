# API-001 — Contratos e infraestructura HTTP

## 1. Objetivo

Establecer una infraestructura centralizada, segura y reutilizable para la comunicación entre la aplicación móvil de facturación electrónica y la API de práctica del ITLA.

## 2. Información de la API

- URL base: https://factura.ia3x.com/apix
- Documentación: https://factura.ia3x.com/apix/docs
- Versión del contrato: 1.5.0
- Especificación: OpenAPI 3.0.3
- Ambiente: DGII TesteCF.
- Cliente HTTP: Dio 5.11.1.
- Gestión de dependencias: Riverpod.

## 3. Arquitectura

La infraestructura HTTP se encuentra centralizada dentro de `lib/core`.

| Archivo | Responsabilidad |
|---|---|
| api_config.dart | Configuración general y tiempos de espera. |
| api_endpoints.dart | Centralización de rutas. |
| api_client.dart | Creación y configuración de Dio. |
| api_auth_mode.dart | Modalidades de autenticación. |
| api_client_provider.dart | Integración con Riverpod. |
| auth_interceptor.dart | Administración del encabezado Authorization. |
| api_error_interceptor.dart | Procesamiento de errores y límites de solicitudes. |
| api_error_handler.dart | Transformación de errores HTTP. |
| api_exception.dart | Representación estructurada de excepciones. |
| logging_interceptor.dart | Registro seguro de solicitudes. |

## 4. Autenticación

La API utiliza el encabezado Authorization sin requerir el prefijo Bearer.

Se contemplan cuatro modalidades:

- matricula: autenticación mediante matrícula.
- session: autenticación mediante token de sesión.
- matriculaOrSession: admite cualquiera de las dos modalidades.
- none: solicitud pública sin autenticación.

Cada solicitud debe declarar explícitamente su modalidad de autenticación.

## 5. Contratos principales

| Método | Endpoint | Autenticación |
|---|---|---|
| POST | /usuarios | Matrícula |
| POST | /auth/login | Matrícula |
| POST | /auth/reset | Matrícula |
| GET | /auth/me | Token |
| POST | /auth/cambiar-clave | Token |
| POST | /auth/logout | Token |
| GET | /clientes | Token |
| GET | /productos | Token |
| GET | /facturas | Token |
| POST | /facturas | Token |
| POST | /facturas/calcular | Matrícula o token |
| GET | /estadisticas | Token |
| GET | /catalogos | Matrícula o token |
| GET | /noticias | Matrícula |
| GET | /videos | Matrícula |
| GET | /foro/preguntas | Matrícula |

El inventario ampliado de rutas se encuentra en api_endpoints.dart. La especificación OpenAPI oficial prevalece ante cualquier diferencia.

### Contratos de contraseña (AUTH-003)

| Endpoint | Cuerpo | Respuesta | Implementación |
|---|---|---|---|
| POST /auth/reset (matrícula) | `{correo}` | 200 `{ok, mensaje, clave_temporal}`; 404 «Correo no registrado» | `AuthRemoteDataSource.resetPassword` |
| POST /auth/cambiar-clave (token) | `{nueva (mín. 6), actual?}`; `actual` no se exige con una sesión abierta con clave temporal | 200 sin esquema; 401 | `AuthRemoteDataSource.changePassword` con `ApiAuth.explicitSession(token)` |

- Un 200 sin `clave_temporal` se rechaza como `INVALID_RESPONSE`.
- `/auth/reset` no declara 429 en su ruta. La sección general de OpenAPI lo incluye en el límite de 20 solicitudes por minuto, y se trata como el resto de los 429.
- El contrato no indica si la sesión sigue siendo válida tras el cambio. Ver `docs/PASSWORD_MANAGEMENT.md`.

### Contrato de videos (COM-002)

| Endpoint | Respuesta | Implementación |
|---|---|---|
| GET /videos (matrícula, sin parámetros) | 200 `{ok, videos: [{id, nombre, codigo_youtube, url, embed, miniatura}]}` | `VideoRemoteDataSource.fetchVideos` y `VideoModel` |

- Los videos son de YouTube: `codigo_youtube` (11 caracteres) y `miniatura` en `img.youtube.com`. `embed` no se usa.
- Un 200 sin `ok: true` o sin la lista `videos` se rechaza como `INVALID_RESPONSE`. Los videos sin código válido se descartan.
- Respuesta real del 6 de diciembre de 2026: 8 videos, con exactamente las claves del contrato.
- Detalle en `docs/VIDEO_MODULE.md`.

### Ubicación de las facturas (FAC-002)

| Endpoint | Campos | Implementación |
|---|---|---|
| POST /facturas (token) | `latitud`, `longitud` (number) **obligatorias** | `GeoLocation.toRequestFields()` (la emisión llega con FAC-003) |
| POST /facturas/{id}/nota-credito y nota-debito (`NotaNueva`) | `latitud`, `longitud` obligatorias | Igual |
| POST /borradores/{id}/emitir | `latitud`, `longitud` opcionales; tienen prioridad sobre las del borrador | Igual |
| GET /facturas/cercanas | `latitud`, `longitud` en la consulta; `km` máx. 500 | Mapa (HIS-003, Charleny) |

- El contrato no fija rango ni precisión. La app solo envía lecturas reales del GPS (`docs/LOCATION_MODULE.md`).

### Formulario de factura (FAC-001)

| Endpoint | Auth | Uso |
|---|---|---|
| GET /catalogos | Matrícula o token | Tipos 31/32, tipos y formas de pago, tasas de ITBIS y bien/servicio. Una solicitud mientras la app está abierta |
| POST /facturas/calcular | Matrícula o token | Comprobación de los totales tras cada cambio (espera de 800 ms). No llega a la DGII ni consume NCF |

- Se envían con `ApiAuthMode.matriculaOrSession`: con sesión va el token.
- `descuento` es un monto de la línea, no un porcentaje. El subtotal de la línea se redondea al centavo y el ITBIS se calcula sobre ese subtotal redondeado (comprobado con la API el 7 de diciembre de 2026).
- `calcular` responde 200 con `valida_para_emitir: false` y `avisos` cuando falta el cliente (31, o 32 desde RD$250,000), y **422** con `error` para cantidades ≤ 0 o descuentos mayores que el monto.
- Los códigos de los catálogos llegan como texto o número según la lista (las provincias mezclan ambos).
- Detalle y casos reales en `docs/INVOICE_FORM.md`.

## 6. Configuración HTTP

- Tiempo de conexión: 15 segundos.
- Tiempo de envío: 60 segundos.
- Tiempo de respuesta: 60 segundos.
- Intervalo recomendado de consulta del estado DGII: 3 segundos.
- Redirecciones automáticas: deshabilitadas.
- Reintentos automáticos: deshabilitados.

Los tiempos de espera del cliente son decisiones técnicas del proyecto.

## 7. Manejo de errores

Las excepciones HTTP se representan mediante ApiException.

La infraestructura contempla errores de autenticación, permisos, validación, recursos inexistentes, conflictos, límites de solicitudes, errores del servidor y problemas de conectividad.

Ante HTTP 429, se interpreta Retry-After y reintentar_en, utilizando el mayor valor disponible. Si no existe un tiempo válido, se establece una espera de 60 segundos.

El bloqueo temporal se aplica a la instancia compartida del cliente.

## 8. Seguridad

- No almacenar credenciales directamente en el código fuente.
- No registrar matrículas, contraseñas ni tokens.
- No registrar cuerpos, encabezados, URLs ni parámetros de solicitudes.
- Restringir las solicitudes del cliente al origen y ruta base autorizados.
- Habilitar registros únicamente en modo de desarrollo.
- No realizar reintentos automáticos de emisión de facturas.

Durante API-001, el token se administra en memoria. Su persistencia segura y la gestión completa de sesiones quedan pendientes para las tareas de autenticación.

## 9. Pruebas automatizadas

Las pruebas locales utilizan un adaptador HTTP simulado para verificar autenticación, seguridad, manejo de errores, límites de solicitudes, integración con Riverpod y registros HTTP.

Para ejecutar las pruebas locales:

`flutter test --reporter expanded`

Para habilitar la prueba real, definir temporalmente la variable de entorno API_TEST_MATRICULA y ejecutar:

`flutter test test/core/network/api_live_test.dart --reporter expanded`

La prueba real permanece deshabilitada cuando dicha variable no está definida.

## 10. Evidencia de validación

Fecha: 5 de diciembre de 2026.

- Pruebas locales aprobadas: 15 de 15.
- Pruebas de conectividad real aprobadas: 1 de 1.
- Endpoint verificado: GET /catalogos/tasas_itbis.
- Código de respuesta: HTTP 200.
- Registros recibidos: 3.
- Emisión de facturas durante las pruebas: ninguna.

## 11. Limitaciones y próximos pasos

La conectividad real ha sido validada mediante autenticación por matrícula. Todavía no se ha validado un inicio de sesión real ni la emisión de facturas electrónicas.

La autenticación de usuarios, persistencia segura de sesiones e implementación de los módulos funcionales corresponden a las siguientes tareas del proyecto.