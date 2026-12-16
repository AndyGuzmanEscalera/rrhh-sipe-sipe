# RRHH 1.0.27+1 — Días no laborables + papeletas P0

## Cambios

### P0 papeletas / atrasos (07/12/2026)

- **Causa:** en `apply_exit_authorizations(authorization_aware=True)` se sumaban atrasos de eventos cubiertos por la papeleta y las incidencias `LATE` no se filtraban → p. ej. **218 min** y OBSERVACIÓN con comisión 08:00–11:30.
- **Fix (API):** recálculo de `late_seconds` e incidencias alineado al retorno autorizado (ancla fin de papeleta). Ver `docs/P0_PAPELETA_ATRASO_2026-12-07.md` en el repo API.
- **Recálculo:** no toca RAW; al desplegar API 1.0.27 se refresca al consultar informe/PDF/ZIP.

### Días no laborables en detalle diario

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