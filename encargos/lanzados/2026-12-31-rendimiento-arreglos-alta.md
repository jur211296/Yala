Yala
# Arreglar la fluidez de Presupuestos y Estadísticas en el iPhone 14
---
card: YAL-912
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
pruebas-pesadas: si
depende: Yala/paridad4-presupuestos-metas, Yala/paridad3-estadisticas-reportes, Yala/paridad4-gasto-comercio, Yala/paridad4-registros, Yala/arreglo-pr-1804-conflicto-1
toca: Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift, Yala/App/Logic/PrediccionGasto/PrediccionGastoVistas.swift, Yala/App/Logic/PrediccionGasto/PrediccionGastoEntrada.swift, Yala/App/Logic/PresupuestosIA/PresupuestosIADatos.swift, Yala/App/Logic/PresupuestosIA/HistoriaDelPresupuesto.swift, Yala/App/Views/Statistics/DetailContainerView.swift, Yala/App/Views/Statistics/Components/StatisticsLoadingSkeleton.swift, Yala/App/Views/Statistics/StatsHeroView.swift, Yala/App/Views/Statistics/CategoriesTabView.swift, Yala/App/Views/Statistics/TrendsTabView.swift, Yala/App/ViewModels/StatisticsRecalculation.swift, Yala/Services/FilterService.swift, Yala/App/Logic/RecalculoPanel/CesionDelHilo.swift, YalaTests/RendimientoArreglosAlta/, tickets/backlog/2026-12-29-rendimiento-lote-1.md, tickets/done/2026-12-29-rendimiento-lote-1.md, tickets/backlog/2026-12-29-rendimiento-lote-2.md, tickets/done/2026-12-29-rendimiento-lote-2.md, docs/rendimiento/2026-12-30-arreglos-alta/
---

## Contexto

Escrito el 2026-12-30 a las 08:50 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4, con prioridad alta. Card YAL-912.

La medición de fluidez en el iPhone 14 de QA (29-dic-2026, PR #1788, card YAL-845, ya en `2.4`) dejó seis tickets de arreglo. Jürgen aprobó el 30-dic-2026 a las 08:45 (hora de Lima) encolarlos en dos sesiones. Esta es la primera, con los dos de prioridad alta:

- `tickets/backlog/2026-12-29-rendimiento-lote-1.md`: **Presupuestos: entrar congela casi un segundo y la lista sale vacía.** Entrar mide 849 y 885 ms (en la 2.3.1, 327 y 356 ms). Causas: «Cierras en ~S/…» de cada fila se calcula dentro del `body` (`PrediccionGastoVistas.swift`, lee en `PrediccionGastoEntrada.cargar`), y la propuesta de la burbuja de la Gota (`PresupuestosParaTiView.buscarPropuesta`, `PresupuestosIADatos.swift`, `HistoriaDelPresupuesto.swift`). La lista no enseña nada mientras `hasLoadedOnce` es falso (`BudgetsListView.swift`).
- `tickets/backlog/2026-12-29-rendimiento-lote-2.md`: **Estadísticas: el título parpadea al entrar y cambiar de período congela Distribución.** Volver a «Este mes» en Distribución mide 792 ms. Causas: el esqueleto trae su propio título y sale con fundido (`DetailContainerView.swift`); `performCalculation` y `FilterService.filterForTrends`; `StatsHeroView.computeMoney`; en Tendencias, `filterForTrends` corre una vez por tarjeta (`TrendsTabView.swift`).

El informe, los datos y los scripts están en `docs/rendimiento/2026-12-29-iphone14/` (`index.html`, `datos/`, `scripts/`). Lee los dos tickets y el informe antes de tocar código. Las cifras son «peor congelamiento» del hilo principal, con 3.100 movimientos de muestra.

La otra sesión, «Arreglar la fluidez al guardar, en Reportes, Panel, grupos y la Gota» (card YAL-913), hace los lotes 3 a 6 y espera a que esta termine, porque el lote 4 también puede tocar `PrediccionGastoEntrada.swift`.

## Qué se pide

1. **Arregla el lote 1** siguiendo su propuesta, o una mejor si la medición lo justifica: la lista se pinta sin esperar la predicción y «Cierras en ~S/…» llega después, con su línea reservada para que nada salte, calculado por tramos (`CesionDelHilo`, en `Yala/App/Logic/RecalculoPanel/`) y no en el `body`; las dos lecturas comparten los movimientos; la burbuja sale una sola vez, con su texto definitivo; mientras carga, esqueleto (`yalaSkeleton`) en vez de vacío.
2. **Arregla el lote 2** siguiendo su propuesta, o una mejor: el título de Estadísticas queda fuera del fundido y visible desde el primer cuadro; un solo filtrado por pasada, compartido por las tarjetas; «Tu dinero hoy» y lo que quede, por tramos.
3. **Mide cada arreglo antes y después en el iPhone 14 de QA** (UDID `00008110-001A35A6267A401E`, conectado a la Mini). Si la sesión corre en la Max, llega al teléfono por DeviceMCP o por Wi-Fi, como hizo la medición. Usa los scripts de `docs/rendimiento/2026-12-29-iphone14/scripts/` (`lanzar.sh`, `grabar.sh`, `ruta.py`, `analizar.py`, `parpadeos.py`), la misma semilla de 3.100 movimientos, Yala Dev en Release-Dev con `-uitest-movimiento`, y mediana de 3 repeticiones. Mide el «antes» sobre la base actual antes de cambiar código. Anota junto a cada cifra la hora, si fue por cable o Wi-Fi y la batería. Antes de usar el teléfono, mira `python3 ~/.claude/hooks/candado_dispositivo.py estado`; si está ocupado, avanza con otra parte y no reintentes en bucle. Al terminar, libéralo.
4. **Simuladores.** Se permite un segundo simulador, con tope de 2 en la Max y 1 en la Mini. El simulador sirve para preparar o reproducir; sus cifras no reemplazan las del iPhone. Sigue el orden: limpiar, compilar con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar, apagar. Compila una vez con `build-for-testing` y corre las pruebas filtradas con `test-without-building`; la suite completa, una sola vez antes del PR.
5. **Pruebas.** Las pruebas nuevas van en `YalaTests/RendimientoArreglosAlta/`. Los montos previstos de Presupuestos y las cifras de Estadísticas no cambian: los tests actuales siguen en verde.
6. **Tickets.** Si un lote queda terminado, muévelo con `git mv` de `tickets/backlog/` a `tickets/done/`, con `status: done` y una breve resolución con las cifras de antes y después. Si queda a medias, déjalo en backlog con una nota de lo hecho.
7. **Entrega.** Arranca ya sobre `origin/2.4`. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Abre un solo PR hacia `2.4` con `Part of YAL-912` en el cuerpo y déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).
8. **Cierre visual.** Un único artifact visual de Claude, en español neutro latinoamericano, con el antes y el después de cada arreglo: cifras, capturas o cuadros del vídeo del iPhone 14 (el parpadeo del título, la lista vacía de Presupuestos) y el veredicto frente al criterio de cada ticket. Nada de Markdown ni PDF como entregable. Revisa cada imagen: sin textos encimados ni cortados, y sin notificaciones personales. Guarda la copia, los datos y lo que agregues a los scripts en `docs/rendimiento/2026-12-30-arreglos-alta/`; las trazas `.trace` quedan fuera del repo.
9. **Tamaño.** Apunta a unas 2 horas. Si pasas de 5 compactaciones, cierra con un PR parcial de lo que esté estable y deja un encargo de continuación en «lista para lanzar».
10. **Preguntar, no saltar.** Si algo del encargo no se puede hacer, si una cifra no llega a la meta o si hay que decidir algo de producto, pregunta con `preguntar-bot`, dando 2 o 3 opciones y tu recomendación; no lo saltes ni lo asumas.

## Qué NO hay que tocar

- **Qué pasa al tocar una gráfica.** Jürgen todavía no eligió entre las propuestas A, B y D para explorar los gastos tocando las gráficas. En Estadísticas y Distribución solo cambias rendimiento y el parpadeo del título: no cambies ni implementes nada de lo que ocurre al tocar una gráfica, una fila o una leyenda (resaltar, filtrar o bajar de nivel). Conserva lo que existe hoy.
- **Sin cambios de diseño.** Si un arreglo necesita cambiar cómo se ve o se comporta algo para la persona, no lo construyas: déjalo como propuesta en el artifact, con opciones y recomendación.
- **No uses el iPhone personal de Jürgen** ni datos reales; solo el iPhone 14 de QA y datos de muestra.
- Los lotes 3 a 6, la web, `gateway/`, `mcp/` y cualquier otro ticket fuera del `toca`. No despliegues nada.

## Cómo se sabe que está bien

- **Lote 1**, en el iPhone 14 con la misma semilla y mediana de 3 entradas: peor congelamiento al entrar a Presupuestos ≤ 350 ms; en el vídeo no hay ningún cuadro con la lista vacía y la burbuja no cambia de texto. Los montos previstos no cambian (test).
- **Lote 2**, en el iPhone 14 con la misma semilla y mediana de 3: ningún cambio de período en Distribución pasa de 400 ms, Tendencias entra en ≤ 300 ms, y en el vídeo de la primera entrada el título está en todos los cuadros. Las cifras no cambian (tests actuales en verde).
- Tocar una gráfica en Estadísticas y Distribución hace exactamente lo mismo que antes.
- El PR hacia `2.4` solo cambia rutas del `toca`, y el artifact muestra el antes y el después medidos en el iPhone 14.

## Cierre

Escribe la nota de cierre con el enlace al artifact y las cifras de antes y después. Cierra la card YAL-912 con `tablero cerrar --evidencia <carpeta>`, enlazando el PR y el artifact.

El resumen de cierre trae las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Al cerrar, apaga y limpia los simuladores que usaste y borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen. Termina con `/cerrar-total`.

## Paso 0 — decisiones

- **iPhone 14 de QA sin conexión (contestado, opción A, 31-dic 09:53).** Se avanza con código, pruebas en simulador y la build de «antes» ya compilada sobre `9802bdd3b`. Las cifras del simulador no sustituyen a las del teléfono. Sin el antes y el después medidos ahí, el criterio no se da por cumplido y la medición queda anotada como pendiente.
- **Build de «antes»:** copia de `origin/2.4` fuera del repo, Release-Dev optimizada con `DEBUG` (la semilla y `-uitest*` solo existen ahí), igual que la medición del 29-dic.
- **Montos y cifras:** ninguna regla de cálculo cambia. Las variantes por tramos usan las mismas funciones que las de una vez, y un test compara las dos.
- **Tocar una gráfica, una fila o una leyenda:** no se toca nada de ese código.
- **Sin cambios de diseño:** lo que pida cambiar cómo se ve algo va como propuesta al artifact.

### Decidido sin consultar

- Seguir con la opción A mientras el iPhone 14 no aparece: código, pruebas y build de «antes», sin cerrar como terminado sin las dos medidas en ese teléfono.
- Cierre con PR parcial: entra el código de los dos lotes. La medición en el iPhone 14 pasa a un encargo de continuación y los dos tickets siguen en backlog.
- Suite completa una vez. El único rojo se arregló en el código y se repitieron las 84 suites afectadas, no la suite entera.
