---
id: 2026-11-27-eficiencia-9-nota-de-salud-curva-y-foto
status: done
priority: medium
area: "performance, panel, widgets"
created: 2026-11-27
updated: 2026-11-28
source: "decisión de Jürgen del 27-nov-2026, 18:32 Lima (lotes del fin de semana antes de lanzar 2.3); lo que dejó fuera Eficiencia 8 (tickets/done/2026-11-27-eficiencia-8-calculadoras-y-carga-panel.md)"
---

# La nota de salud, la curva de saldo y la proyección de la foto dejan de trabar el Panel

Con 16.004 movimientos en el iPhone 14 quedaban, tras Eficiencia 8, tres bloques sin ceder el hilo: la nota de salud del
Panel (saldo de la cobertura 204 ms, cuentas en rojo 140 ms), la curva de saldo (hasta 181 ms) y la proyección de la foto
de los widgets (153 ms).

## Qué se hizo

- **Nota de salud**: el saldo de la cobertura de Compromisos y las cuentas en rojo se suman en pasos de 1.024 movimientos
  dentro de `FinancialScoreCalculator.plan`; el Panel ya cede entre paso y paso. `calculate` recorre los mismos pasos.
- **Curva de saldo**: `TrendDataProcessor.fillBalanceBuckets` lee cada movimiento una vez y reutiliza la clave del día.
  No cede el hilo: para eso hace falta cambiar sus tres llamadas en `PanelViewModel.swift` (pendiente).
- **Proyección de la foto**: `ProjectedFlowBuilder.build` se arma en tres etapas (`ArmadoPorEtapas`), una por vuelta de la
  foto; el Panel cede también entre ellas. `toca:` ampliado a `ProjectedFlowBuilder.swift` por decisión del bot dueño.
- Paridad contra copias congeladas del código previo, ocho mutantes en rojo (`YalaTests/Eficiencia9NotaCurvaYFoto/`).

## Resultado (simulador; el iPhone 14 estaba ocupado por otra sesión)

Nota: tramos de 8-14 ms (antes 127-168 ms de una vez). Curva «Este mes»: ~160 → ~95 ms (-40 %; ~105 ms estimados en el
iPhone, no baja de 50). Proyección: 156-194 ms de una vez → etapas de 21-30 / 21-27 / 104-113 ms (en el iPhone, ~29 / ~23 /
~58 ms estimados). Informe: `docs/qa/rendimiento-iphone14-2026-11-26/despues-eficiencia-9-nota-curva-y-foto/`.

## Fuera

- La curva cede el hilo solo si el Panel la llama con su cesión: tres llamadas a `TrendDataProcessor.processTrendData` en
  `PanelViewModel.swift` (curva y comparación con el período anterior). Ese fichero lo editaba otra sesión.
- La tercera etapa de la proyección (~58 ms) es el motor del mes (`FlujoMotorMes`): partirla es otro encargo.
- Falta medir en el iPhone 14 cuando el candado lo permita.
