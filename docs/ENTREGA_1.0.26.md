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

Desplegar frontend estático y actualizar imagen API según SHA documentados en el commit de entrega (sin despliegue automático a producción).