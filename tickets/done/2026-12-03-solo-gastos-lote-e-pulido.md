---
id: 2026-12-03-solo-gastos-lote-e-pulido
status: done
priority: medium
area: solo-gastos
created: 2026-12-03
updated: 2026-12-03
source: encargo 2026-12-03-solo-gastos-e-pulido (lote E de la auditoría 2.4: K1, K2, C3 y K4)
card: tablero-solo-gastos-lote-e-pulido-signo-menos-te-pig6
---

# «Solo gastos»: pulido (signo menos, textos, pesos y VoiceOver)

## Qué cambia para quien usa el modo

- **Sin «-» en los gastos**: filas y total del día de Registros, Últimos registros del Panel y del detalle de cuenta,
  Bandeja, Pagos planificados (lista y línea de tiempo), el detalle de un registro y la hoja «Ya lo pagué». Ingresos,
  transferencias y ajustes conservan su signo.
- **Pagos planificados** dice «Sin pagos pausados» (antes «Sin ingresos ni pagos pausados»).
- **Salud financiera** enseña el peso real de cada parte: Presupuestos 40 %, Compromisos 35 %, Ritmo 25 % (antes
  32/28/20, que no sumaban 100 sin la parte de ahorro).
- **VoiceOver** lee el «?» de Tendencias como «Tendencia de gastos».
- Sin el modo, nada cambia.

## Evidencia

- Capturas: `capturas/2026-12-03-solo-gastos-e-pulido/antes.png` y `capturas/2026-12-03-solo-gastos-e-pulido/despues.png`; el resto en
  `~/Claude/entregas/2026-12-03-solo-gastos-e-pulido/evidencia/`. El «antes» son las capturas de la auditoría.
- Pruebas: `YalaTests/SoloGastosPulido` (cada regla en los dos modos, los 16 idiomas y el cableado de cada pantalla).

## Hallazgos que salieron (ticket propio)

- `2026-12-03-solo-gastos-signo-en-huerfanos-y-recurrente`
