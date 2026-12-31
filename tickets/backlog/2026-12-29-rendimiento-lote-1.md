---
id: 2026-12-29-rendimiento-lote-1
status: backlog
priority: high
area: "planning, performance"
created: 2026-12-29
updated: 2026-12-31
source: Análisis de rendimiento en el iPhone 14 (YAL-845).
toca: Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift, Yala/App/Logic/PrediccionGasto/PrediccionGastoVistas.swift, Yala/App/Logic/PrediccionGasto/PrediccionGastoEntrada.swift, Yala/App/Logic/PresupuestosIA/PresupuestosIADatos.swift, Yala/App/Logic/PresupuestosIA/HistoriaDelPresupuesto.swift, YalaTests/, qa/coverage/
---
# Presupuestos: entrar congela casi un segundo y la lista sale vacía

**Decidido por Jürgen (30-dic-2026).** Los seis arreglos de fluidez se hacen en dos sesiones. Este va en la primera sesión, con los dos de prioridad alta (lotes 1 y 2).

**Qué ve la persona.** Toca «Presupuestos», aparece el encabezado con la pantalla vacía unos 0,7 s (0,72 s en el vídeo), la burbuja de la Gota cambia de texto en ese rato y después salen los presupuestos de golpe.

La medición: `docs/rendimiento/2026-12-29-iphone14/` (iPhone 14, iOS 27.2, Yala Dev en Release-Dev, 3.100 movimientos de muestra, 29-dic-2026, todo por Wi-Fi). Las cifras son «peor congelamiento» del hilo principal.

**Medido.** Entrar: 849 y 885 ms. En la 2.3.1, con los mismos 3.100 movimientos, 327 y 356 ms: es una regresión de la 2.4.

**Causa, en la traza `con3-presupuestos` (Time Profiler).**

| Trabajo en el hilo principal | Costo | Dónde |
|---|---|---|
| «Cierras en ~S/…» de cada fila, calculado dentro del `body` | ~202 ms | `PrediccionGastoVistas.swift:393` y `:449`; lee en `PrediccionGastoEntrada.cargar` (`:193`) |
| La propuesta de la burbuja («Te propongo S/…») | ~182 ms | `PresupuestosParaTiView.buscarPropuesta` (`:132`), `PresupuestosIADatos.swift:69`, `HistoriaDelPresupuesto.swift:48` |

La predicción llegó con la 2.4, lote 1 (9-dic) y la burbuja con la mascota (15-dic, `a5c4be7ad2`). La lista no enseña nada mientras `hasLoadedOnce` es falso (`BudgetsListView.swift:298`): estaba pensado para un cuadro y hoy dura casi un segundo. Las animaciones nuevas no intervienen.

**Propuesta.**
1. La lista se pinta sin esperar la predicción; «Cierras en ~S/…» llega después, con su línea ya reservada para que nada salte. Se calcula por tramos (`CesionDelHilo`), no en el `body`.
2. Las dos lecturas comparten los movimientos: hoy cada una lee meses por su cuenta.
3. La burbuja sale una sola vez, con su texto definitivo.
4. Mientras carga, esqueleto (`yalaSkeleton`) en vez de vacío.

**Listo cuando**, en el iPhone 14 con la misma semilla y mediana de 3 entradas: peor congelamiento ≤ 350 ms (la cifra de la 2.3.1), en vídeo no hay ningún cuadro con la lista vacía y la burbuja no cambia de texto. Los montos previstos no cambian (test).

## Estado al 31-dic-2026 (YAL-912): código hecho, falta medir en el iPhone 14

El arreglo está en la app, pero **el criterio no está cumplido**: el iPhone 14 de QA estuvo sin conexión en la Max y en la Mini toda la sesión, y las cifras del simulador no lo sustituyen. Por eso el ticket sigue en backlog.

**Hecho.** La lista se pinta sin esperar la predicción; «Cierras en ~S/…» llega después en su línea reservada, por tramos; la predicción y la propuesta comparten una sola lectura; la burbuja sale una vez, con su texto definitivo; mientras carga, esqueleto. Los montos previstos y la propuesta son los de antes (`YalaTests/RendimientoArreglosAlta/PresupuestosPorTramosTests`).

**Visto en vídeo de simulador (no cuenta como medición).** Antes, la burbuja cambia de «Ajustes y presupuestos nuevos que te propone tu IA» a «Te propongo S/ 3,000.00…»; ahora sale una vez. No hay cuadros con la lista vacía: sale el esqueleto.

**Falta.** Peor congelamiento al entrar ≤ 350 ms, mediana de 3, y el vídeo, en el iPhone 14. Todo listo para correrlo: `docs/rendimiento/2026-12-30-arreglos-alta/scripts/medir.sh`, con las dos builds en `~/Claude/entregas/2026-12-31-rendimiento-arreglos-alta/` de la Max (`antes/` y `despues/`).
