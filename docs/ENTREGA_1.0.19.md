# Entrega integral RRHH GAM SIPE SIPE — 1.0.19+1

## Versiones y SHAs remotos

| Repositorio | Rama | SHA | Notas |
|-------------|------|-----|--------|
| API (`rrhh-sipe-sipe-api`) | `develop` | `4381c1da83160a9ad75c6d1266f3a10fa166f2b0` | Fases 2–5 backend |
| Frontend (`rrhh-sipe-sipe`) | `main` | `8358037e6154475b41e122a8281be6ce24dc70e4` | `pubspec.yaml` **1.0.19+1** |
| Deploy (`rrh-sipesipe-deploy`) | `main` | `a34d4a9bc2ec55f6cbb4a6d4fdb80dfd6eb0ca35` | **Release** `qa-4381c1da8316` |

## Migración Alembic

- **`0012_rrhh_delivery_2_5`** (head único): `attendance_special_schedule_shifts`, `attendance_mark_justifications`, `attendance_mark_justification_employees`, `attendance_mark_justification_audits`, `attendance_bulk_export_jobs`; elimina índice único por fecha del calendario institucional para permitir alcance por turnos.

## Funcionalidades completadas

1. **Fase 1 (conservada):** turno inmediato, sin vigencias desde mañana, sin asignación masiva en UI.
2. **Fase 2 — Hojas de salida:** menú independiente, listado paginado, CRUD/anulación; formulario con buscador de funcionario; retirados botones del informe individual.
3. **Fase 3 — Justificativos:** CRUD con alcance (todos / turnos / funcionarios), destinatarios congelados, integración al motor (solo marcaciones esperadas faltantes en el intervalo).
4. **Fase 4 — Calendario por turno:** multi-selección de turnos; regla vacío = todos; evaluación según turno actual.
5. **Fase 5 — Exportación masiva:** preview, trabajo persistente, worker `app.exports.worker`, ZIP por contrato, PDF servidor alineado al informe individual.

## Pruebas ejecutadas

- API: `test_mark_justification_eval`, `test_exit_authorizations`, `test_export_enqueue` (parcial), `test_enqueue_rejects_invalid_range` — **OK sin DB**.
- Deploy: `tests/test_operations.py` — **14 passed, 1 skipped**.
- Frontend: `attendance_pdf_test`, `auth_navigation_test` — **OK**.
- Build web: `node tool/build_web.mjs` — **OK** (1.0.19 · `8358037e`).

## Pruebas omitidas / limitaciones

- Integración PostgreSQL (`RRHH_TEST_DATABASE_URL` con base `rrhh_api_test_*` en loopback): **no disponible** en este entorno → no ejecutados `test_shift_assignment_immediate` (DB), `test_special_schedule_shift_filter`, `test_preview_requires_employees_or_directory`.
- Equivalencia PDF masivo vs individual en producción: requiere smoke manual tras despliegue.

## Despliegue Debian (API)

```bash
cd /ruta/rrhh-api-deploy
git fetch && git checkout main && git pull
export SOURCE_SHA=$(python3 -c 'import json; print(json.load(open("release.json"))["source_sha"])')
export RELEASE_VERSION=$(python3 -c 'import json; print(json.load(open("release.json"))["release"])')
# Respaldo DB antes de migrar
python3 scripts/operations.py backup --confirm-migrations
python3 scripts/operations.py preflight
python3 scripts/operations.py migrate --confirm-migrations
python3 scripts/operations.py deploy
python3 scripts/operations.py healthcheck
docker compose ps   # api, worker, export-worker, postgres
```

Variables relevantes: `EXPORT_STORAGE_DIR=/data/exports` (volumen `rrhh_export_data` en compose).

## Cloudflare Pages (frontend)

```bash
cd /ruta/rrhh_sipe_sipe
git fetch && git checkout main && git pull
node tool/build_web.mjs
# Publicar contenido de build/web al proyecto Pages existente (wrangler o panel)
```

## Manuales (incorporación posterior)

- **Usuario:** Hojas de salida, justificativos de marcación, exportación masiva (filtros, preview, descarga ZIP); calendario institucional por turnos.
- **Administrador:** un solo export activo por usuario; funcionarios sin turno se omiten con incidencia en el resumen.
- **Mantenimiento:** worker biométrico sin cambios de rol; nuevo worker `python -m app.exports.worker`; head Alembic `0012_rrhh_delivery_2_5`.