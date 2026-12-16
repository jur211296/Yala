---
id: 2026-12-15-lote-l30-miles-de-registros-sin-congelar
status: done
priority: medium
area: "performance, swiftdata, records, import"
created: 2026-12-15
updated: 2026-12-16
source: encargo 2026-12-16-lote-l30-miles-de-registros-sin-congelar (card YAL-112; cards YAL-92, YAL-38 y YAL-102)
---

# Lote L30 · Miles de registros sin congelar

Editar, deshacer, borrar e importar miles de registros paraba la pantalla durante segundos o minutos. La causa era la
misma en las tres cards, y en una cuarta acción que nadie había medido (las etiquetas en lote).

## Qué cambia para quien usa la app

Con «Seleccionar todo» sobre miles de registros, cambiar la subcategoría, la cuenta o las etiquetas, deshacerlo, borrar e
importar terminan en uno o dos segundos en vez de en minutos. Lo que hace cada acción no cambia: los mismos registros
acaban con los mismos datos, la edición sigue siendo todo o nada y «Deshacer» deja todo como estaba.

Medido en el simulador (iPhone 17 Pro, iOS 27.2), tiempo total y bloqueo más largo del hilo principal:

| Acción | 3.000 antes | 3.000 ahora | 10.000 antes | 10.000 ahora |
|---|---|---|---|---|
| Editar la subcategoría | 6,0 s | 0,6 s | 62,8 s | 2,1 s |
| Deshacer esa edición | 5,7 s | 0,4 s | 61,7 s | 1,4 s |
| Añadir una etiqueta | 5,4 s | 0,6 s | 52,7 s | 1,9 s |
| Deshacer las etiquetas | 3,4 s | 0,5 s | 35,0 s | 1,5 s |
| Borrar | 8,8 s | 0,3 s | 95,3 s | 1,1 s |
| Importar | 1,5 s | 0,9 s | 10,5 s | 2,6 s |
| Deshacer la importación | 4,0 s (bloqueo 0,3 s) | 1,3 s (bloqueo 0,1 s) | 39,3 s (bloqueo 1,0 s) | 6,4 s (bloqueo 0,3 s) |

En todas, salvo deshacer la importación, el bloqueo es el tiempo total: la acción corre entera en el hilo principal.

Y la hoja «Etiquetas» de la edición en lote, con 2.332 registros seleccionados (Yala Dev, semilla `realista`): antes
tardaba medio minuto o más en abrirse (sin cronometrar) y cada toque en una etiqueta dejaba la pantalla quieta 29 s
(medido); ahora abre y responde al
momento, y aplicar «+Fijo» a los 2.133 que no la tenían sale con su aviso en menos de un segundo.

## Qué se hizo

- **Causa (medida).** SwiftData mantiene la lista inversa de cada dueño (`Account`, `Category`, `Subcategory` y
  `Tag.transactions`) sacando o metiendo cada registro uno a uno, y cada paso recorre la lista: el total crece con el
  cuadrado. Pasa al asignar fila a fila (`tx.subcategory = otra`, `setTags(from:)`), al insertar con dueño y en el
  `.nullify` del borrado, dentro del `save()`. Con 10.000 registros, mover de subcategoría fila a fila costaba 58 s y en
  una asignación por dueño 0,08 s; guardar 5.000 borrados, 72 s frente a 0,38 s soltándolos antes.
- **`RelacionesEnLote`** (`Yala/Services/TransactionService.swift`): `reasignar` cambia el dueño de muchos registros con
  una asignación por dueño (suelta primero de la lista vieja y añade después a la nueva), `ponerEtiquetas` hace lo mismo
  con las etiquetas y escribe el espejo `tagIDs` como `setTags(from:)`, y `soltarAntesDeBorrar` vacía las listas antes de
  `context.delete`.
- **Dónde se usa**: la edición en lote de Registros (subcategoría, cuenta, añadir y quitar etiquetas, con una sola búsqueda
  de etiquetas en vez de una por registro), su «Deshacer» (`RecordBulkEditUndo.restore`), el borrado de Registros
  (`deleteRecords`, parejas de transferencia incluidas), la importación (`TransactionCSVImportService`) y su «Deshacer»
  (`ImportUndoService.undoInBatches`, que sigue por tandas con progreso).
- **La hoja «Etiquetas» en lote** (`BulkEditSheet.swift`, `BulkTagEditorSheet`): calcula una vez, al crearse, qué
  etiquetas tienen todos los seleccionados y cuáles solo algunos. Antes lo recalculaba en cada pintado y por cada fila, y
  cada cálculo buscaba cada registro en la lista entera y pedía sus etiquetas una a una
  (`RecordsViewModel.getSelectedTransactionTags`, que ahora usa un diccionario y una sola búsqueda de etiquetas).
- **Sin tocar el esquema** ni la nube: las relaciones acaban con el mismo valor que fila a fila.

## Pruebas

- `YalaTests/LoteL30MilesDeRegistros/LoteL30DeshacerTests`: con 3.000 registros y tope de 3 s, editar la subcategoría y la
  cuenta, añadir y quitar etiquetas, borrar e importar, y en cada caso que «Deshacer» deja todo como estaba (dueños,
  listas de cada dueño, espejo de etiquetas, conteos). Más un caso de dueños mezclados para `reasignar`.
- `hojaDeEtiquetas_conMilesSeleccionados_abreATiempo_yClasificaIgual`: leer las etiquetas de 3.000 seleccionados cabe en
  el tope y la hoja clasifica igual (una etiqueta común a todos, otra en uno de cada diez).
- `LoteL30NubeTests`: lo que sube a la nube tras mover, etiquetar y borrar en lote (store en disco y `drainOnce`): cada
  registro movido sale con su subcategoría y su etiqueta nuevas, y cada borrado sale como borrado, sin subida intermedia.
- `LoteL30MedicionTests` (gateada con `TEST_RUNNER_YALA_MEDIR_L30=1`): la tabla de arriba y la sonda que aisló la causa.
- El tope de 3 s caza la regresión de editar, etiquetar, borrar y deshacer la importación con 3.000 (antes, 3,4-8,8 s). No
  la de importar: con 3.000 el import viejo tardaba 1,5 s, y lo cuadrático solo asoma con 10.000. Esa queda en la medición.

## Decidido sin consultar

- **Arreglar la causa y no mover el trabajo a otro hilo.** Con el recorrido cuadrático fuera, todo cabe en uno o dos
  segundos con 10.000. Un contexto en segundo plano (`@ModelActor`) cambiaría cómo «Deshacer» y la nube ven los cambios,
  y el import se quedaría sin su `rollback()` atómico.
- **La edición sigue siendo un solo guardado** (todo o nada). Con 10.000 registros eso son ~2 s de pantalla quieta.
- **Las etiquetas en lote entraron** aunque ninguna card las nombraba: medidas, eran el mismo bug (53 s con 10.000).
- **La hoja «Etiquetas» entró** (ampliación fuera del `toca:`): salió al grabar el vídeo. Con el aplicar ya en un
  segundo, elegir la etiqueta seguía congelando 29 s por toque, y la card es «editar en lote es lento».
- **YAL-102 queda abierta**: importar 10.000 aún para la pantalla 2,6 s (lectura, validación y un guardado único). El
  ticket `import-of-ten-thousand-rows-still-blocks-the-main-thread` lleva la medida y por qué no se partió.
- Fuera del `toca:`, anotado en el PR: `Yala/Utils/TransactionCSVImportService.swift` y
  `Yala/App/Services/RecordBulkEditUndo.swift` (los dos caminos medidos), `Yala/App/Views/Records/BulkEditSheet.swift`
(la hoja de etiquetas), la regla de `.claude/rules/swiftdata-cloudkit.md`
  que atribuía la lentitud del borrado a otra cosa, `qa/coverage/` y los dos tickets viejos de borrar e importar.

## Encontrado, sin tocar

Siguen fila a fila, sin medir con miles: `SubcategoryTransferViewModel` (pasar los registros de una subcategoría a otra),
`DataWipeService` y los borrados del canal de la nube (`CloudSyncReconciler`, `BridgeModeResolver`). Los de la nube quedan
fuera del encargo.

Con gastos e ingresos mezclados en la selección, «Categoría» sale desactivada en la edición en lote: es lo previsto (la
subcategoría depende del tipo), no un fallo. Para cambiar la subcategoría de miles hay que filtrar antes por gasto o
ingreso.

## Para el iPhone 14 (opcional, no bloquea)

Con Yala Dev y 3.000 registros PRUEBA: Registros › Seleccionar › «Seleccionar todo» › Editar › otra subcategoría. El aviso
«3.000 registros ahora son…» sale en menos de un segundo y «Deshacer» los devuelve. Borrar los registros PRUEBA al acabar.
