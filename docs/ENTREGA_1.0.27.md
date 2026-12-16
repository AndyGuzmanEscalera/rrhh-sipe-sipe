# RRHH 1.0.27+1 — Días no laborables en detalle diario

## Cambio

- El motor resuelve obligación de asistencia por **`working_weekdays` del turno** y **calendario por funcionario**; ya no replica el horario en sábados/domingos sin configuración.
- Detalle, dashboard, PDF y ZIP consumen el mismo `filter_detail_days` del API.
- UI de turnos: selector de días laborables (ISO 1–7).

## Backend requerido

Tras desplegar la API 1.0.27, ejecutar en PostgreSQL si los turnos existentes no tienen patrón:

`scripts/sql/backfill_working_weekdays.sql` (en el repo API).

## SHA

| Componente | SHA |
|------------|-----|
| Frontend `main` | `bfffba54cc9e5bd687a668b992c5680879ae8d14` |
| API `develop` | `ce75c3595a29c0b668251e821c87c85241358442` |
| Deploy `main` | `e4da761dbecafeff5a5312b31ce92b9113d1d7c1` (`qa-ce75c3595a29`) |

## Publicación

```powershell
cd c:\Andy\proyectos\rrhh_sipe_sipe
flutter test
node tool/build_web.mjs
```