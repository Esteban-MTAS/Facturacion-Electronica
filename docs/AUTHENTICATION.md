# AUTH-001 — Módulo de autenticación

## 1. Información general

- Responsable: Esteban.
- Rama: `feature/auth-001-register-login`.
- Dependencia técnica: API-001.
- Fecha de validación: 5 de diciembre de 2026.
- Estado: lógica de autenticación implementada y validada.

## 2. Objetivo

Implementar el registro e inicio de sesión de usuarios mediante la API del proyecto de facturación electrónica, utilizando una arquitectura modular, validaciones de datos y administración del estado con Riverpod.

## 3. Arquitectura

El módulo utiliza la arquitectura Feature-First y se encuentra organizado en las siguientes capas:

- **Domain:** entidades y contrato del repositorio.
- **Data:** modelos, servicio remoto e implementación del repositorio.
- **Application:** controlador, estados, validadores y proveedores Riverpod.
- **Presentation:** integración visual pendiente.

## 4. Endpoints validados

| Método | Endpoint | Autorización | Resultado |
|---|---|---|---|
| POST | /usuarios | Matrícula | HTTP 201 |
| POST | /auth/login | Matrícula | HTTP 200 |
| GET | /auth/me | Token de sesión | HTTP 200 |
| POST | /auth/logout | Token de sesión | HTTP 200 |

## 5. Funcionalidades implementadas

- Registro de usuarios.
- Inicio de sesión.
- Validación de correo electrónico.
- Validación de nombre y apellido.
- Validación y confirmación de contraseña.
- Administración del estado de autenticación.
- Almacenamiento temporal del token en memoria.
- Detección de sesiones expiradas al recibirlas.
- Identificación del cambio obligatorio de contraseña.
- Prevención de solicitudes simultáneas desde el controlador.
- Manejo de errores HTTP y límites de solicitudes.

## 6. Seguridad

Las credenciales de las pruebas reales se proporcionan mediante variables de entorno. No se incluyen matrículas reales, contraseñas ni tokens en el código fuente.

Los registros HTTP contienen únicamente información operativa y códigos de respuesta, sin exponer datos sensibles.

## 7. Resultados de QA

| Grupo de pruebas | Aprobadas |
|---|---:|
| Infraestructura HTTP | 14 |
| Inicio de la aplicación | 1 |
| Modelos de autenticación | 7 |
| Servicio remoto y repositorio | 8 |
| Validadores | 6 |
| Controlador de autenticación | 10 |
| Total de pruebas locales | 46 |

Análisis estático: cero observaciones.

La prueba de integración real confirmó el registro de un usuario, el inicio de sesión, la recepción del token, la consulta del usuario autenticado y el cierre de la sesión de prueba.

## 8. Diagnóstico de autorización

Se verificó que una matrícula no autorizada genera HTTP 401, mientras que una matrícula válida permite consumir correctamente la API.

## 9. Pruebas reales

Archivo: `test/features/auth/data/auth_live_test.dart`.

Variables de entorno:

- AUTH_TEST_ENABLED
- AUTH_TEST_REGISTER
- AUTH_TEST_MATRICULA
- AUTH_TEST_EMAIL
- AUTH_TEST_PASSWORD

Las pruebas reales permanecen deshabilitadas por defecto para evitar operaciones involuntarias contra el servidor.

## 10. Actividades pendientes

Estado original al cerrar AUTH-001 (se conserva como registro histórico):

- Integración con las interfaces gráficas.
- Persistencia segura del token.
- Restauración y expiración automática de sesiones.
- Implementación funcional del cierre de sesión.
- Cambio y recuperación de contraseña.
- Protección de rutas autenticadas.
- Revisión por el otro integrante del equipo.

Actualización tras AUTH-002 (rama `feature/auth-002-session-management`):

| Actividad | Estado | Detalle |
|---|---|---|
| Persistencia segura del token | Implementada | `AuthLocalDataSource` sobre Flutter Secure Storage. |
| Restauración y expiración | Implementada | `restoreSession()`, temporizador y comprobación al volver del segundo plano. |
| Cierre de sesión | Implementado | `logout()` con revocación remota y marca de cierre pendiente. |
| Protección de rutas | Implementada | `AuthRouteGuard` conectado a GoRouter (DEV-003, `docs/UI_INTEGRATION.md`). |
| Integración con las interfaces gráficas | Implementada | Pantallas de UI-001 conectadas en DEV-003; ver `docs/UI_INTEGRATION.md`. |
| Cambio y recuperación de contraseña | Implementado (AUTH-003) | Recuperación con clave temporal, cambio obligatorio y voluntario; ver `docs/PASSWORD_MANAGEMENT.md`. Prueba real aprobada. |
| Revisión por el otro integrante | Pendiente | Requerida por la tarjeta de Trello. |

Detalle técnico completo: `docs/SESSION_MANAGEMENT.md`.

## 11. Conclusión

La lógica interna de autenticación ha sido implementada y validada satisfactoriamente mediante pruebas automatizadas y operaciones reales contra la API del curso.

La integración visual y la gestión completa del ciclo de vida de las sesiones permanecen pendientes.

**Actualización AUTH-002:** la gestión del ciclo de vida de las sesiones quedó implementada y probada a nivel lógico; ver `docs/SESSION_MANAGEMENT.md`. La integración visual con UI-001 se completó en DEV-003 (`docs/UI_INTEGRATION.md`).

**Actualización AUTH-003:** la recuperación y el cambio de contraseña quedaron implementados y probados con la API simulada y con la API real; ver `docs/PASSWORD_MANAGEMENT.md`.