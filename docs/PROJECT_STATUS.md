# Estado del proyecto — FACTURACION-ITLA

Última actualización: 6 de diciembre de 2026.

## Tarea actual

**AUTH-002 — Persistir sesión y cerrar sesión** (Esteban). En Trello figura En revisión.

- Rama: `feature/auth-002-session-management` (base `develop`, `547b9a5`). Cambios sin commit.
- Implementación y correcciones de seguridad (SEC-001 a SEC-005): terminadas.
- QA local: `flutter analyze` sin observaciones; `flutter test` con 118 aprobadas y 2 omitidas (pruebas reales).
- Prueba real contra la API: **pendiente de ejecución** con las variables de entorno de Esteban (`AUTH_TEST_REGISTER=0`).
- Próximo paso: Esteban revisa, hace el commit y abre el PR hacia **`develop`**. Charleny revisa el PR, como pide la tarjeta.

## Estado del tablero (consulta del 6 de diciembre de 2026)

| Lista | Tarjetas |
|---|---|
| Completado | REQ-001, DEV-001, DEV-002, GIT-001, ADM-001, ARC-001, API-001, AUTH-001 |
| En revisión | AUTH-002 (Esteban) |
| En pruebas | UI-001 (Charleny) |
| En progreso (Charleny) | CLI-001, PRO-001, HIS-001, HIS-002, HIS-003, PER-001, ADJ-001, COM-001, COM-003 |
| Por hacer | DEV-003 (Ambos), AUTH-003, COM-002, FAC-001, FAC-002, FAC-003, DASH-001 (Esteban), UI-002 (Ambos) |
| Backlog | QA-001, ENT-001, ENT-003, EXT-001 (Ambos), REL-001 (Esteban), ENT-002 (Charleny) |

## Siguientes actividades (en orden)

1. **Publicar AUTH-002** (Esteban): commit, push, PR hacia `develop` y merge.
2. **Descargar los cambios de Charleny** (Esteban): sincronizar y preparar la rama de integración.
3. **Integración de UI-001** (Claude): revisión, conexión de `AuthSessionScope` y `AuthRouteGuard`, logout y estados. Ver `docs/SESSION_MANAGEMENT.md` §14.
4. **Publicar la integración** (Esteban).
5. **DEV-003 — primera APK** (Claude y Esteban): dispositivo real, persistencia física de la sesión, logout, reinicio y segundo plano.
6. **AUTH-003**, COM-002, FAC-001…: según prioridades y dependencias.

## Dependencias y bloqueos

- La integración visual de AUTH-002 depende de UI-001.
- DEV-003 depende de ARC-001 y UI-001.
- FAC-001 depende de CLI-001 y PRO-001 (Charleny).

## Limitaciones conocidas

- La persistencia física en el Android Keystore aún no se ha probado (DEV-003).
- `flutter build apk --debug` compila correctamente, pero la APK no se ha instalado ni probado.
