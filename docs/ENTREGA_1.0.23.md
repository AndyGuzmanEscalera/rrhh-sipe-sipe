# Entrega RRHH GAM SIPE SIPE — 1.0.23+1

## Cambio respecto a 1.0.22

- **Asistencia:** se retira el selector «Informe por funcionario (selector local)». Permanece el listado con filtros, buscador de texto y apertura del informe al tocar una fila.
- **Hojas de salida** y **Justificativos:** sin cambios funcionales (dropdown con buscador local; intervalos institucionales en justificativos).

## Versión

| Campo | Valor |
|-------|--------|
| `pubspec.yaml` | `1.0.23+1` |
| UI visible | **1.0.23** — Valle Bytes Solutions |

## Publicación

```powershell
cd c:\Andy\proyectos\rrhh_sipe_sipe
git pull origin main
node tool/build_web.mjs
# Publicar build/web
```