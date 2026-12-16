# Matriz de aceptación — RRHH 1.0.26 (cierre diciembre 2026)

**Fecha de corte documental:** 2026-12-16. **Sin despliegue automático a producción.**

Leyenda: **APROBADO** | **PENDIENTE** (requiere UAT en QA/SERVITHOR) | **BLOQUEADO** (dependencia externa o sin evidencia en este entorno)

## Resumen ejecutivo

| Criterio global | Estado |
|-----------------|--------|
| Motor único API en UI/PDF/ZIP | **APROBADO** (código); **PENDIENTE** validación con API 1.0.26 desplegada en QA |
| ATTENDANCE_ORDERED_MARKS en producción | **PENDIENTE** — plantilla deploy `true`; activación tras UAT firmada |
| Cierre ~250 funcionarios diciembre | **PENDIENTE** — script `closure_algorithm_diff.py` + export JSON en QA |
| Go-live RH diciembre 2026 | **PENDIENTE** hasta filas críticas en verde |

## 1. Motor de asistencia

| Ítem | Estado | Evidencia |
|------|--------|-----------|
| ATTENDANCE_ORDERED_MARKS implementado | APROBADO | `evaluation.select_ordered_marks`, `service.ordered_marks` |
| Activación producción documentada | APROBADO | `docs/PRODUCCION_1.0.26.md`, deploy `.env.example` |
| Marcaciones ambiguas / proximidad | APROBADO | `tests/test_engine.py` (ordered), `docs/SELECCION_MARCACIONES_1.0.25.md` |
| Salidas tardías | APROBADO | Tests ordered + servicio límites jornada |
| RAW y adicionales conservados | APROBADO | Motor v2 documentado |
| Revisiones manuales | APROBADO | `MarkReview`, flujo 1.0.25 |
| Sin IA / sin horarios fijos | APROBADO | Revisión de código |

## 2. Hojas de salida

| Ítem | Estado | Evidencia |
|------|--------|-----------|
| Papeleta 08:00–11:30, retorno 11:13 → 0 atraso | APROBADO | `test_meeting_return_2026_12_07` |
| Retorno al cierre / posterior autorización | APROBADO | Parametrización mismo test |
| Mañana/tarde, descanso, múltiples papeletas | APROBADO | `test_exit_authorization_overlay` |
| Papeletas anuladas | APROBADO | `test_inactive_exit_authorization_does_not_affect_calculation` |
| Hotfix qa-2146297 (develop `2146297`) | APROBADO | En historial develop anterior a 1.0.26 |
| Combinación justificativos / jornadas especiales | PENDIENTE | Tests unitarios parciales; UAT integrado en QA |

## 3. Días laborables y ausencias

| Ítem | Estado | Evidencia |
|------|--------|-----------|
| Sin checkbox «Mostrar días sin marcación» | APROBADO | Frontend 1.0.26+1 |
| Días laborables sin marcas | APROBADO | `day_detail.py` + API `filter_detail_days` |
| Ausencias / futuros / en curso / cobertura | APROBADO | `tests/test_day_detail.py`, `evaluation.py` |
| Contador jornadas evaluadas | APROBADO | UI + `days_evaluated` |

## 4. Justificativos y calendario institucional

| Ítem | Estado | Evidencia |
|------|--------|-----------|
| Jornada completa / intervalos / colectivos | PENDIENTE | `test_mark_justification_eval.py`; UAT calendario |
| Jornadas especiales y feriados | PENDIENTE | `test_special_schedules.py` (requiere `DATABASE_URL`) |
| Sin marcas ficticias | APROBADO | Política motor |

## 5. Evidencias biométricas

| Ítem | Estado | Evidencia |
|------|--------|-----------|
| Activación/desactivación marcas y jornada | PENDIENTE | `test_record_activations` / UI; UAT QA |
| RAW preservado | APROBADO | Servicio no muta RAW |

## 6. Reportes y exportación masiva

| Ítem | Estado | Evidencia |
|------|--------|-----------|
| PDF individual ≈ masivo (Dart worker) | APROBADO | Misma plantilla `attendance_pdf.dart` |
| Sin columnas salida anticipada / extra / #marcas | APROBADO | Cabeceras PDF: Fecha, entradas/salidas, Atraso, Estado, Obs. |
| Total atraso conservado | APROBADO | Resumen PDF |
| Días laborables en PDF | APROBADO | Sin filtro por marcas (1.0.26) |
| ZIP / nombres completos / español | PENDIENTE | UAT export-worker Linux Docker |
| Historial / background / auth | PENDIENTE | UAT QA con jobs reales |

## 7. Frontend (módulos)

| Módulo | Estado | Notas |
|--------|--------|-------|
| Dashboard | PENDIENTE | Smoke UAT mes actual |
| Importación biométrica | PENDIENTE | |
| Asistencia | APROBADO | Detalle 1.0.26, directorio funcionarios |
| Funcionarios / Turnos / Calendario | PENDIENTE | Revisión visual UAT |
| Hojas de salida / Justificativos | APROBADO | Hotfix selector local |
| Evidencias / Exportación masiva | PENDIENTE | |
| Versión pública + Valle Bytes | APROBADO | `build_info.dart` |

## 8. Validación cierre diciembre (~250)

| Ítem | Estado |
|------|--------|
| Comparación algoritmo legacy vs ordered | PENDIENTE |
| Datos reales diciembre en QA | PENDIENTE |
| Sin tocar producción | APROBADO (procedimiento) |

## 9. Consistencia integral

| Ítem | Estado |
|------|--------|
| Misma API para dashboard/informe/PDF/ZIP | APROBADO (diseño) |
| Invalidación al cambiar novedades | PENDIENTE | Sin caché de evaluación en API; reconsulta tras guardar |

## 10. Pruebas

| Suite | Resultado este entorno |
|-------|-------------------------|
| Flutter `flutter test` | **137 passed** (1.0.26+1) |
| API motor + hojas + día detalle | **109 passed** (subconjunto sin DB) |
| API integración PostgreSQL | **BLOQUEADO** | 161 errores setup: `DATABASE_URL` vacío |
| `test_delegated_session` permisos facade | **APROBADO** | Corregido |
| PDF render Linux Docker | **PENDIENTE** | Ejecutar `validate_release.sh` en SERVITHOR |

**Nota sobre «13 fallos»:** con DB sin configurar aparecen cientos de errores de setup; el único fallo funcional local reproducido era `test_delegated_session` (expectativa desactualizada). El resto exige `DATABASE_URL` o Docker QA.

## 11. SHAs y comandos

| Artefacto | Rama | SHA |
|-----------|------|-----|
| Frontend | `main` | `9ad8660987e48228cac6d8fb15c9937baf58f9f2` (app 1.0.26+1 `a238a1a`) |
| API | `develop` | `570f811f59f664eda1f0db1d8233daed21287d4a` |
| Deploy | `main` | `da52d4813791518ef210aaf55d8c4a2dddcba085` (`qa-570f811f59f6`) |

### Cloudflare Pages (frontend)

```bash
cd rrhh_sipe_sipe
git fetch origin main && git checkout main && git pull
flutter test
node tool/build_web.mjs
# Subir build/web al proyecto Pages (rama production o comando wrangler/pages del entorno)
```

### SERVITHOR (API)

```bash
cd rrhh_sipe_sipe_api_deploy
git fetch origin main && git pull
# Actualizar .env: ATTENDANCE_ORDERED_MARKS=true (tras UAT)
python3 scripts/prepare_deploy.py --source /ruta/a/rrhh-sipe-sipe-api --sha <SOURCE_SHA_40>
bash scripts/preflight.sh
bash scripts/validate_release.sh
bash scripts/deploy.sh
bash scripts/healthcheck.sh
```

**Alembic:** `0013_export_format` (sin cambio salvo decisión explícita).

---

Responsable de declarar **APROBADO** para go-live: Recursos Humanos tras UAT de secciones 2, 4, 5, 6, 8 y 10 en QA.