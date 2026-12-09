Yala
# Tirones 2.3.1 · 8 — La proyección de lo no planificado se calcula en el hilo principal en cuatro pantallas
---
esfuerzo: high
cierre: cierra-sola
toca: Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift, Yala/App/ViewModels/PanelViewModel.swift, Yala/App/ViewModels/StatisticsViewModel.swift, Yala/App/ViewModels/CashFlowPlanViewModel.swift, Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift, YalaTests/, docs/rendimiento-2-3-1/
---

Sale de la verificación de los tirones en TestFlight (`docs/rendimiento-2-3-1/verificacion/README.md`, 6-dic-2026):
2.3.1 (2) en el iPhone 14 con la cuenta real (3.078 registros), Instruments en «todos los procesos» y el dSYM del archivo
de la subida.

## Medición que lo justifica

`ProjectedFlowBuilder.ArmadoPorEtapas.armarLoNoPlanificado()` → `planRemaining(_:occurrences:context:)` →
`CashFlowProjectionCalculator.calculate` ocupa ~145-157 ms del hilo principal **cada vez**, y aparece en cuatro sitios:

- **Panel, desplazar** (39-43 cps, sin cambio frente a la build 1): un congelamiento de 159 ms en plena lista es
  `PanelViewModel.scheduleRecalculation` → `calculateTrendProjection` → `ProjectedFlowBuilder.build`. El Panel
  recalcula mientras se desplaza; hay que averiguar qué lo dispara (la nube, el reloj, un `onChange`).
- **Volver del segundo plano** (4-7 congelamientos > 100 ms en 3 s): 155 muestras del mismo camino del Panel.
- **Estadísticas** (Resumen y Distribución): `StatisticsViewModel.calculateTrendData` → la misma proyección, 144-153
  muestras dentro de los congelamientos.
- **Flujo de caja, entrar** (peor 654 ms, antes 2,3 s): `CashFlowPlanViewModel.recalcularPorTramos` → la misma
  proyección, 146 muestras.

## Qué se pide

1. Medir en el simulador con el perfil de volumen cuánto tarda `planRemaining` y por qué (ocurrencias, conversión,
   `storedConversionIsMissing`, `isIncome` por registro).
2. Calcular la proyección una vez por versión de datos y compartirla entre pantallas, o sacarla del hilo principal
   (es lógica pura sobre una foto de los datos). Sin cambiar ninguna cifra: pruebas que fijen el resultado antes y después.
3. Que desplazar el Panel no dispare un recálculo: localizar el disparador y quitarlo, o diferirlo hasta que pare.
4. Repetir los tramos `panel`, `segundo-plano`, `estadisticas`, `flujo-de-caja` con `scripts/medir.sh` contra un
   TestFlight nuevo (o dejar el guion de device-QA si no hay subida).
