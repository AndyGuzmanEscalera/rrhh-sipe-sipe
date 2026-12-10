# Entrega integral RRHH GAM SIPE SIPE — 1.0.20+1

## Versiones y SHAs remotos

Actualizar esta tabla tras `git push` (los SHAs finales son los de `origin`).

| Repositorio | Rama | SHA | Notas |
|-------------|------|-----|--------|
| API (`rrhh-sipe-sipe-api`) | `develop` | `d088a7db507c45709ebbbd749da210691219abee` | Endpoint agregado Dashboard |
| Frontend (`rrhh-sipe-sipe`) | `main` | `232608d3d27943647fe61ab5c2d35cd245d4da41` | `pubspec.yaml` **1.0.20+1** |
| Deploy (`rrh-sipesipe-deploy`) | `main` | `58e8207850cddac24ae5060d166dd4027ca983c4` | **Release** `qa-d088a7db507c` |

**Head Alembic:** `0012_rrhh_delivery_2_5` (sin migración nueva; solo consultas agregadas).

**Release backend anterior en producción QA:** `qa-4381c1da8316`.

---

## Parte 1 — Selectores unificados de fecha y hora

### Componentes reutilizables (`lib/shared/widgets/pickers/`)

| Componente | Uso |
|------------|-----|
| `InstitutionalClock` (`lib/core/datetime/institutional_clock.dart`) | Zona `America/La_Paz`, semana desde lunes, atajos de periodo |
| `formatInstitutionalDate` / parse | DD/MM/AAAA visible; contratos API sin cambio |
| `showInstitutionalSingleDatePicker` | Fecha individual; popover en escritorio, diálogo compacto en móvil; Cancelar / Aplicar / limpiar |
| `showInstitutionalDateRangePicker` | Rango `DD/MM/AAAA — DD/MM/AAAA`; atajos configurables; días del intervalo; solo confirma con Aplicar |
| `showInstitutionalTimePicker` | HH:mm 24h; teclado y selector compacto |
| `InstitutionalDateField` / `InstitutionalDateRangeField` | Campos de formulario y filtros |

### Pantallas migradas (sin `showDatePicker` / `showDateRangePicker` / `showTimePicker` en `lib/`)

- Dashboard (periodo).
- Informe individual y rango compacto (`compact_date_range_picker` reexporta el picker común).
- Exportación masiva.
- Hojas de salida (formularios).
- Justificativos de marcación.
- Calendario institucional (formulario).
- Importación biométrica (sincronización manual).
- Sincronización de asistencia.
- Campos de horario (`schedule_time_field.dart`).

---

## Parte 2 — Dashboard RRHH

### Frontend

- `DashboardPage`: cabecera institucional, selector de periodo (mes actual por defecto), KPIs, gráficas (`fl_chart`), control administrativo, última sincronización biométrica, accesos rápidos con permisos.
- `DashboardCubit` + `GET /rrhh/dashboard/overview?date_from=&date_to=`.
- Modelo `DashboardOverview` en `packages/rrhh_repository`.

### Backend (`app/dashboard/`)

- **`GET /rrhh/dashboard/overview`**: estadísticas agregadas autenticadas.
- **`build_overview`**: padrón Correspondencia + turnos; conteos administrativos; última fila `Sync` (origen API); asistencia vía **`ReportService.report_range`** por funcionario con turno (mismo motor que el informe individual).
- **Caché en memoria** ~120 s por clave `(date_from, date_to)` para no repetir evaluación masiva en cada refresco del panel.
- **Sin** segundo motor, **sin** N+1 desde Flutter, **sin** Redis.

### Indicadores (fuente y criterio resumido)

| Indicador | Fuente |
|-----------|--------|
| Funcionarios activos / con y sin turno | Correspondencia + snapshot `active_shift` |
| Por tipo de contrato | Campos de contrato del padrón |
| Por turno | Catálogo de turnos + asignaciones actuales |
| Tendencia diaria | Agregación de estados de jornada del periodo (normal / con incidencias / ausencia confirmada); excluye futuras y `IN_PROGRESS` |
| Incidencias por tipo | Conteo de incidencias del motor (pueden repetir funcionario/día) |
| Hojas de salida por motivo | Registros vigentes en el periodo |
| Totales atraso / salida anticipada / horas extra | Acumulados oficiales del informe por rango |
| Hojas y justificativos vigentes, eventos calendario, exportaciones | Consultas agregadas en el servicio |
| Biométrico | Última sincronización registrada (no sondeo en vivo del reloj al abrir el panel) |

---

## Pruebas ejecutadas

- Frontend: `test/auth_navigation_test.dart`, `test/core/institutional_clock_test.dart` — **OK**.
- API: `tests/test_dashboard_range.py` — **3 passed** (entorno local develop).
- Build: `node tool/build_web.mjs` — **OK** (1.0.20+1).

## Pruebas omitidas / limitaciones

- Carga del Dashboard con padrón completo en PostgreSQL de prueba: **no ejecutada** (`RRHH_TEST_DATABASE_URL` no configurado aquí).
- Validación estadística contra informes individuales muestra: **pendiente smoke manual** en QA.
- Primera carga del overview con muchos funcionarios puede tardar (evaluación secuencial con caché corta); el panel muestra carga y permite reintentar.

---

## Archivos principales modificados

**Frontend:** `lib/shared/widgets/pickers/*`, `lib/core/datetime/*`, `lib/features/dashboard/**`, `packages/rrhh_repository/.../dashboard/*`, `packages/rrhh_api/.../attendance_api.dart`, módulos de asistencia, exportación, biométrico, justificativos, calendario.

**API:** `app/dashboard/service.py`, `app/dashboard/router.py`, `app/main.py`, `tests/test_dashboard_range.py`.

---

## Despliegue

### API (Debian) — solo si se publica release `qa-d088a7db507c`

```bash
cd /ruta/rrhh-api-deploy
git fetch && git checkout main && git pull
export SOURCE_SHA=$(python3 -c 'import json; print(json.load(open("release.json"))["source_sha"])')
export RELEASE_VERSION=$(python3 -c 'import json; print(json.load(open("release.json"))["release"])')
python3 scripts/operations.py backup --confirm-migrations   # sin migración nueva; respaldo recomendado
python3 scripts/operations.py preflight
python3 scripts/operations.py migrate --confirm-migrations    # debe reportar head 0012
python3 scripts/operations.py deploy
python3 scripts/operations.py healthcheck
docker compose ps
```

### Frontend (Cloudflare Pages / habitual)

```powershell
cd C:\Andy\proyectos\rrhh_sipe_sipe
git fetch; git checkout main; git pull
node tool/build_web.mjs
# Publicar build\web
```

### Preparar deploy (desarrollador, Windows)

```powershell
cd C:\dev\rrhh_sipe_sipe_api
git push origin develop
cd C:\dev\rrhh_sipe_sipe_api_deploy
git checkout main; git pull
python scripts\prepare_deploy.py --source C:\dev\rrhh_sipe_sipe_api --expected-source-sha d088a7db507c45709ebbbd749da210691219abee
git add -A; git commit -m "Release qa-d088a7db507c (dashboard overview, sin migracion)."
git push origin main
```

---

## Regresiones a vigilar (smoke)

CRUD funcionarios, turno inmediato, hojas de salida, justificativos, calendario por turno, informe individual, fotos, exportación masiva por contrato, PDF/ZIP, biométrico automático y manual, JWT.

Desarrollado por Valle Bytes Solutions (crédito existente; sin cambios en PDF).