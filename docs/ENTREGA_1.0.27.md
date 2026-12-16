# RRHH 1.0.27+1 — Presentación lun–vie + papeletas P0

## Cambios

### Fines de semana (solo presentación)

- **No** se modifica el motor de asistencia, turnos, horarios ni registros históricos.
- **No** ejecutar `backfill_working_weekdays.sql`.
- `filter_detail_days` / `include_day_in_detail` (`day_detail.py`) excluyen **sábado y domingo** de:
  - resumen y detalle del informe individual,
  - PDF individual,
  - exportación masiva PDF y ZIP,
  - agregados del dashboard (vía mismo `ReportService`).
- Se listan **todos los lunes a viernes ya transcurridos** del período, con o sin marcaciones; **sin fechas futuras**.
- Las marcaciones **RAW** siguen disponibles en **Evidencias** (incluidos fines de semana).

### P0 papeletas / atrasos (07/12/2026)

- Fix en `apply_exit_authorizations(authorization_aware=True)`. Detalle: `docs/P0_PAPELETA_ATRASO_2026-12-07.md` (repo API).
- Recálculo al consultar informe; no altera RAW.

## Pruebas

```powershell
cd c:\dev\rrhh_sipe_sipe_api
python -m pytest tests/test_day_detail.py tests/test_weekend_presentation.py tests/test_exit_authorizations.py -q

cd c:\Andy\proyectos\rrhh_sipe_sipe
flutter test
```

## SHA

| Componente | SHA |
|------------|-----|
| Frontend `main` | `0b66974c29a98fdfbd8124daa304c2ed189f3992` |
| API `develop` | `4276f249d4fe2abe830f47cef081cefe68f49b34` |
| Deploy `main` | `ff660ff518d25e375a9e61bc1075fce0158be89e` (`qa-4276f249d4fe`) |

## Publicación

```powershell
cd c:\Andy\proyectos\rrhh_sipe_sipe
flutter test
node tool/build_web.mjs
```

**No desplegar automáticamente.** En servidor, cuando RH apruebe: `preflight.sh`, `validate_release.sh`, `deploy.sh`.