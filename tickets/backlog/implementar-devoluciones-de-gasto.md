---
id: implementar-devoluciones-de-gasto
status: backlog
priority: high
area: "transactions, inbox, statistics, budgets, sync, web"
created: 2026-12-30
updated: 2026-12-30
source: Maquetas de YAL-914 (A, B y C) y YAL-917 (E). Jürgen eligió E el 30-dic-2026.
---
# Devoluciones dentro de un gasto que pagaste por otros

**Jürgen eligió la E el 30-dic-2026 a las 11:08; A, B y C quedan descartadas. Se construye para la 2.4.** La pieza 0 (YAL-915) es un fallo de hoy y va primero.
Maqueta: https://claude.ai/artifact/EfMbN5DDncrDLMPZbifAB7. Su voto se lee con `db_list`, colección `votos`, artifact
`6ea1c1a3-7f9c-4a41-a301-ce4775dd2a4e`. Copia en `docs/propuestas/2026-12-30-devoluciones-de-gasto/`.

**Qué gana la persona.** Paga S/ 100 con la Visa, S/ 15 eran suyos y le yapean S/ 85. La Visa registra S/ 100, los yapes
entran en su cuenta y la categoría termina en S/ 15. Los yapes no cuentan como ingresos.

## Recomendada: E · Desde el ingreso

La dictó Jürgen el 2026-12-30. El gasto se guarda como hoy y no se toca. Al crear un ingreso, o al revisar el de la Bandeja,
la hoja Categoría lleva debajo un botón grande: «Devolución de un gasto registrado». Abre un buscador a pantalla entera con
todos los gastos; se elige uno y el ingreso queda como «Devolución de gasto». El detalle del gasto enseña «Mi parte»: total,
devuelto y lo tuyo. La categoría cuenta lo que no ha vuelto: 100, 70, 40, 15.

**Nada automático:** la Bandeja no pregunta, el buscador no preselecciona y el gasto no tiene menú nuevo.

- **A · La bolsa del gasto:** cuenta igual, pero la Bandeja pregunta «¿Es devolución de…?» y el gasto tiene «Añadir
  devolución» y «Me van a devolver».
- **B · Lo mío desde el principio:** cuenta S/ 15 desde el primer día y el resto queda por recibir.
- **C · Por persona:** lo mismo que B, con Ana, Luis y Marta y quién ha pagado.

## Lo que hay hoy (medido el 2026-12-30)

- **Contar solo tu parte ya existe:** `GroupBridgeStatsAdjustment.swift` ajusta el gasto real a su neto y suprime las otras
  patas; en la web es `groupAdjustment` (`shared-core/src/logic/groups.ts`). Los saldos nunca lo leen. Se extiende esa pieza,
  no se crea otra al lado: la leen 63 ficheros de la app.
- **Una devolución ya resta** en categorías, Panel y Estadísticas (`.claude/rules/ingreso-gasto.md`), pero en el mes en que
  llega. Y no hay forma de crear una desde el formulario: Ingreso solo ofrece categorías de ingreso.
- **El presupuesto la suma** (visto en el simulador: S/ 461 en vez de S/ 291). Es la pieza 0.
- **«Mi parte»** (menú «···» de Nuevo registro) guarda S/ 15 y a la Visa le faltan S/ 85.
- **La Bandeja ya recibe los yapes** (`BankNoticeRules.swift`) como ingreso. `InboxMatchLogic` solo une mismo signo.
- **La hoja Categoría es una sola** (`SubcategorySelectorSheet.swift`) y la usan una docena de pantallas. Desde un registro
  nuevo abre a media altura, así que el botón va fijo al pie: al final de la lista no se vería. Desde la Bandeja abre entera.
- **Buscar y Registros ya tienen las piezas del buscador:** texto en nombre, nota y monto (`RecordsListSearchLogic.swift`) y
  filtros de cuenta, categoría y monto (`RecordsFiltersView.swift`, `FilterComponents.swift`). Faltan «Hoy», un mes suelto y
  «Cerca de». El PR 1804 toca esos filtros en la app y la web: mirar cómo quedaron antes de empezar la pieza 5.
- **Dividir una boleta** calcula quién debe, pero «Registrar mi parte» solo guarda tu parte.

## Reglas

1. **Unión:** el gasto y sus devoluciones comparten un identificador nuevo, `refundBagID` (patrón de `transferPairID`).
   No se enlaza por `syncID`: puede faltar en iCloud. No se reusa `metaRef`: el gasto ya puede llevar «uso:».
2. **El ingreso elige al gasto.** Un toque en el buscador lo elige y vuelve al ingreso; nada se guarda hasta «Guardar».
   Arriba salen hasta 3 gastos recientes de ese monto o más, como ayuda y sin marcar ninguno.
3. **La devolución es un registro real:** positivo, en la cuenta donde llegó y con la subcategoría del gasto, para que una
   versión anterior la reste en la categoría correcta. En pantalla se lee «Devolución de gasto • <nombre del gasto>»: es un
   nombre que se pinta, no una subcategoría nueva en la lista de la persona.
4. **Estadísticas:** gasto efectivo = gasto menos devoluciones, en la **fecha del gasto**. Las devoluciones enlazadas se
   suprimen. Se buscan por `refundBagID` en todo el historial, no solo en el período visible. «Mi parte» es esa misma cifra.
5. **Saldos:** nunca leen la unión. La Visa baja S/ 100 y cada yape sube su cuenta el día que llega.
6. **Otra moneda:** se convierte con el cambio del día en que llegó.
7. **De más:** se avisa. Si supera el gasto, la categoría queda a favor, como hoy.
8. **Eliminar el gasto** con devoluciones pregunta: solo el gasto (quedan como ingreso, subcategoría «Reembolsos») o todo.
   Eliminar una devolución devuelve ese monto al gasto. «Quitar de este gasto» la deja como ingreso en «Reembolsos».
9. **Si cambia la categoría del gasto**, sus devoluciones la siguen. También en la edición múltiple.
10. **Unión huérfana** (el gasto aún no llegó por la nube): la devolución resta por su cuenta y no se borra nada.
11. El buscador no ofrece transferencias, préstamos, gastos de grupo ni ajustes de saldo.
12. **Un ingreso ya guardado** se puede convertir después: se edita, se abre Categoría y sale el mismo botón.
13. **«Mi parte» del menú «···» pasa a «Calcular mi parte»**, como ya dice la web, para no tener dos cosas con el mismo
    nombre. Sigue guardando solo tu parte.

**Versiones anteriores.** No ven la unión: la devolución resta en el mes en que llega y su presupuesto la suma. Al editar una,
no deben borrar los campos nuevos; se comprueba en la pieza 1.

## Piezas de la E (13, de unas 2 h cada una)

0. **Presupuestos con signo (YAL-915, sin esperar el voto).** `BudgetsViewModel.swift` (l. 732, 797 y 962),
   `shared-core/src/logic/budgets.ts` (l. 207 y 215), `webapp/src/worker/lecturas/presupuestos.ts` (l. 494-496) y sus pruebas.
   Revisar los demás que calculan con ello: `WidgetDataCache.swift`, `BudgetAlertService.swift`,
   `FinancialScoreCalculator.swift`.
1. **Guardar y sincronizar la unión.** `TransactionItem.swift`; en `Yala/Services/CloudSync/`: `SyncCapability.swift` (v20),
   `EntityEmissionMap.swift`, `EntityApplyMap.swift`, `DeltaEmitter.swift`, `CloudSyncEngine.swift`,
   `AccountLinkReemit.swift`; `capability_manifest.json`, los cuatro `Cloudkit Schemas/yala*.ckdb` y el SQL en `qa/cloud/`.
   Un solo campo, `refundBagID`. Subir el esquema de iCloud a producción es paso de release. Orden: SQL, gateway, app y web
   (despliega Dan).
2. **El cálculo.** `GroupBridgeStatsAdjustment.swift`, `Yala/App/Logic/Devoluciones/BolsaDelGastoLogic.swift` (nuevo) y
   `Yala/Services/DevolucionesService.swift` (nuevo: enlazar, quitar, eliminar), `TransactionService.swift`.
3. **Servidor y web, leer igual.** `shared-core/src/logic/groups.ts`, `stats.ts` y `summary.ts`, `shared-core/src/toolCore.ts`
   y las lecturas de `webapp/src/worker/lecturas/`. **Sale con la pieza 2 o antes**: si no, app y web dan cifras distintas.
4. **Buscador: la pantalla.** `Yala/App/Views/Records/Devoluciones/ElegirGastoView.swift` y
   `Yala/App/Logic/Devoluciones/ElegirGastoLogic.swift` (nuevos): texto, todo el historial por mes y día, las sugerencias y
   el estado sin resultados. Reusa `RecordsListSearchLogic.swift`, `RecordRowView.swift` y la forma de leer por tramos de
   `GlobalSearchView.swift`.
5. **Buscador: los filtros.** Período (hoy, 7 y 30 días, este mes, meses sueltos y dos fechas), cuenta, categoría, necesidad y
   monto (rango o «Cerca de», ±10 %), que se suman. Los puestos quedan a la vista y se quitan con su X o con «Limpiar todo».
   `FilterChipView.swift`, `FilterComponents.swift` (`AmountFilterView`), `RecordsFiltersView.swift` y una lógica nueva para
   el período. Con estado propio: no cambia los filtros de Registros ni del Panel.
6. **Nuevo ingreso.** El botón en `SubcategorySelectorSheet.swift`, apagado salvo que se pida; `NewTransactionView.swift` y
   `NewTransactionViewModel.swift`: la tarjeta con el gasto elegido, «Tu parte pasa de S/ 100.00 a S/ 70.00», el aviso si es de
   más y guardar o editar la unión. El borrador (`NewRecordDraft`) la conserva.
7. **Bandeja.** `InboxDraftEditSheet.swift` y `Yala/Services/DraftService.swift`: el mismo botón y la misma tarjeta al revisar
   un ingreso. Aprobar varios a la vez (`InboxBulkActionsSheet.swift`) no une nada.
8. **«Mi parte» y Registros.** La tarjeta en `TransactionDetailSheet.swift` (molde `groupBreakdown`), solo si hay
   devoluciones; tocar «Te devolvieron» abre la lista. `RecordRowView.swift`: «Mi parte S/ 70.00» en el gasto y el nombre del
   gasto en la devolución. «Calcular mi parte» en el menú.
9. **Eliminar, quitar y mover el dinero de sitio.** `RecordPendingDeletion.swift`, `RecordBulkEditUndo.swift`,
   `BulkEditSheet.swift`, `TransactionsExportService.swift`, `TransactionCSVImportService.swift`,
   `AccountRemovalService.swift`, `OrphanedRecordsService.swift`.
10. **Web, el botón y el buscador.** En `webapp/src/client/app/`: `apuntar/SelectorCategoria.tsx`, `Apuntar.tsx`,
    `BandejaDetalle.tsx`, `RegistrosFiltros.tsx` y un `apuntar/ElegirGasto.tsx` nuevo; en `webapp/src/worker/`:
    `lecturas/registros.ts`, `escrituraMovimientos.ts` y `escrituraBandeja.ts`.
11. **Web, «Mi parte».** `Registros.tsx`, `FilaRegistro.tsx`, `registros/MenuDeFila.tsx`, `registros/EditarVarios.tsx` y
    `escrituraMovimientos.ts`: la tarjeta, quitar y eliminar.
12. **Yala IA y conector.** `FullFinancialContextBuilder.swift`, `gateway/src/ai/tasks.ts`, `mcp/src/writeTool.ts`: «Ana me
    yapeó 30 del delivery» propone el gasto y la persona confirma.

**Orden:** 0; 1; 2 con 3; 4 y 5; 6; el resto en cualquier orden. La app se puede publicar con 0-9; 10 y 11 dan la paridad.

## Si gana otra

Las piezas 0-3, 9, 11 y 12 valen para las cuatro. Cambia esto:

- **A:** sobran 4 y 5. La 6 pasa a «Me van a devolver» en el gasto, con un segundo campo, `expectedRefundAmount`. La 7 pasa a la
  pregunta de la Bandeja: `InboxDraftRowView.swift`, `InboxView.swift` y una lógica de sugerencia con los gastos de los últimos
  30 días. La 8 suma «Añadir devolución» y «Faltan S/ 25.00» (`RecordRowContextMenu.swift`).
- **B:** lo de A y, además, «Mi parte» registra el pago completo (`SplitCalculatorSheet.swift`,
  `NewTransactionViewModel.swift`) y el cálculo descuenta lo que falta mientras no se cierre. +1 pieza.
- **C:** lo de B, elegir personas con `CompartidoPersonFlow.swift` y unir cada yape con la persona en la Bandeja. +3 piezas sobre
  A. Antes hay que resolver que Compartido hoy pide cuenta de Yala.

La E no cierra puertas: la pregunta de la Bandeja o las personas se pueden sumar después sobre la misma unión.

Cada pieza con textos los lleva en los 16 idiomas y añade su fragmento en `qa/coverage/<area>/`.

**Después, si se quiere:** que «Dividir una boleta» guarde el pago completo y espere las devoluciones.

## Cómo se sabe que está bien

- S/ 100 y yapes de 30, 30 y 25: la categoría pasa por 100, 70, 40 y 15 en Panel, Estadísticas, presupuesto, widget, web y
  Yala IA. Ingresos no se mueve, la Visa debe S/ 100 más y la cuenta sueldo sube S/ 85.
- Un yape de enero baja diciembre y sube el saldo en enero.
- US$ 7.00 a 3.50 devuelven S/ 24.50: mi parte queda en S/ 15.50.
- En el buscador, «delivery» con octubre y «Cerca de S/ 100.00» encuentra el gasto de octubre. Abrirlo, filtrar y cerrarlo no
  cambia los filtros de Registros ni guarda nada.
- El botón grande solo sale en un ingreso nuevo, al editar un ingreso y al revisar uno en la Bandeja; no en favoritos, pagos
  planificados, edición múltiple ni chat.
- Eliminar el gasto, eliminar una devolución y quitarla dejan los saldos como dice la regla 8.
- Con dos dispositivos, uno en la versión anterior, editar en el viejo no rompe la unión.
- Un gasto sin devoluciones da exactamente las cifras de hoy.
