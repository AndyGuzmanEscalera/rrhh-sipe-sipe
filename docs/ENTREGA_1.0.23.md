# RRHH GAM Sipe Sipe 1.0.23+1

Versión visible **1.0.23**. Crédito institucional de la aplicación **Desarrollado por Valle Bytes Solutions**.

| Repositorio | Rama | Referencia |
| --- | --- | --- |
| Frontend | `main` | Commit que contiene esta entrega |
| Backend | `develop` | `031e157f246071b8bc95dc729533ea799f71c08f` |
| Deployment | `main` | `e88a805ac42d3ac82c457971dadaaab14382d1e3` |
| Release backend | | `qa-031e157f2460`, estado `prepared` |

## Diagnóstico y correcciones

| Observación | Hallazgo y cambio |
| --- | --- |
| Dashboard | RRHH enviaba `page_size=200` a Correspondencia, cuyo límite es 100. El 422 se convertía en 503. El servicio usa páginas de 100 y proporciona a la evaluación los funcionarios ya recuperados, evitando una consulta de identidad por funcionario. La API y el panel usan el mes institucional en America/La_Paz. La evaluación se limita al día institucional actual. |
| Asistencia | El listado ya precargaba y filtraba localmente. Usa el directorio enriquecido para combinar contrato, unidad, estado y turno vigente. El encabezado del reporte permanece visible y la flecha vuelve a la lista, conservando su estado. La información de turno y sus segmentos siguen en el reporte. |
| Funcionarios | El cubit enviaba búsquedas al servidor tras un debounce y paginaba remotamente. Ahora precarga todas las páginas autorizadas, incluidos los inactivos, y filtra y pagina en memoria. Los filtros se acomodan en escritorio y en pantallas estrechas. Hay actualización manual, recarga después de editar y separación antes de Unidad. |
| Calendario institucional | Los colores de selección y el contraste se corrigen en el tema compartido. |
| Hojas de salida | El selector anterior era un campo de autocompletado. El desplegable abre el catálogo de sesión desde el primer clic, permite buscar y muestra nombre, CI y cargo. El listado usa búsqueda de servidor sobre todas las páginas para evitar descargar el histórico. La búsqueda incluye el motivo y la descripción, y tiene un control de actualización propio. La previsualización de hora ahora observa el mismo valor que confirma el diálogo. |
| Justificación de marcaciones | La estimación usa el catálogo autorizado y cuenta IDs únicos. El listado muestra el recuento registrado en la auditoría al guardar, si existe. La revisión encontró que la evaluación de ámbitos generales y por turno sigue las reglas dinámicas existentes, mientras que la auditoría guarda el recuento del momento del registro. |
| Exportación masiva | El 422 del directorio impedía crear el plan en la modalidad general. Flutter también esperaba estados `queued/running` donde la API devuelve `pending/processing`, y mantenía un solo trabajo en memoria. El historial se sirve desde PostgreSQL por propietario. La recuperación reinicia los contadores y cada intento arma sus PDF en su propio directorio temporal. El ZIP se coloca en su ruta definitiva al terminar. El plan incluye el cargo y la unidad. |
| Autenticación | La fachada usa el Bearer delegado y valida el actor mediante `auth/me`. Flutter tiene renovación de sesión y reintento ante 401. El worker usa el plan congelado sin almacenar el JWT. Los logs del cliente registran el código HTTP de Correspondencia. |
| Biométrico y Turnos | Sin cambios en sincronización, scheduler, reglas de turnos ni marcaciones. |

## Verificación y pendientes

- Flutter: 133 pruebas aprobadas en la aplicación, incluida la apertura del desplegable sin búsqueda, el incremento de hora, los filtros combinados y el regreso al listado de Asistencia.
- Deployment: 21 pruebas operativas aprobadas y 1 omitida.

- PostgreSQL aislado en loopback. Alembic actualizó a `0012_rrhh_delivery_2_5`. `alembic check` señala diferencias de índices y nulabilidad que también reproduce el commit base `6c619f7`. Esta entrega no agrega migraciones.
- Suite del backend con PostgreSQL. **306 pasaron, 14 fallaron**. La versión base reproduce los mismos 14 fallos, con 305 aprobados. La última selección de 5 pruebas de exportación, directorio y Dashboard pasó.
- La prueba `tests/test_export_acceptance.py` crea un trabajo con datos sintéticos mediante TestClient, observa `pending → processing → completed`, recupera un trabajo interrumpido y comprueba una descarga autorizada. Verifica el rechazo para otro actor, el estado fallido ante un error de almacenamiento y el contenido del PDF con pypdf. Compara el texto con el informe individual del backend para la misma persona y fecha.
- ZIP sintético de QA, un PDF válido de 2073 bytes. SHA-256 `859bc4a91d5b09e0e044e389b7f2796eded44dc9016cab2a2f2c71b2196bfcce`.
- Pendientes en QA con el stack completo. Probar autenticación y renovación con Correspondencia real, el Dashboard con el volumen institucional, todas las aperturas de Hojas de salida y el historial del navegador después de navegar, recargar y volver a iniciar sesión. Comparar además el PDF descargado por la UI individual con el PDF del ZIP para una persona con marcas y novedades. La prueba local de paridad usa el informe del backend y una persona sintética.
- Validación Docker y puesta en producción pendientes. El release permanece en `prepared`.

## Repetir las pruebas del backend en PostgreSQL local de QA

Usar una base desechable vacía `rrhh_api_test_1023` en loopback, con las dependencias de Python del backend y pypdf instalados. Las pruebas truncan las tablas de esa base.

```powershell
cd C:\dev\rrhh_sipe_sipe_api
git fetch origin develop
git switch --detach 031e157f246071b8bc95dc729533ea799f71c08f
$env:RRHH_TEST_DATABASE_URL='postgresql+psycopg://rrhh_test@127.0.0.1:55458/rrhh_api_test_1023'
$env:DATABASE_URL=$env:RRHH_TEST_DATABASE_URL
python -m alembic upgrade head
python -m alembic current
python -m pytest -q tests/test_export_acceptance.py tests/test_export_enqueue.py tests/test_employee_directory.py tests/test_dashboard_range.py
python -m pytest -q
```

En QA de navegador, solicitar dos días con datos sintéticos y uno o varios contratos. Salir del módulo durante el proceso. Volver a entrar con la misma cuenta y descargar el ZIP cuando aparezca Completado. Repetir tras recargar e iniciar sesión de nuevo. Usar una segunda cuenta autorizada para verificar que ese trabajo queda fuera de su historial y descarga. En el entorno aislado, reiniciar el export-worker mientras procesa una solicitud y comprobar que se recupera sin duplicar PDF.

## SERVITHOR

El release está preparado. Ejecutar primero la validación Docker en un entorno separado con su configuración de QA y base en la revisión esperada. El procedimiento del repositorio marca el manifiesto como `validated` después de superar la validación. Llevar ese manifiesto a un commit aprobado antes de ejecutar estos comandos en SERVITHOR.

```bash
# Desde el checkout operativo rrh-sipesipe-deploy
git fetch origin main
git merge --ff-only origin/main
python3 -B scripts/operations.py version
bash scripts/preflight.sh
bash scripts/deploy.sh
bash scripts/healthcheck.sh
```

## Publicación manual en Cloudflare Pages

Publicar el frontend después de validar la API de la misma entrega.

```powershell
cd C:\Andy\proyectos\rrhh_sipe_sipe
git pull --ff-only origin main
node tool/build_web.mjs
npx wrangler pages deploy build/web --project-name=rrhh-sipe-sipe --branch=main
```
