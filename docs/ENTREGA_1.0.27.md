# RRHH 1.0.27+1 — Días no laborables en detalle diario

## Cambio

- El motor resuelve obligación de asistencia por **`working_weekdays` del turno** y **calendario por funcionario**; ya no replica el horario en sábados/domingos sin configuración.
- Detalle, dashboard, PDF y ZIP consumen el mismo `filter_detail_days` del API.
- UI de turnos: selector de días laborables (ISO 1–7).

## Backend requerido

Tras desplegar la API 1.0.27, ejecutar en PostgreSQL si los turnos existentes no tienen patrón:

`scripts/sql/backfill_working_weekdays.sql` (en el repo API).

## Publicación

```powershell
cd c:\Andy\proyectos\rrhh_sipe_sipe
flutter test
node tool/build_web.mjs
```