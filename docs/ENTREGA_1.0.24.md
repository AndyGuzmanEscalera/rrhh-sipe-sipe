# RRHH 1.0.24+1 — Listados administrativos

Versión pública **1.0.24**. El crédito **Desarrollado por Valle Bytes Solutions** se conserva. La entrega utiliza el backend existente.

## Matriz de cobertura

| Pantalla | Búsqueda, filtros y alcance | Recarga |
| --- | --- | --- |
| Asistencia | Catálogo autorizado paginado, nombre, CI, cargo, unidad, estado, contrato y turno combinados en memoria | Junto al buscador |
| Funcionarios | Catálogo autorizado paginado, nombre, CI, estado, contrato, unidad y turno. Paginación local | Junto al buscador |
| Hojas de salida | Todas las páginas del periodo seleccionado. Nombre, CI, motivo, descripción y anuladas en memoria | Junto al buscador. CRUD que no devuelve la fila actualizada vuelve a cargar el periodo |
| Justificativos | Todas las páginas del periodo seleccionado. Motivo, ámbito, destinatarios disponibles en el catálogo y estado en memoria | Junto al buscador. Aplica la fila devuelta por CRUD |
| Turnos | Nombre y descripción en memoria | Junto al buscador. Cambio de turno conserva sus reglas |
| Calendario institucional | Jornadas del periodo seleccionado. Motivo, tipo, fecha y estado en memoria | Junto al buscador. Aplica la fila devuelta por CRUD |
| Historial de exportaciones | Metadatos del periodo de solicitud, con mes actual por defecto, y trabajos activos encontrados. Búsqueda por periodo solicitado, contrato y estado. El filtro de estado es local | Junto al buscador. El polling consulta el estado por identificador |
| Historial biométrico | Todos los lotes del periodo seleccionado. Búsqueda por archivo, origen, fecha y estado | Junto al buscador. Se detiene la lectura de páginas al alcanzar el límite cronológico |
| Lote biométrico RAW | Evidencia paginada por servidor dentro del lote. El detalle puede contener todas las marcas de una importación masiva | Barra de acciones, sobre la página visible |
| Dispositivos | Selector de dispositivos disponibles en el formulario de importación | A la derecha del selector |
| Selectores de funcionarios | Catálogo de sesión autorizado, nombre, apellidos y CI en memoria | En el desplegable. La sesión invalida incluso las respuestas de una carga anterior |
| Tipos de contrato y unidades | Opciones de Formularios y Funcionarios, sin una pantalla de listado independiente en el menú actual | Los filtros se actualizan con la recarga del directorio |
| Parámetros institucionales | Formulario de parámetros y consulta asociada. Las tablas generadas dependen del periodo y del funcionario | Conserva la operación de consulta |
| Dashboard | Indicadores y resúmenes del mes institucional | Conserva su actualización de indicadores |
| Reporte individual, vista previa TXT y auditorías | Datos de un reporte, archivo seleccionado o registro. Se obtienen al ejecutar la consulta o abrir el detalle | Conservan la operación de origen |
| Reportes y Configuración | Pantallas de marcador de posición en el menú actual | Sin catálogo que actualizar |

## Consultas y componentes

`SearchableListToolbar`, `ListRefreshButton` y `matchesListSearch` comparten la interacción de recarga, limpieza, contador y normalización. En Hojas de salida desaparecen la búsqueda de servidor al pulsar Enter, la consulta por página visible y la consulta al alternar anuladas. Justificativos y Calendario alternan activos en memoria. El historial biométrico consulta páginas para armar el periodo, y la búsqueda opera sobre esos lotes. Los historiales sin parámetro de fecha en el endpoint recorren metadatos ordenados hasta el inicio del periodo. Cargar un periodo lejano puede requerir recorrer metadatos más recientes. La consulta del trabajador de exportaciones continúa mientras hay trabajos activos visibles.

## Publicación manual

```powershell
cd C:\Andy\proyectos\rrhh_sipe_sipe
git pull --ff-only origin main
node tool/build_web.mjs
npx wrangler pages deploy build/web --project-name=rrhh-sipe-sipe --branch=main
```
