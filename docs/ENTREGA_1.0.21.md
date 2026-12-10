# Entrega visual RRHH GAM SIPE SIPE — 1.0.21+1

## Versiones

| Componente | Valor |
|------------|--------|
| Frontend visible | **Versión 1.0.21** |
| Frontend `pubspec` | `1.0.21+1` |
| Frontend SHA | `9fdbea399186d1f414b627237d2b4c0c2e3ecc33` |
| Backend release | `qa-6c619f7276b9` (sin cambio de runtime) |
| Deploy SHA | `e15bb8bda5c93f32157fdb82224600a41be54b65` |
| Alembic | `0012_rrhh_delivery_2_5` |

## Fase 1 — Deployment

**Causa:** `clean()` aplicaba `.strip()` al porcelain completo, convirtiendo ` M release.json` en `M release.json` y fallando la comparación exacta tras `validate_release.sh`.

**Corrección:** `parse_git_porcelain()` + única modificación permitida en `release.json` validado.

**Pruebas:** `tests/test_operations.py` — 21 passed.

## Fase 2–6 — Frontend producción

- `BuildCredit`: solo **Versión 1.0.21** y **Desarrollado por Valle Bytes Solutions** (sin SHA, fecha de build ni `+1` en UI).
- `version.json` / `RRHH_BUILD_ID`: conservados para caché y detección de actualización.
- Login: textos institucionales, botón «Iniciar sesión».
- Exportación masiva: etiquetas de estado en español.

## Pruebas ejecutadas

- `flutter test test/core/build_info_test.dart test/auth_navigation_test.dart` — OK
- `flutter analyze` — sin errores nuevos introducidos (avisos preexistentes)
- `node tool/build_web.mjs` — ver salida de compilación en commit

## SERVITHOR (sin migración)

```bash
cd /ruta/rrh-sipesipe-deploy
git fetch origin main && git merge --ff-only origin/main
# Deploy e15bb8b… si solo se actualiza el procedimiento y el runtime sigue en qa-6c619f7276b9:
bash scripts/validate_release.sh
bash scripts/deploy.sh
bash scripts/healthcheck.sh
```

## Cloudflare Pages

```powershell
cd C:\Andy\proyectos\rrhh_sipe_sipe
git pull origin main
node tool/build_web.mjs
# Publicar build\web al proyecto Pages existente
```

Crédito Valle Bytes Solutions solo en UI web (login/sidebar); no en PDF municipales.