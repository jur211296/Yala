Yala
# Fluidez del scroll en el Panel y las pantallas más pesadas: medir, arreglar lo peor y proponer el resto
---
toca: Yala/App/Views/Panel/PanelView.swift, Yala/App/Views/Panel/Components/PanelWidgetsGrid.swift, Yala/App/Views/Panel/Components/PanelQuickActionsRow.swift, Yala/App/Views/Shared/TopPrimaryAction.swift, Yala/App/Views/Records/RecordsStandaloneView.swift, Yala/App/ViewModels/DetailContainerViewModel.swift, Yala/App/ViewModels/StatisticsRecalculation.swift, Yala/App/Logic/Calculators/FinancialScoreCalculator.swift, Yala/App/Logic/Calculators/LiveBalanceCalculator.swift, Yala/App/ViewModels/BudgetsViewModel.swift, Yala/App/Models/SessionState.swift, YalaTests/Fluidez
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Jürgen (2-dic) quiere la app lo más fluida posible. Lo que más le afecta es el **Panel**: es la pantalla que más usa y siente una lentitud mínima pero constante en cada scroll. Antes de esto, una sesión midió en el iPhone 14 (16.004 movimientos) si el flotante que aparece al bajar es el culpable. Informe completo en la rama `encargo/2026-12-02-analisis-flotante-vs-botones-hero` (`docs/analisis/flotante-vs-botones-hero/README.md`, con datos y scripts en esa carpeta) y artifact https://claude.ai/artifact/RKHgv11Wy2xQyTQufGRPSn. Léelo primero.

Hallazgos del informe a resolver:
1. Estadísticas › Resumen bloquea el hilo principal 4,5 s al entrar la primera vez: `FinancialScoreCalculator.calculateBudget` recorre los 16 k movimientos por cada presupuesto y tramo (`BudgetsViewModel.filterTransactions` 1,0–1,3 s y `Budget.spendingAccountIDs` 0,3 s). El Panel ya usa `IndiceFechasMovimientos`; Estadísticas no. Debe pasarlo, con test de paridad de la nota entre Panel y Resumen.
2. Cada entrada a Registros pierde ~0,4 s en `StatsHeroView.recalculateMoney` (`LiveBalanceCalculator.SumaSaldoVivo.sumar` y `Account.sumsInBalance`). Debe recibir la memoria de «Tu dinero hoy» como Estadísticas (`StatsMoneyTodayMemory`).
3. Registros: tirón de 117–133 ms cuando el flotante entra o sale, porque `computeTransactionDateRange()` se calcula dentro del `body` de `RecordsStandaloneView` (26 ms por repintado). Sacarlo del `body` o aislar el estado del flotante en una vista propia.
4. Cada cambio de pestaña 0,1–0,15 s en `SessionState.installAccountLinesSource`: medir por qué corre cada vez y arreglarlo si es barato.
5. Panel: en el barrido, A tuvo 2,21 tirones/s y 41,6 % del hilo ocupado al bajar rápido (B, sin la fila: 0,79 tirones/s y 38,7 %), y ~1 fotograma perdido cada vez que el flotante entra o sale. Esto es lo que Jürgen siente.

## Qué se pide
**Suma al lote:** la card «Al entrar, el Panel se queda ~20 s en el esqueleto (iPhone 14)»: encuentra la causa con el perfil, arréglala y mídela antes y después. Enlázala y ciérrala con evidencia.
**A. Panel primero.** Haz un perfil específico del scroll del Panel en el iPhone 14 (Time Profiler + Hitches con la data pesada y también con una data normal de ~1.000 movimientos): qué widgets, qué cálculos y qué cambios de estado se disparan por fotograma al bajar y subir (gráfica de saldo, tarjetas, carrusel, widgets, `onScrollGeometryChange`, vidrio/blur, sombras, imágenes). Ordena lo encontrado de peor a menos peor y **arregla lo peor que quepa en esta sesión**, con medición antes y después. Lo que no quepa, propónlo con su solución, costo (S/M/L) y ganancia esperada medida o marcada como inferida.
**B. Los cuatro hallazgos de arriba**, en el orden dado, con test y medición antes y después.
**C. Busca el resto de pantallas con problemas peores** (Presupuestos, Pagos planificados, Grupos, Estadísticas › Tendencias y Distribución, Bandeja y Registros con la data pesada). Si encuentras algo peor que lo ya listado, arréglalo si es S; si es M o L, déjalo como propuesta con solución.
**D. Variante «sin fila bajo el hero, flotante siempre visible» (B del informe).** DECIDIDO por Jürgen el 2-dic (ronda 2 del roadmap): opción B. IMPLÉMENTALA: quita la fila de botones bajo el hero y deja el flotante siempre visible; ajusta las pruebas de interfaz que nombran esos botones. Antes de implementar, vuelve a leer el informe por si cambia algún detalle (importes tapados, toque extra para registrar a mano, Voz e Imagen en un menú) y resuélvelos de la mejor forma; lo que no puedas resolver, déjalo como card «Espera decisión». Mide también cuánto alto se recupera por pantalla. Mide cuántos puntos de alto recupera cada pantalla (Panel, Registros, Estadísticas, Presupuestos, Pagos, Grupos) con capturas antes y después, y repite la medición de tirones con los arreglos ya aplicados, para ver cuánta ventaja de fluidez le queda a B una vez corregido A. Argumentos de Jürgen: la fila de arriba causa varios mini tirones constantes y ocupa alto de pantalla; en contra, B tapa importes desde que entras, añade un toque para registrar a mano y esconde Voz e Imagen en un menú. Si se te ocurre una variante intermedia que gane el alto sin esos costos (por ejemplo, fila más compacta, o flotante colapsado solo con el «+»), mídela como propuesta. Deja los números antes/después en el cierre.

## Cómo trabajar
- Mide siempre en el iPhone 14 por Device MCP (con su candado); el simulador solo para depurar. Usa los scripts del informe (`pasada.sh`, `escenarios.sh`, `analizar.py`, `comparar.py`) para repetir E1–E4 contra sus números y comparar.
- Cada arreglo con su test que fije el comportamiento (paridad de resultados) y la medición en la card o el cierre. No cambies cifras ni textos que vea la persona.
- Pruébate sola al máximo; solo pasa a «in qa» a nombre de Jürgen lo que sí o sí necesite un iPhone real, con un guion corto.
- Presupuesto de pruebas de interfaz: solo las que toca el cambio, la suite completa una vez al final, tope de 30 min, ninguna espera de más de 3 min sin avance; antes de compilar mira la carga.
- Capturas `capturas/antes.png` y `capturas/despues.png` en el worktree cuando algo se vea distinto, y lista sus rutas en el cierre.
- Cualquier ticket nuevo lleva su card; enlaza la card de este encargo. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.
- Versión de trabajo: **2.3.1** (decisión de Jürgen, 2-dic: 2.3.1 sale primero y se integra en la rama `2.3.1`, creada desde el tag `v2.3`; al publicar se mergea a `2.4`). Parte de `origin/2.3.1` y abre el PR con destino `2.3.1`. NADA entra en `2.3` ni en `1.0` (Apple aún revisa 2.3). Antes de mergear, el PR debe pasar tests y coverage-index; si el ruleset de `2.3.1` todavía no existe (lo prepara el lote de ramas y CI), verifica tú esos dos checks a mano antes de mergear y no actives auto-merge sin ellos. Orden y criterio: `docs/roadmap/2.4/README.md` en `origin/2.4`.
- Informe de cierre como Página (una por tema, que se edita) además del PR, con tablas compactas.

## Cierre
Cierra sola con /cerrar-total cuando lo implementado esté completo; las propuestas quedan como cards para Jürgen.

## Paso 0

Decisiones resueltas antes de tocar código (sesión semi, sin nadie delante; auto-contestadas):

1. **Base y destino.** Rama desde `origin/2.3.1`, PR a `2.3.1`. Nada a `2.3` ni `1.0`.
2. **Referencia de choque: solo `origin/2.3.1`.** Jürgen (2-dic) confirma que se toca `PanelView.swift` con cambios localizados; el PR 1267 (contra 2.3, «para 2.4») no entra en 2.3.1 y no cuenta como choque. Tests en `YalaTests/FluidezPanelScroll`.
3. **Orden.** Card del esqueleto de 20 s → hallazgos B1-B4 (causas ya medidas en `docs/analisis/flotante-vs-botones-hero/`) → perfil del Panel (A) → variante B (D) → barrido de otras pantallas (C). B antes que A porque las causas están localizadas y sus arreglos son S.
4. **Arreglos B.**
   - B1: `InsightsViewModel.calculateFinancialScore` recibe `indice:` y `StatisticsRecalculation` lo pasa; las sumas no cambian (el índice devuelve en el orden original). Test de paridad de la nota con y sin índice.
   - B2: Registros inyecta su `StatsMoneyTodayMemory` como ya hace `DetailContainerView`.
   - B3: el rango de fechas se cachea en el VM por `dataGeneration`, no se recorre el historial en cada repintado.
   - B4: `shownAccountSelection` sale sin leer cuentas con 0 o 1 elegidas (identidad por construcción).
5. **Medición.** iPhone 14 por Device MCP con copia Release-Dev con DEBUG (`perfil.sh`), Time Profiler + Hitches; el simulador solo para depurar.
6. **Variante B.** Se implementa en las seis pantallas según `variante_b.py`; los XCUITests que nombran los botones del hero se ajustan; lo que no tenga solución clara va a card «Espera decisión».
   Decidido por Jürgen durante la construcción (2-dic, 13:30-14:00 Lima):
   - El «+» flotante abre su menú, como hoy (voz, foto, manual).
   - Yala IA y el «+» van juntos y siempre visibles (el par medido en el análisis).
   - Grupos: el menú del «+» se amplía con nuevo grupo, voz, foto y nuevo gasto; Yala IA va aparte, dorado.
   - Pagos: «Reusar un registro» pasa al menú del «+», encima de «Nuevo pago».
   - Al terminar, antes y después de TODAS las pantallas con flotante; el auto-merge espera su visto bueno.
7. **Lo que se pierde al quitar la fila, y dónde queda.** Registros y Estadísticas: nuevo, foto, voz y Yala IA siguen en el par flotante. Presupuestos: «Nuevo presupuesto» es el «+». Pagos: nuevo y reusar en el menú (la pista de VoiceOver de «Reusar» no viaja: `ExpandableFABAction` no tiene `hint`). Grupos sin grupos conserva su fila (vista vacía completa).
