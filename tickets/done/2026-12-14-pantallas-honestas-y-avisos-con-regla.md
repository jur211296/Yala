---
id: 2026-12-14-pantallas-honestas-y-avisos-con-regla
status: done
priority: medium
area: "statistics, planning, cash-flow, budgets"
created: 2026-12-14
updated: 2026-12-14
card: YAL-440
source: "Encargo del 14-dic-2026 (lote de cinco: YAL-440, YAL-130, YAL-61, YAL-62, YAL-444)"
---

# Pantallas que dicen «sin datos» cuando no pudieron leer, y avisos de presupuesto contra tu regla

## Qué vivía el usuario

1. **Estadísticas (YAL-440).** Con la lectura de los registros fallida, Registros decía «No pudimos cargar tus registros»
   pero Resumen enseñaba S/ 0.00 y «Sin datos aún»; Tendencias y Distribución, igual.
2. **Metas (YAL-130).** Si leer las metas fallaba, la pantalla decía «Sin metas»: quien tenía metas creía que se habían
   borrado.
3. **Salud financiera (YAL-61).** «Presupuestos excedidos» medía contra el monto escrito de respaldo; con un presupuesto
   «20 % de lo que ganas» no coincidía con lo que se ve en Planificación.
4. **«A punto de pasarte» (YAL-62).** El aviso y la tarjeta del detalle decían y medían el monto de respaldo, no el
   límite del mes.
5. **Gastos no considerados (YAL-444).** No se podía ver en qué se gastó el monto de una subcategoría antes de decidir
   si meterla al flujo.

## Qué cambió

1. `DetailContainerView` pinta el error de Registros (`RecordsLoadErrorState`, con «Reintentar») en Resumen, Tendencias
   y Distribución cuando la lectura falló y no hay movimientos en memoria (`DetailContainerViewModel.showsTransactionsLoadError`).
2. `MetasServicio.Lectura.leyoMal`: una lectura que lanza lo dice; `MetasListView` enseña «No pudimos cargar tus metas»
   con «Reintentar». Dos textos nuevos en los 16 idiomas (`Metas24.strings`). Seam `-uitest-metas-load-fails`.
3. `FinancialScoreAlertsLogic.overBudgets` mide contra `LimiteDelPresupuesto.delPeriodo`.
4. `AvisosInteligentesMotor` evalúa y escribe el aviso con el límite del mes; `SugerenciaPresupuestoTarjeta` usa
   `LimiteDelPresupuesto.enCurso` para «a punto» y para «Ajusta el límite a lo real».
5. Cada fila de «Gastos no considerados» abre sus registros del mes (`CashFlowOthersRecordsView`, que reusa
   `FlujoDetalleLineaRegistrosView` y `RecordRowView`; lógica en `FlujoOtrosRegistros`). El + sigue aparte.

## Pruebas

- Unit: `YalaTests/PantallasHonestas1412/` (Pantallas honestas, Avisos contra tu regla, Flujo · registros de una fila).
- XCUITest: `YalaUITests/PantallasHonestas1412/PantallasHonestasUITests` (4 casos, con capturas).

## Cierre

### Saltado o asumido sin preguntar
- Sin capturas del «antes»: el estado de antes está descrito y lo fijan las pruebas (con el código viejo, `excedidos`
  sale vacío y el aviso dice 700).
- La lista de una fila suma lo real y lo fechado; si la fila suma además pagos planificados pendientes o lo proyectado
  por sus fijos, eso no es un registro y no sale (lo dice el título «Total: …» de la lista).
- Se añadió un chevrón a la fila tocable de «Gastos no considerados» para que se note que se abre.

### Decidido sin consultar
- Error de Estadísticas: mismo patrón y textos que Registros (decisión de Frank en el encargo).
- Metas: dos textos nuevos («No pudimos cargar tus metas» / «Algo salió mal al leerlas…») porque los de Registros hablan
  de «registros» y en masculino.
- Toca ampliado: `MetasServicio.swift`, `UITestHooks.swift`, `L10n+Metas24.swift`, los 16 `Metas24.strings`,
  `SugerenciaPresupuestoTarjeta.swift`, `CashFlowProjectionCalculator.swift` (la fila lleva su partida),
  `CashFlowTableView.swift` (pasa los registros a la hoja), `FlujoOtrosRegistros.swift` y `CashFlowOthersRecordsView.swift`
  (nuevos), `YalaUITests/PantallasHonestas1412/` y `qa/coverage/`.
- `YalaUITests/PresupuestosIAAvisos/PresupuestosIAAvisosUITests.swift`: `test_bandeja_avisoAPunto` estaba en rojo desde
  que los avisos pasaron a su chip de la Bandeja (otro PR del 14-dic); ahora toca el chip «Avisos» antes de buscar la
  tarjeta. Salió en el gate de este lote.

### Lección
- Un estado vacío que también sale cuando la lectura falla miente; antes de pintar «sin X», la lectura tiene que poder
  decir «no pude leer».

### Encontrado (no se tocó)
- `PresupuestosIADatos.ajuste` compara la sugerencia de ajuste contra `budget.limitAmount`: con un presupuesto por regla,
  «Ajusta el límite a lo real» se decide contra el respaldo. Pide decidir qué significa «ajustar» una regla.
- `MetaDetailView` y las hojas de Metas no distinguen la lectura fallida (pintan vacío); solo la lista se arregló.
