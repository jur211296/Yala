---
id: 2026-12-29-rendimiento-lote-4
status: backlog
priority: medium
area: "reports, performance"
created: 2026-12-29
updated: 2026-12-31
source: Análisis de rendimiento en el iPhone 14 (YAL-845).
toca: Yala/App/Views/Reports/FinancialReportView.swift, Yala/App/Views/Reports/ReportComparisonViews.swift, Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift, Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift, Yala/App/Logic/ComparativeLabelsLogic.swift, Yala/App/Logic/PrediccionGasto/PrediccionGastoEntrada.swift, YalaTests/, qa/coverage/
---
# Reportes: entrar a Flujo de caja y a Comparativa se siente lento

**Decidido por Jürgen (30-dic-2026).** Los seis arreglos de fluidez se hacen en dos sesiones. Este va en la segunda sesión, con los otros cuatro (lotes 3 a 6).

**Qué ve la persona.** Flujo de caja enseña una ruedita sobre la pantalla vacía unos 0,6 s. Comparativa se queda parada un momento antes de aparecer.

La medición: `docs/rendimiento/2026-12-29-iphone14/` (iPhone 14, iOS 27.2, Yala Dev en Release-Dev, 3.100 movimientos de muestra, 29-dic-2026, todo por Wi-Fi). Las cifras son «peor congelamiento» del hilo principal.

**Medido.** Flujo de caja, entrar: 473 ms (la 2.3.1 daba 381) y 973 ms ocupados en total; desplazar, 58 cuadros por segundo y ningún tirón. Comparativa, entrar: 232, 246, 459 y 501 ms (la 2.3.1 daba 477).

**Causas (trazas `con2-flujo-de-caja`, `con3-comparativa` y `con4-comparativa`).**
- **Comparativa:** el nombre del período comparado se arma de nuevo cada vez que se lee (`FinancialReportView.comparedPeriodName`, `:334`), y la tabla lo lee tres veces y el del período en curso una por cada fila (`:362-371`). Cada lectura crea un `DateIntervalFormatter` (`ComparativeLabelsLogic.swift:144`). Son ~78 ms al entrar y ~33 al irse.
- **Flujo de caja:** el pronóstico del mes (`CashFlowMonthDetailView.cargarPrediccion`, `:457`) corre de una vez en el hilo principal, ~60-80 ms, durante la entrada.

**Descartado: el vidrio de los botones de Comparativa.** Quitarlo de `ReportComparisonViews.swift:148` y `GroupingChipsBar.swift:63` baja las actualizaciones de SwiftUI por cuadro de 44 a 34, pero al desplazar da lo mismo: 54,6 y 56,1 cuadros por segundo con vidrio, 56,8 y 57,2 sin él; 3-4 tirones de hasta 33 ms en los dos lados (batería 6-2 %). No hace falta tocarlo por fluidez.

**Propuesta.** Los dos nombres se calculan una vez por `body` y se pasan a las filas, con el formateador guardado por idioma. El pronóstico del mes va por tramos (`CesionDelHilo`) y llega después de la tabla.

**Listo cuando**, en el iPhone 14 con la misma semilla y mediana de 3: entrar a Flujo de caja y a Comparativa ≤ 300 ms, y los textos de los períodos no cambian en los 16 idiomas (tests actuales en verde).

## Estado (31-dic-2026)

**Código hecho y probado, sin medir en el iPhone 14** (YAL-913): el teléfono estuvo `unavailable` toda la sesión. El ticket sigue en backlog hasta tener las cifras.

**Qué cambió.** Los dos nombres se calculan una vez por pasada y se pasan a las filas, con el formateador guardado por idioma. El pronóstico del mes se calcula por tramos y llega después de la tabla.

**Falta.** En el iPhone 14, mediana de 3: entrar a Flujo de caja y a Comparativa ≤ 300 ms. Todo listo para correrlo: `docs/rendimiento/2026-12-30-arreglos-resto/scripts/medir.sh`, con las dos builds en `~/Claude/entregas/2026-12-31-rendimiento-arreglos-resto/` de la Max (`antes/` y `despues/`). La card de la medición es YAL-952.
