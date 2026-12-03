---
id: 2026-12-03-solo-gastos-signo-en-huerfanos-y-recurrente
status: backlog
priority: low
area: solo-gastos
created: 2026-12-03
updated: 2026-12-03
source: hallazgo del lote E de la auditoría Solo gastos 2.4 (2026-12-03-solo-gastos-lote-e-pulido)
card: tablero-solo-gastos-dos-sitios-que-aun-pintan-el-7qth
---

# «Solo gastos»: dos sitios que aún pintan el gasto con «-»

El lote E quitó el signo menos de los gastos en Registros, Bandeja, Pagos planificados, el detalle de cuenta y el
detalle de registro. Quedan dos sitios fuera de su alcance que pintan el importe tal cual:

- La hoja de registros huérfanos de una cuenta (`OrphanedRecordsSheet`, `AmountText(value: record.amount, …)`).
- La cabecera de «Hacer recurrente» del formulario de registro (`RecurringQuickSheet.amountText`).

**Hecho cuando:** con el modo, ninguno enseña «-» en un gasto; sin el modo, igual que hoy. Pasar los dos por
`SoloGastosPulidoLogic.shownAmount` y sumarlos a `SoloGastosPulidoWiringTests`.
