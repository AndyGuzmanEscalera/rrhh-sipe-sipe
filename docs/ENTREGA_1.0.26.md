# Entrega RRHH 1.0.26+1 — Detalle diario de asistencia

## Cambios

- Eliminado el checkbox «Mostrar días sin marcación»; el detalle muestra las jornadas que entrega el motor (API).
- Contador: «N jornadas evaluadas en el período» (alineado con `days_evaluated` del resumen).
- PDF individual (Flutter y export-worker): sin filtrar días solo por tener marcaciones.

## Backend requerido

La API debe incluir `filter_detail_days` y evaluar ausencias en jornadas cerradas con cobertura confirmada (`day_detail.py`, `evaluation.py`, `service.py`).

## Publicación

```powershell
cd c:\Andy\proyectos\rrhh_sipe_sipe
node tool/build_web.mjs
```

## SHA

| Componente | Rama | SHA |
|------------|------|-----|
| RRHH web | `main` | `a238a1aadbab71478342d14714590f277f22018a` |
| API | `develop` | `3ac6b692bfc7dedc97ef30454fe4d2c8739eed01` |

## Actualización (sin despliegue automático a producción)

**Frontend (SERVITHOR u otro host estático):** publicar `build/web` generado tras el SHA anterior.

**API (repo deploy):** en el clon de `rrhh_sipe_sipe_api_deploy`, actualizar `release.json` / imagen con SOURCE SHA `3ac6b69…`, luego el flujo habitual (`preflight.sh`, `validate_release.sh`, `deploy.sh`, `healthcheck.sh`) cuando corresponda en QA.