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

- Recálculo de `late_seconds` con **ancla** al fin de autorización + tolerancias (`exit_authorization_eval.py`); no suma atrasos contra 08:00 ni 188+30 (218).
- `ATTENDANCE_ORDERED_MARKS=true` por defecto en API (contingencia: `false`).
- SERVITHOR: `docs/SERVITHOR_RELEASE_1.0.27.md` (repo API).
- Justificativo biométrico jornada completa: `docs/P0_JUSTIFICATIVO_JORNADA_COMPLETA.md` (ausencia 480→0, Todo Santos).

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
| Frontend `main` | `0ddec5b` (1.0.27+1, sin cambio binario P0) |
| API `develop` | `5a9a6fefc2d4edf7c27b04cd019d502cb36005d5` |
| Deploy `main` | `e85a6af…` → `qa-5a9a6fefc2d4` |

## Publicación

```powershell
cd c:\Andy\proyectos\rrhh_sipe_sipe
flutter test
node tool/build_web.mjs
```

**No desplegar automáticamente.** En servidor, cuando RH apruebe: `preflight.sh`, `validate_release.sh`, `deploy.sh`.