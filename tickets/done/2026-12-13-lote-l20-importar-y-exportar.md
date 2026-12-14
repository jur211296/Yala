---
id: 2026-12-13-lote-l20-importar-y-exportar
status: done
priority: medium
area: "import, export, image"
created: 2026-12-13
updated: 2026-12-13
source: encargo 2026-12-13-lote-l20-importar-y-exportar (card YAL-109; cards YAL-85, YAL-87, YAL-88 y YAL-89)
---

# Lote L20 · Importar y exportar: nombres que casan, vista previa que dice qué crea, PDF sin divisa y Excel con números

Cuatro tickets de `tickets/backlog/`, cerrados en un PR contra `2.4`. Sus textos originales van al final.
Card del lote: [YAL-109](https://linear.app/yala-pe/issue/YAL-109/lote-l20-importar-y-exportar-lo-que-quedo).

## Qué cambia para quien usa la app

- **Los nombres casan aunque se escriban distinto (YAL-87).** Al importar, «alimentacion», « ALIMENTACIÓN » o
  «Alimentación» son la misma categoría: no importan las mayúsculas, las tildes ni los espacios de más. Igual con las
  subcategorías y las etiquetas. Se usa la que ya existe, con su nombre, y no se crea otra. La «ñ» no se pliega
  («Año» no es «Ano»). Si la etiqueta del archivo coincide con una archivada, se reutiliza y vuelve a estar activa.
  Antes, con «Crear categorías nuevas» apagado la fila se rechazaba («usa la categoría «alimentacion», que no
  existe») y encendido se creaba una categoría repetida (medido en el simulador con la build de `origin/2.4`: tres
  «Alimentación» distintas, dos «Restaurantes», dos «Sushi», dos «PRUEBA-viaje»).
- **La vista previa dice qué va a crear (YAL-88).** En la tarjeta de arriba, debajo de fechas y total, salen hasta tres
  líneas nuevas: «Categorías nuevas: …», «Subcategorías nuevas: Categoría › Sub …» y «Etiquetas nuevas: …». Solo
  sale lo que de verdad no existe, y se recalcula al cambiar las cuentas elegidas (si una fila no entra, lo que solo
  ella creaba deja de anunciarse). Misma pantalla, sin paso nuevo.
- **Las páginas de un PDF sin divisa heredan la del extracto (YAL-85).** En la hoja de la foto (Nuevo registro › Archivo
  y soltar un PDF), si una página escribe «S/» y las demás no, todas quedan en soles y con su cuenta. Dos PDF de una
  misma tanda no se mezclan, y una foto suelta no hereda nada.
- **El Excel exportado suma y ordena (YAL-89).** «Llévate tus registros» en Excel guarda `amount`, `split_total` y
  `exchange_rate` como número y `date` como fecha de Excel (formato `aaaa-mm-dd`). Las columnas y su orden no
  cambian; el CSV, tampoco. Lo que no se lee entero como número o como fecha queda como texto.
- **Tipo de registro y pareja de transferencia en el export (quinta card del encargo).** Ya estaba hecho: columnas
  `kind` y `transfer_id` desde el 2026-11-23, con sus pruebas en `ExportarImportarIdaVueltaTests` y su mutante
  (`tickets/done/export-import-carry-record-kind-and-transfer-pair.md`). El tablero no tiene card abierta para eso.

## Decidido sin consultar

- **Plegado de nombres**: mayúsculas, tildes, anchura y espacios (también los dobles por dentro); la «ñ» se conserva.
- **Etiqueta archivada con el mismo nombre**: se reutiliza y se reactiva, como ya hace el selector de etiquetas
  (`TagSelectorViewModel`), en vez de crear otra igual.
- **Dónde va lo que se crea**: tres líneas en la tarjeta resumen de la vista previa, con el mismo estilo que la línea
  de saldos iniciales. Sin sección ni pantalla nueva, así que no hizo falta «Espera decisión».
- **Tres textos nuevos** (`exportarImportarIdaVuelta.preview.newCategories` / `.newSubcategories` / `.newTags`) en
  la tabla `ExportarImportarIdaVuelta`, en los 16 idiomas, con los términos de cada `Localizable.strings`. La lista se
  arma con `ListFormatter` en el idioma de la app («A, B y C»).
- **Tipo de celda del Excel por cabecera**: lo decide el nombre de la columna, no el contenido, para que una nota
  «12» siga siendo texto.
- **PDF: la herencia es por documento** y se aplica en la hoja de la foto, que es donde faltaba.
  `ImageSelectionView` estaba fuera del `toca:`; el cambio es solo el cableado (leer las páginas de cada PDF, heredar
  y luego crear los borradores) y lo fija una prueba de cableado.

## Saltado o asumido sin preguntar

- **El PDF de punta a punta en el simulador no se probó**: leer una página necesita la pasarela de IA con sesión y
  cupo, y el atajo de pruebas (`-uitest-image-result`) no pasa por la lectura de páginas. Lo cubren la lógica por
  documento, la elección de cuenta con la divisa heredada y la prueba de cableado de la hoja. Sin device-QA: el iPhone
  14 no hizo falta.
- **«Falla en origin/2.4»**: las cuatro pruebas nuevas no compilan en la base (piden la API nueva). Su equivalente de
  comportamiento es el mutante de cada card, que las pone en rojo (tabla abajo), y las capturas del antes con la
  build de `origin/2.4`.
- **Dos decisiones de Jürgen pendientes de incorporar** (13-dic, 19:42 y 19:55: restaurar o sustituir Yala 2.4 (1) en el
  iPhone 14) son del barrido de la build 2, no de este lote: no aplican y no se incorporan aquí.
- **Las pruebas de importación y exportación que ya existían** corrieron una vez en el gate (62 suites, 415 casos). La interfaz de lo tocado: 82 casos en 14 clases, 0 fallos (43 saltados por diseño: los de capturas y tiempos de carga solo corren a petición). Fuera por el techo de 30 min, entre otras, `ExportFreePeriodsUITests` y `ExportHiddenCurrencyAmountUITests`: miran la hoja de exportar, no el contenido del fichero.

## Encontrado

- **Un rojo propio que el gate cazó**: el escritor del Excel leía «1.234.567» como 1,234 (`Decimal(string:)` lee solo
  el principio). Ahora una celda va como número solo si el texto entero lo es. Lo fijan
  `ImportExportFidelityTests.amounts_sameInTheFourRoutes` (preexistente) y casos nuevos en `ExcelNumerosYFechasTests`.

## Pruebas y mutantes

`YalaTests/ImportExportL20/` (4 suites, 15 casos; fechas fijas, sin `.now`). Un mutante por card, aplicado y
restaurado uno a uno, con recompilación:

| Card | Mutante | Resultado |
|---|---|---|
| YAL-87 | `ImportNameMatching.key` devuelve el nombre sin plegar | 4/4 casos en rojo |
| YAL-88 | la vista previa no recibe lo creado (`createdModels: []`) | 2/4 en rojo (los dos que anuncian; los dos de control siguen verdes) |
| YAL-85 | `inheritingCurrencyPerDocument` no hereda | 2/4 en rojo (lógica y cuenta elegida) |
| YAL-89 | `cellKinds` devuelve texto para todo | 3/3 en rojo |

## Lección

Un escritor que convierte texto en número tiene que validar el texto **entero**: `Decimal(string:)` y compañía leen el
prefijo y no avisan. La prueba que lo cazó no era del lote: una de fidelidad que usa `XLSXWriter` para fabricar el
Excel de un usuario con importes raros. Correr las suites de todo lo que usa el fichero tocado, no solo las nuevas.

Evidencia: antes/después en `~/Claude/entregas/2026-12-13-lote-l20-importar-y-exportar/evidencia/`.

## Tickets originales

### import-name-matching-is-exact


### Categorías, subcategorías y etiquetas casan solo por nombre exacto

**Versión propuesta: 2.4.** Baja, sin pérdida: 2.4. La decide Jürgen. Card: `tbws`.

#### Qué ve el usuario

«comida» no es «Comida»: con «Crear categorías que falten» apagado (lo está por defecto) la fila se rechaza; encendido, se crea una categoría duplicada. Una etiqueta archivada con el mismo nombre crea otra.

#### Evidencia

`CategoryImportHelper.swift:115-122` (`name ==`), `TransactionCSVImportService.swift:610-616` (`tag.name == name && tag.isActive`), interruptor apagado en `ImportIntroSheet.swift:103`.

Detalle y contexto: `docs/import/AUDITORIA-IMPORT-2-2.md`, H16.

#### Propuesta

Comparar sin mayúsculas, tildes ni espacios de más; reutilizar (y reactivar) la etiqueta archivada; llevar el interruptor a la vista previa con la lista de lo que crearía.

#### Criterio de hecho

- [ ] Tests: «comida», «Comida » y «COMIDA» resuelven a la misma categoría; una etiqueta archivada se reutiliza.

### import-preview-hides-what-it-will-create


### La vista previa no dice qué va a crear

**Versión propuesta: 2.4.** Baja, mejora: 2.4. La decide Jürgen. Card: `1j8u`.

#### Qué ve el usuario

Categorías, etiquetas y transferencias sueltas aparecen después del import sin que la vista previa lo dijera.

#### Evidencia

`ImportPreviewLogic.swift`: cuenta filas, cuentas, fechas, totales, 3 de muestra, filas malas y futuras. Nada de lo que crea ni de lo que queda por revisar.

Detalle y contexto: `docs/import/AUDITORIA-IMPORT-2-2.md`, H17.

#### Propuesta

Sección «Esto también se creará» (cuentas, categorías, subcategorías, etiquetas) y «A revisar» (transferencias sueltas, posibles duplicados, montos o fechas dudosos, líneas saltadas). Es donde viven las decisiones de los demás tickets del import.

#### Criterio de hecho

- [ ] La vista previa de un archivo con categorías nuevas las lista antes de importar.

### pdf-statement-pages-without-currency-pick-no-account


### Las páginas de un extracto que no escriben la divisa salen sin cuenta

#### Qué le pasa al usuario

Lee un estado de cuenta en PDF de varias páginas. Muchos bancos escriben «$» o «S/» solo en el resumen de la primera
página; en las de detalle, la columna de importes va sin símbolo. Desde el 2026-10-08 cada página se lee sola, así que
los movimientos de esas páginas llegan **sin divisa** y su borrador no casa con ninguna cuenta: la persona tiene que
elegir la cuenta en cada fila.

#### Lo medido (2026-10-08)

- Banco `gateway/bench/results/2026-10-08-multipagina/`, extracto `stmt-us`: las páginas de detalle vuelven con
  `currency: null`, que es lo que el prompt pide cuando no hay ningún indicador (4 de 4 en la primera corrida).
- En la app, `VisionDraftFactory` → `DraftBuilder.findAccount(byCurrency:)` no encuentra cuenta sin divisa.

#### Qué se podría hacer

Si otra página del MISMO PDF trajo divisa (una sola), heredarla en las que volvieron con `null`, antes de crear los
borradores. Medirlo con `stmt-us` y comprobar que no pisa una divisa que la página sí escribió.

#### Avance (2026-12-08, Tutoriales y guías 2.4, parte 2)

- Hecho: `PDFPageImport.documentCurrency` y `PDFPageImport.inheritingDocumentCurrency` heredan la moneda que escribe UNA
  sola página en las que volvieron sin ella, sin pisar la que la página sí escribió y sin tocar nada con dos monedas
  (`PDFDocumentCurrencyTests`). Lo usa la lectura nueva del estado de cuenta (`EstadoDeCuentaLector`, «Empieza con tu
  último mes» en la bienvenida), que lee el PDF entero antes de crear los borradores.
- Falta: la hoja de la foto de siempre (`ImageSelectionView.read`) crea los borradores página a página y no sabe qué
  páginas son del mismo PDF; cablearla pide juntar las respuestas por documento antes de `VisionDraftFactory`. Quedó fuera
  del encargo (fichero fuera de su `toca:`). Con eso este ticket se cierra.

### exported-xlsx-stores-amounts-and-dates-as-text


### El Excel exportado guarda importes y fechas como texto

**Versión propuesta: 2.4.** Muy baja, cosmética del export: 2.4, al tocar el área. La decide Jürgen. Card: `a90i`.

#### Qué ve el usuario

En Excel no se pueden sumar los importes sin convertirlos antes.

#### Evidencia

`XLSXWriter.swift:201` y `:213`: toda celda es texto compartido (`t="s"`). En el caso real, 2.742 de 2.749 importes son texto.

Detalle y contexto: `docs/import/AUDITORIA-IMPORT-2-2.md`, H19.

#### Propuesta

Importe como número y fecha como fecha de Excel; el import ya lee los dos.

#### Criterio de hecho

- [ ] Abrir el export en Excel y sumar la columna de importes funciona sin convertir.
