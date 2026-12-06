
# Arquitectura del Sistema de Facturación Electrónica

## 1. Objetivo

Establecer una arquitectura modular, mantenible y escalable
para el desarrollo de una aplicación móvil de facturación
electrónica integrada con la API del curso y el ambiente
de pruebas TesteCF de la DGII.

## 2. Tecnologías principales

- Flutter 3.47.9
- Dart 3.13.7
- Flutter Riverpod 3.5.0
- GoRouter 18.1.5
- Git y GitHub
- Trello
- Visual Studio Code

## 3. Patrón arquitectónico

El proyecto utiliza una arquitectura Feature-First con
separación de responsabilidades inspirada en Clean
Architecture.

Cada módulo funcional podrá organizarse en tres capas:

- Presentation: pantallas, widgets y gestión de estados.
- Domain: entidades, contratos y reglas de negocio.
- Data: modelos, repositorios y fuentes de datos.

Las capas se incorporarán según la complejidad de cada
módulo, evitando abstracciones innecesarias.

## 4. Organización del proyecto

- app/: configuración general, navegación y tema visual.
- core/: servicios transversales, configuración, errores,
  almacenamiento y comunicación HTTP.
- shared/: componentes y modelos reutilizables.
- features/: módulos funcionales de la aplicación.
- test/: pruebas automatizadas.
- docs/: documentación técnica del proyecto.

## 5. Módulos funcionales

- Autenticación.
- Dashboard.
- Clientes.
- Productos.
- Facturación electrónica.
- Perfil de usuario.
- Noticias.
- Videos.
- Foro.

## 6. Gestión de estados

Riverpod se utiliza para administrar estados, proveedores
e inyección de dependencias.

ProviderScope constituye el punto de entrada para los
proveedores de la aplicación.

## 7. Navegación

GoRouter centraliza las rutas de navegación.

Las rutas protegidas y las redirecciones asociadas a la
sesión se implementarán en el módulo de autenticación.

## 8. Convenciones de desarrollo

- Archivos y carpetas: snake_case.
- Clases: PascalCase.
- Variables y métodos: camelCase.
- Commits: Conventional Commits.
- Ramas: feature/codigo-descripcion.

## 9. Estrategia de Git

- main: versiones estables.
- develop: integración de funcionalidades.
- feature/*: desarrollo de tareas individuales.

Cada funcionalidad debe integrarse mediante un Pull
Request hacia develop, con revisión del otro integrante.

## 10. Seguridad

- No almacenar credenciales en el código fuente.
- No incluir tokens en los registros de ejecución.
- Utilizar almacenamiento seguro para la sesión.
- Excluir archivos temporales y sensibles mediante gitignore.
- Validar los datos antes de enviarlos a la API.

## 11. Control de calidad

Antes de integrar cualquier funcionalidad se deben ejecutar:

- dart format lib test
- flutter analyze
- flutter test

Los errores detectados deberán corregirse antes de aprobar
la integración.

## 12. Responsabilidades

Esteban:
- Arquitectura modular.
- Integración de servicios y API.
- Autenticación.
- Facturación electrónica.

Charleny:
- Sistema visual.
- Componentes reutilizables.
- Desarrollo de los módulos asignados.

Ambos integrantes realizarán revisiones cruzadas y pruebas
de integración.

## 13. Control de versiones del documento

Versión: 1.0
Fecha: 05/12/2026
Tarea: ARC-001
Estado: Pendiente de revisión cruzada.
