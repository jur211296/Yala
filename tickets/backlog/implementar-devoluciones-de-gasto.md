---
id: implementar-devoluciones-de-gasto
status: backlog
priority: high
area: "transactions, inbox, statistics, budgets, sync, web"
created: 2026-12-30
updated: 2026-12-30
source: Maquetas de YAL-914 (https://linear.app/yala-pe/issue/YAL-914). Espera el voto de Jürgen.
---
# Devoluciones dentro de un gasto que pagaste por otros

**No se encola hasta que Jürgen vote.** Excepción: la pieza 0 (YAL-915) es un fallo de hoy y se puede lanzar ya.
Maqueta: https://claude.ai/artifact/EfMbN5DDncrDLMPZbifAB7. Su voto se lee con `db_list`, colección `votos`, artifact
`6ea1c1a3-7f9c-4a41-a301-ce4775dd2a4e`. Copia en `docs/propuestas/2026-12-30-devoluciones-de-gasto/`.

**Qué gana la persona.** Paga S/ 100 con la Visa, S/ 15 eran suyos y le yapean S/ 85. La Visa registra S/ 100, los yapes
entran en su cuenta y la categoría termina en S/ 15. Los yapes no cuentan como ingresos.

## Recomendada: A · La bolsa del gasto

El gasto se guarda entero. Cada devolución se añade desde la Bandeja («¿Es devolución de…?») o desde el detalle del gasto. La
categoría cuenta lo que no ha vuelto: 100, 70, 40, 15. «Me van a devolver S/ 85.00» es opcional y solo sirve para seguir
cuánto falta y recordarlo; no cambia lo que cuenta.

- **B · Lo mío desde el principio:** cuenta S/ 15 desde el primer día y el resto queda por recibir. Base + 1 pieza.
- **C · Por persona:** lo mismo que B, con Ana, Luis y Marta y quién ha pagado. Base + 3 piezas.

## Lo que hay hoy (medido el 2026-12-30 en `fcb1a50bd`)

- **Contar solo tu parte ya existe:** `GroupBridgeStatsAdjustment.swift` ajusta el gasto real a su neto y suprime las otras
  patas; en la web es `groupAdjustment` (`shared-core/src/logic/groups.ts`). Los saldos nunca lo leen. Se extiende esa pieza,
  no se crea otra al lado: la leen 63 ficheros de la app.
- **Una devolución ya resta** en categorías, Panel y Estadísticas (`.claude/rules/ingreso-gasto.md`), pero en el mes en que
  llega. Y no hay forma de crear una desde el formulario: Ingreso solo ofrece categorías de ingreso.
- **El presupuesto la suma** (visto en el simulador: S/ 461 en vez de S/ 291). Es la pieza 0.
- **«Mi parte»** (menú «···» de Nuevo registro) guarda S/ 15 y a la Visa le faltan S/ 85.
- **La Bandeja ya recibe los yapes** (`BankNoticeRules.swift`) como ingreso. `InboxMatchLogic` solo une mismo signo.
- **Dividir una boleta** calcula quién debe, pero «Registrar mi parte» solo guarda tu parte.

## Reglas

1. **Unión:** el gasto y sus devoluciones comparten un identificador nuevo, `refundBagID` (patrón de `transferPairID`).
   No se enlaza por `syncID`: puede faltar en iCloud. No se reusa `metaRef`: el gasto ya puede llevar «uso:».
2. **Lo esperado:** `expectedRefundAmount` en el gasto. Vacío = no espera nada. «Ya no espero lo que falta» lo vacía en A.
3. **La devolución es un registro real:** positivo, en la cuenta donde llegó y con la subcategoría del gasto, para que una
   versión anterior la reste en la categoría correcta.
4. **Estadísticas:** gasto efectivo = gasto menos devoluciones, en la **fecha del gasto**. Las devoluciones enlazadas se
   suprimen. Se buscan por `refundBagID` en todo el historial, no solo en el período visible.
5. **Saldos:** nunca leen la unión. La Visa baja S/ 100 y cada yape sube su cuenta el día que llega.
6. **Otra moneda:** se convierte con el cambio del día en que llegó.
7. **De más:** se avisa. Si supera el gasto, la categoría queda a favor, como hoy.
8. **Eliminar el gasto** con devoluciones pregunta: solo el gasto (quedan como ingreso, subcategoría «Reembolsos») o todo.
   Eliminar una devolución devuelve ese monto al gasto. «Quitar de este gasto» la deja como ingreso.
9. **Si cambia la categoría del gasto**, sus devoluciones la siguen. También en la edición múltiple.
10. **Unión huérfana** (el gasto aún no llegó por la nube): la devolución resta por su cuenta y no se borra nada.
11. No se puede enlazar una transferencia, un préstamo, un gasto de grupo ni un ajuste de saldo.

**Versiones anteriores.** No ven la unión: la devolución resta en el mes en que llega y su presupuesto la suma. Al editar una,
no deben borrar los campos nuevos; se comprueba en la pieza 1.

## Piezas (de unas 2 h cada una)

0. **Presupuestos con signo (YAL-915, sin esperar el voto).** `BudgetsViewModel.swift` (l. 732, 797 y 962),
   `shared-core/src/logic/budgets.ts` (l. 207 y 215), `webapp/src/worker/lecturas/presupuestos.ts` (l. 494-496) y sus pruebas.
   Revisar los demás que calculan con ello: `WidgetDataCache.swift`, `BudgetAlertService.swift`,
   `FinancialScoreCalculator.swift`.
1. **Guardar y sincronizar la unión.** `TransactionItem.swift`; en `Yala/Services/CloudSync/`: `SyncCapability.swift` (v20),
   `EntityEmissionMap.swift`, `EntityApplyMap.swift`, `DeltaEmitter.swift`, `CloudSyncEngine.swift`,
   `AccountLinkReemit.swift`; `capability_manifest.json`, los cuatro `Cloudkit Schemas/yala*.ckdb` y el SQL en `qa/cloud/`.
   Subir el esquema de iCloud a producción es paso de release. Orden: SQL, gateway, app y web (despliega Dan).
2. **El cálculo.** `GroupBridgeStatsAdjustment.swift`, `Yala/App/Logic/Devoluciones/BolsaDelGastoLogic.swift` (nuevo) y
   `Yala/Services/DevolucionesService.swift` (nuevo: enlazar, quitar, cerrar, eliminar), `TransactionService.swift`,
   `RecordPendingDeletion.swift`, `RecordBulkEditUndo.swift`.
3. **Detalle del gasto.** `TransactionDetailSheet.swift`, una hoja «Añadir devolución» y otra para eliminar en
   `Yala/App/Views/Records/Devoluciones/` (nueva).
4. **Bandeja.** `InboxDraftRowView.swift`, `InboxView.swift`, `InboxDraftEditSheet.swift`, `DraftService.swift` y una lógica
   de sugerencia nueva: gastos de los últimos 30 días que esperan dinero primero, después por monto que quepa. Siempre
   pregunta; nunca enlaza sola. Guardar varios a la vez no enlaza salvo con «Añadir los 3 a…».
5. **Registros y Nuevo registro.** `RecordRowView.swift`, `RecordRowContextMenu.swift`, `NewTransactionView.swift`,
   `NewTransactionViewModel.swift`: «Faltan S/ 25.00», «Devolución de…» y «Me van a devolver».
6. **Mover el dinero de sitio.** Exportar, importar y migraciones de cuenta: `TransactionsExportService.swift`,
   `TransactionCSVImportService.swift`, `AccountRemovalService.swift`, `OrphanedRecordsService.swift`.
7. **Servidor y web, leer igual.** `shared-core/src/logic/groups.ts`, `stats.ts` y `summary.ts`, `shared-core/src/toolCore.ts`
   y las lecturas de `webapp/src/worker/lecturas/`. **Sale con la pieza 2 o antes**: si no, app y web dan cifras distintas.
8. **Web, añadir devoluciones.** `Registros.tsx`, `FilaRegistro.tsx`, `BandejaDetalle.tsx`, `Apuntar.tsx`,
   `escrituraMovimientos.ts` y `escrituraBandeja.ts`.
9. **Yala IA y conector.** `FullFinancialContextBuilder.swift`, `gateway/src/ai/tasks.ts`, `mcp/src/writeTool.ts`: «Ana me
   yapeó 30 del delivery» propone el gasto y la persona confirma.

**Solo B:** «Mi parte» registra el pago completo (`SplitCalculatorSheet.swift`, `NewTransactionViewModel.swift`) y el cálculo
descuenta lo que falta mientras no se cierre.
**Solo C:** la pieza de B, elegir personas con `CompartidoPersonFlow.swift` y unir cada yape con la persona en la Bandeja.
Antes hay que resolver que Compartido hoy pide cuenta de Yala.

Cada pieza con textos los lleva en los 16 idiomas y añade su fragmento en `qa/coverage/<area>/`.

**Después, si se quiere:** que «Dividir una boleta» guarde el pago completo y espere las devoluciones.

## Cómo se sabe que está bien

- S/ 100 y yapes de 30, 30 y 25: la categoría pasa por 100, 70, 40 y 15 en Panel, Estadísticas, presupuesto, widget, web y
  Yala IA. Ingresos no se mueve, la Visa debe S/ 100 más y la cuenta sueldo sube S/ 85.
- Un yape de enero baja diciembre y sube el saldo en enero.
- US$ 7.00 a 3.50 devuelven S/ 24.50 y faltan S/ 0.50.
- Eliminar el gasto, eliminar una devolución y quitarla dejan los saldos como dice la regla 8.
- Con dos dispositivos, uno en la versión anterior, editar en el viejo no rompe la unión.
- Un gasto sin devoluciones da exactamente las cifras de hoy.
