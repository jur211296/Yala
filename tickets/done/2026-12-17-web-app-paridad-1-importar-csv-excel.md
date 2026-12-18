---
id: 2026-12-17-web-app-paridad-1-importar-csv-excel
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-582
source: encargo 2026-12-18-web-app-paridad-1-importar-csv-excel (parte 1 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 1/9: importar archivos CSV y Excel directo a la nube

En Registros hay un botón «Importar», junto a «Exportar». Abre una hoja de cuatro pasos, como la de la app: elegir un
archivo CSV o Excel → decir qué columna es cada dato y a qué cuenta van las filas sin cuenta → revisar lo que entra, lo
que parece ya importado y lo que no se puede importar → importar, con el avance y un resumen. Lo importado entra en la
nube al momento (saldos incluidos) y baja al iPhone en su siguiente sincronización. No pasa por la Bandeja.

## Qué quedó

- **Lectura del archivo, en el navegador** (`webapp/src/client/app/importarArchivo.ts`, puro): CSV con coma, punto y
  coma o tabulador, comillas y BOM; Excel `.xlsx` (primera hoja, comprimido o no, sin dependencias:
  `DecompressionStream`). Sugerencia de columnas por los nombres de la primera fila en los 16 idiomas y, para fecha e
  importe, por el contenido. Fechas año-mes-día, día/mes, mes/día (lo decide un número de más de 12; si no, el idioma)
  y número de días de Excel. Importes con símbolo o código de moneda, miles y decimales de cualquier lado, paréntesis y
  signo detrás. Tipo (`kind` de «Exportar» y los nombres de los bancos).
- **Worker** (`webapp/src/worker/importar.ts`, dos líneas en `RUTAS_DE_ESCRITURA`; `app.ts` sin cambios):
  - `POST /api/importar/previsualizar` `{cabeceras, muestra, desde?, hasta?}`: la sugerencia de columnas (la misma
    función de la página) y, con rango, las huellas de lo que ya hay en él.
  - `POST /api/importar/confirmar` `{cuentas, subs, filas}`: lotes de hasta 25 filas. Cada fila con
    `web_upsert_tx_item`, el grupo `money` entero y la misma validación, fecha y empaquetado que «Nuevo registro»
    (se exportaron `contexto`, `fechaPermitida`, `instanteDe`, `claveDe` y `KNOWN_CURRENCIES` de
    `escrituraMovimientos.ts`). El id lo pone la página: un id que ya existe sale como `ya_estaba` y no se reescribe.
  - Una fila que no vale sale con su campo y las demás siguen. Cuenta en reversa (409 `cuenta_en_reversa`), escritura
    apagada, sin permiso, límite o nube caída paran el lote: sin nada guardado, el error tal cual; con algo guardado, 200
    con `detenido` y lo hecho.
- **Duplicados como la app** (`ImportDuplicateLogic`): huella de día, importe, moneda, cuenta y nota, contando.
  «Importarlos igual» los mete.
- **Página**: `Importar.tsx` + `importar.css`, abierta como capa `importar` desde `Registros.tsx`. Al terminar se cierra
  y Registros vuelve a pedir lista, resumen y saldos. 429 y 503 se reintentan (ids estables: no duplica).
- **Textos** en `i18n/areas/importar.ts` (`tImportar`), 16 idiomas; los que ya tenía la app salen de `import.*` e
  `importarLote1.*`.
- **Pruebas**: `test/paridad/importar.test.ts` (45 casos: lectura, columnas, fechas, importes, filas, duplicados,
  lotes y las dos rutas de punta a punta) y la lista de rutas de `escritura-personal/base.test.ts`.

## Diferencias con el iPhone, a sabiendas

- **No crea cuentas ni categorías.** Una fila con una cuenta que no tienes no entra (no se guarda dinero en otra
  cuenta); una categoría que no tienes entra sin categoría, con aviso.
- **Transferencias fuera**: llevan dos cuentas y la fila no las trae; se listan como filas que no entran.
- **Sin «Deshacer importación»** ni plantilla para descargar.
- Etiquetas, hora, tasa y necesidad del archivo no se leen.
- Tope de 2000 filas y 5 MB por archivo (el envío va de 25 en 25 bajo el límite de 120 peticiones por minuto).

## Para activarlo

Nada nuevo en la base: usa `web_upsert_tx_item` de `web6_01_escritura_personal.sql`. Mientras Dan no la aplique,
confirmar responde 409 `escritura_apagada` y la hoja lo dice. Deploy del Worker y de la página: el de siempre.
