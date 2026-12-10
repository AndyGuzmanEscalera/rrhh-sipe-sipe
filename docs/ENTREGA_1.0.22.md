# Entrega RRHH GAM SIPE SIPE — 1.0.22+1

## Justificativos — intervalo fecha/hora

- UI **`InstitutionalDateTimeIntervalSection`**: jornada completa vs intervalo específico.
- Campos institucionales: fecha inicial/final, hora inicial/final (24 h, pickers existentes).
- Visualización unificada con **`formatInstitutionalInterval`** (America/La_Paz) en listado y formulario.
- Validación: `endsAt` posterior a `startsAt`.
- Backend: `starts_at` / `ends_at` vía `_moment` (p. ej. `2026-03-10T07:00` … `T09:00`) — test en repositorio.

## Selector de funcionarios

- **`EmployeeDirectoryService`** (singleton): catálogo compartido, carga deduplicada, `reset` al cerrar sesión / cambiar usuario.
- **`EmployeeDirectoryField`**: auto-`ensureLoaded`, filtrado 100 % local, extras para funcionarios inactivos en edición.
- Hojas de salida (admin): selector disponible desde cualquier acceso al diálogo; sin aviso por catálogo ausente.
- Asistencia: selector “Informe por funcionario” (navegación local).
- Justificativos: picker múltiple sin cambiar reglas de ámbito.

## Reutilización auditada

| Módulo | Estado |
|--------|--------|
| Hojas de salida | Integrado |
| Justificativos | Integrado |
| Asistencia (informe individual) | Integrado |
| Asignación de turnos (alta/edición funcionario) | Sin selector masivo en UI actual — pendiente si se agrega flujo bulk |
| Reportes (`ReportsPage`) | Placeholder — sin filtro por funcionario aún |

## Versión

| Campo | Valor |
|-------|--------|
| `pubspec.yaml` | `1.0.22+1` |
| UI visible | **1.0.22** — Valle Bytes Solutions |
| Backend runtime | `qa-6c619f7276b9` (sin cambios) |
| Alembic | `0012_rrhh_delivery_2_5` |

## Pruebas ejecutadas

- `flutter analyze lib`
- `flutter test` (suite completa)
- `packages/rrhh_repository` — `test/mark_justification_moment_test.dart`
- `node tool/build_web.mjs`

## Publicación (sin deploy auto)

```powershell
cd c:\Andy\proyectos\rrhh_sipe_sipe
git pull origin main
node tool/build_web.mjs
# Publicar contenido de build/web en Pages
```

Backend SERVITHOR (sin re-migrar si solo frontend):

```bash
# Runtime ya qa-6c619f7276b9 — sin cambios API
```