Yala
# Lote L20 · Importar y exportar: nombres que casan, vista previa que dice qué crea, PDF sin divisa y Excel con números
---
card: YAL-109
toca: Yala/App/Views/Import/, Yala/App/Views/ExportWizard/, Yala/App/Logic/ExportRecordsLogic.swift, Yala/App/Logic/ImportPreviewLogic.swift, Yala/App/Logic/PDFPageImport.swift, Yala/Services/ImportPreviewService.swift, Yala/Utils/CategoryImportHelper.swift, Yala/Utils/TransactionCSVImportService.swift, Yala/Utils/XLSXWriter.swift, YalaTests/ImportExportL20/, tickets/backlog/import-name-matching-is-exact.md, tickets/backlog/import-preview-hides-what-it-will-create.md, tickets/backlog/pdf-statement-pages-without-currency-pick-no-account.md, tickets/backlog/exported-xlsx-stores-amounts-and-dates-as-text.md, tickets/done/2026-12-13-lote-l20-importar-y-exportar.md
cierre: cierra-sola
esfuerzo: high
---

## Contexto
Lote L20 del roadmap de 2.4 (puesto 32 del orden en docs/roadmap/2.4/README.md), card paraguas YAL-109. Entra en la tanda nocturna del 13-dic, autorizada por Jürgen el 11-dic para que ninguna máquina quede vacía de noche. Son cards chicas del mismo tema: lo que quedó pendiente de la auditoría del import y del export. Hoy la persona importa un archivo y una mayúscula o una tilde le rechazan la fila o le crean una categoría repetida; la vista previa no le dice qué categorías, etiquetas o cuentas se van a crear; las páginas de un extracto en PDF sin «S/» o «$» quedan sin cuenta; y el Excel que exporta Yala trae importes y fechas como texto, que no se pueden sumar.

Las cards (cada una con su ticket en tickets/backlog/):
1. YAL-87 · Al importar, categorías, subcategorías y etiquetas solo se reconocen con el nombre exacto. Ticket import-name-matching-is-exact.md. Pistas: CategoryImportHelper, TransactionCSVImportService.
2. YAL-88 · La vista previa no dice qué va a crear (categorías, etiquetas o cuentas nuevas, y lo que conviene revisar). Ticket import-preview-hides-what-it-will-create.md. Pista: ImportPreviewLogic.
3. YAL-85 · Las páginas de un extracto en PDF que no escriben la divisa salen sin cuenta: desde que cada página se lee sola, las de detalle sin «$» o «S/» no casan con ninguna cuenta. Ticket pdf-statement-pages-without-currency-pick-no-account.md. Pista: PDFPageImport (heredar la divisa de la página que sí la dice o del extracto).
4. YAL-89 · El .xlsx exportado guarda importes y fechas como texto. Ticket exported-xlsx-stores-amounts-and-dates-as-text.md. Pista: XLSXWriter (celdas numéricas y de fecha con formato).
5. La paraguas nombra una quinta: «El export no dice qué tipo de movimiento es cada fila ni cuál es su pareja». Búscala en el tablero (`tablero listar --proyecto Yala --buscar export`) y en tickets/backlog/. Si existe y sigue abierta, entra en el lote con sus pistas (ExportRecordsLogic); si ya está hecha o no existe, anótalo con la evidencia.

Antes de cada card, mide en origin/2.4 si ya está resuelta (el lote de Tutoriales parte 2 tocó la importación en la bienvenida). Si lo está, ciérrala con la evidencia y no la rehagas.

Sesiones vecinas: en la Max corre la subida de 2.4 build 2 a TestFlight, con PR abiertos de Cuotas con intereses, Live Activities de Apple Pay y el barrido QA (PR 1457, 1465, 1466, 1467 y 1468), y en la Mini un destrabe del PR de marketing 1469. Esta noche también puede correr otro lote de la tanda nocturna en la otra máquina, con archivos distintos (Grupos: invitaciones, en Yala/Services/Groups/ y la bienvenida). No toques esas ramas ni esos archivos, y no los esperes.

## Qué se pide
1. Para cada card, primero una prueba unitaria en YalaTests/ImportExportL20/ que falle en origin/2.4 (nombres con mayúsculas y tildes; vista previa con categorías y etiquetas nuevas; PDF de varias páginas con divisa solo en la primera; xlsx leído de vuelta con XLSXReader para comprobar que importes y fechas son números). Inyecta fechas y calendario; nada de .now en la lógica probada.
2. Arregla en la lógica, no con un parche en la vista. Para YAL-87, casa sin distinguir mayúsculas, tildes ni espacios sobrantes, y conserva el nombre que ya existe en la app (no crees un duplicado).
3. YAL-88: la vista previa usa los componentes y estilos que ya existen en la importación para contar qué va a crear. Si mostrarlo pide una decisión de diseño nueva (otra pantalla, otro paso), no la inventes: deja esa card en «Espera decisión» con 2 o 3 opciones y tu recomendación, con maqueta, y sigue con las demás.
4. Mutante por card: rompe a propósito el arreglo y confirma que su prueba falla; anótalo en la nota de cierre.
5. Cierra en el tablero cada card con su evidencia (o muévela con motivo si ya estaba hecha o no se puede), y la paraguas YAL-109 al final. Mueve los tickets de backlog a la nota de cierre tickets/done/2026-12-13-lote-l20-importar-y-exportar.md, que enlaza la card.

## Qué NO hay que tocar
- El formato de las columnas del CSV y del Excel que ya existen (solo el tipo de celda en el xlsx), ni la importación de grupos.
- Miles de registros e importar 10.000 filas (eso es el lote L30, otra sesión).
- Cuotas, Metas, Live Activities, Grupos y gateway.
- Textos nuevos: si alguno resulta imprescindible, va en los 16 idiomas, con el mínimo de archivos y anotado en «Saltado o asumido sin preguntar».

## Cómo se sabe que está bien
- Cada prueba nueva falla en origin/2.4, pasa con el arreglo y su mutante la hace fallar.
- En Yala Dev, importar un CSV con «comida» cuando existe «Comida» la reconoce sin duplicar; la vista previa dice qué va a crear; un PDF de prueba con divisa solo en la primera página deja todas sus filas con cuenta; el Excel exportado suma importes y ordena fechas en una hoja de cálculo.
- Siguen verdes las pruebas de importación y exportación que ya existían.

## Reglas
- Base origin/2.4. Compila una vez (build-for-testing, simulador por su id y -derivedDataPath propio) y corre solo los tests filtrados de lo tuyo con test-without-building, sin recompilar; las pruebas de importación y exportación una sola vez antes del PR.
- Simulador con Yala Dev (test@yala-app.pe; no pidas ni busques su contraseña). Permiso para un segundo simulador (tope 2 en la Max y 1 en la Mini) o para el iPhone 14 por DeviceMCP.
- iPhone 14 (es la cuenta real de Jürgen, con TestFlight): no modifiques datos existentes; datos de prueba solo como PRUEBA-… y bórralos antes de cerrar; nada en Compartido ni en grupos; no cierres sesión, no restaures y no desinstales, reinstales ni actualices TestFlight; no conectes ni desconectes integraciones; sin pagos reales. Si sale «el iPhone 14 está ocupado», sigue con el simulador. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Una sola sesión de Yala o marketing por máquina: si al arrancar ya hay otra de Yala/marketing en tu misma máquina, avisa con `BLOQUEANTE:` y no sigas en paralelo.
- Commits y PR sin firma de IA. Un solo PR para el lote. No esperes el CI ni el merge de ningún otro PR: rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI. Part of YAL-109 (y de YAL-85, YAL-87, YAL-88, YAL-89 y la quinta si existe) en el cuerpo del PR.
- Al lanzar y al cerrar: borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores que usaste. Sin preguntar.
- Entregable visual: artifact de Claude con capturas antes y después de la vista previa del import y del Excel exportado y el resultado de las pruebas y sus mutantes. Nunca Markdown ni PDF como entregable.
- Si encuentras otro problema, crea una card nueva para cada ticket nuevo y anótala.
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

1. **Quinta card (tipo de movimiento y pareja en el export, H8):** ya hecha. `tickets/done/export-import-carry-record-kind-and-transfer-pair.md` cerró el 23-nov con columnas `kind` y `transfer_id` en el export y el import, y `ExportarImportarIdaVueltaTests` (9 casos). No hay card abierta en el tablero (`tablero listar --buscar export` no la trae). No se rehace; se anota en el cierre.
2. **YAL-87 · nombres:** casan por una clave (`ImportNameMatching.key`): espacios colapsados, sin mayúsculas, sin tildes ni anchos. **La «ñ» no se pliega** («Año» ≠ «Ano»): la tilde es acento, la ñ es otra letra. Se reutiliza la que existe con su nombre. Una etiqueta archivada con ese nombre se reutiliza y se reactiva (el ticket lo propone y `TagSelectorViewModel` ya lo hace al crear una con el mismo nombre). La caché por import también va por clave.
3. **YAL-88 · vista previa:** tres líneas más en la tarjeta de resumen que ya existe (mismo `Label`, misma fuente y color que «Fija el saldo inicial…»): «Categorías nuevas: …», «Subcategorías nuevas: …», «Etiquetas nuevas: …». No es otra pantalla ni otro paso: no hace falta «Espera decisión». Se calcula por fila con lo que el import insertó en el contexto aparte, así sigue a las cuentas elegidas y a los duplicados. «A revisar» ya existe (transferencias sueltas, duplicados, importes dudosos, filas que no entran): no se toca. El interruptor de «Crear categorías» no se mueve a la vista previa (sería otro paso: fuera).
4. **Textos nuevos:** tres claves en la tabla `ExportarImportarIdaVuelta` (ya es del import/export), en los 16 idiomas, con la terminología de cada `Localizable.strings`.
5. **YAL-85 · PDF:** la herencia ya existe (`PDFPageImport.inheritingDocumentCurrency`); falta usarla en la hoja de la foto. Se cablea en `ImageSelectionView.read` (fuera del `toca:`; ninguna sesión ni PR abierto lo toca): las páginas de un PDF se leen, se agrupan por documento (`ImageFileBatch.pageDocuments`) y se convierten en borradores al final. Con el perfil de imagen de XCUITest, como siempre.
6. **YAL-89 · Excel:** el tipo de celda sale del nombre de la columna (`amount`, `split_total`, `exchange_rate` → número; `date` → fecha con formato `yyyy-mm-dd`). Así no se toca `TransactionsExportService` (fuera del `toca:`) y la plantilla también sale con números. Una celda que no se lee como su tipo queda como texto. Columnas y orden, iguales.
7. **Pruebas:** Swift Testing en `YalaTests/ImportExportL20/`; nada de `.now`. El Excel se comprueba leyéndolo de vuelta con `XLSXReader` y mirando la hoja escrita.
