Yala
# iOS 2.4: Resumen de Estadísticas por tramos sin trabar la pantalla y deduplicación de gasto de grupo ajeno
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: high
card: YAL-122
pruebas-pesadas: si
toca: Yala/App/Logic/Calculators/InsightsCalculator.swift, Yala/Services/DraftService.swift, Yala/App/Logic/BridgeBranchLogic.swift, YalaTests/EstadisticasTramosYDedupGrupo20261221, tickets/backlog/group-case-b-two-pointer-drafts-classify-both-virtual-legs.md, tickets/done/group-case-b-two-pointer-drafts-classify-both-virtual-legs.md
release: no

## Contexto
Lote nocturno de 2.4 con dos tareas de lógica/rendimiento iOS completamente disjuntas del resto de sesiones:
1. **YAL-122 — Que el Resumen de Estadísticas calcule por tramos sin trabar la pantalla.**
   El tramo más largo de la primera pasada de Estadísticas es InsightsCalculator.calculate. Hay que partirlo en tramos que cedan el hilo principal usando el mismo molde que StatisticsRecalculation.runInSteps, manteniendo exactamente las mismas funciones y el mismo orden.
2. **YAL-123 — Si dos equipos reponen un gasto de grupo ajeno, aprobarlos lo cuenta doble.**
   Ticket tickets/backlog/group-case-b-two-pointer-drafts-classify-both-virtual-legs.md. Pagó otro (Caso B): cuando dos dispositivos puentean el mismo gasto antes de cruzarse por el espejo, quedan dos patas virtuales en «Grupos» y dos borradores de categoría ([.subcategory]); aprobar los dos clasifica ambas patas y duplica el gasto. Aplicar la opción A (mismo patrón ya probado del Caso A con withSkippedDraftCleanup): al aprobar el puntero, re-puentear el gasto con el borrador protegido para que BridgeBranchLogic.partitionVirtualTxs concilie las patas repetidas y retire el borrador hermano en el acto.

Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

## Qué hay que hacer
1. **YAL-122 (InsightsCalculator.swift):**
   - Partir InsightsCalculator.calculate en tramos que cedan el hilo entre sus calculadoras (siguiendo el patrón de StatisticsRecalculation.runInSteps), preservando mismas funciones y orden.
   - Escribir prueba unitaria con mutante en YalaTests/EstadisticasTramosYDedupGrupo20261221/ verificando que las cifras de Resumen y Salud Financiera son exactamente iguales a las del cálculo monolítico y que efectivamente cede entre tramos.
2. **YAL-123 (DraftService.swift, BridgeBranchLogic.swift):**
   - Leer tickets/backlog/group-case-b-two-pointer-drafts-classify-both-virtual-legs.md completo.
   - Implementar la guarda de reconciliación al aprobar el borrador puntero (opción A, molde Caso A con withSkippedDraftCleanup) para que las patas virtuales duplicadas se concilien y el borrador hermano se retire, evitando el doble conteo.
   - Añadir prueba unitaria de regresión en YalaTests/EstadisticasTramosYDedupGrupo20261221/ que reproduzca dos patas virtuales + dos borradores de categoría y compruebe que tras aprobar solo queda una pata clasificada y ningún borrador duplicado.
   - Mover tickets/backlog/group-case-b-two-pointer-drafts-classify-both-virtual-legs.md a tickets/done/.

## Reglas de compilación, simuladores y limpieza
- Permiso explícito para hasta **2 simuladores en la Max o 1 en la Mini**, o el **iPhone 14 de QA por DeviceMCP** (sin reintentar en bucle si sale ocupado).
- Compilar una sola vez y correr pruebas filtradas sin recompilar.
- Al lanzar y al cerrar, borrar sin preguntar el DerivedData de este worktree y las cachés de XcodeBuildMCP de worktrees retirados/mergeados; apagar y limpiar los simuladores abiertos por esta sesión.

## Qué NO hay que tocar
- No tocar webapp/, gateway/, flujo de caja, Boleta, Conciliador, DraftSourceType ni TipoAviso24.
- No cambiar las fórmulas ni el orden de cálculo de InsightsCalculator.

## Cómo se sabe que está bien
- Pruebas nuevas y pruebas existentes de Estadísticas y Grupos/Borradores en verde.
- Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Se tocan `InsightsViewModel.swift` y `StatisticsRecalculation.swift`, que no están en el `toca:`?** → Sí, solo el
cableado. Por qué: son quienes llaman al cálculo; sin ellos la versión por tramos no la usaría nadie. Ninguna otra sesión
ni PR abierto los toca (`turno_merge.py ver`). Alternativa descartada: dejar la función sin llamador y otra card.

**D2 · ¿Cuándo va Resumen por tramos?** → Solo en la primera pasada, como Tendencias. Por qué: las demás van de una vez a
propósito, para no enseñar períodos distintos en la misma pantalla. Alternativa descartada: siempre por tramos.

**D3 · ¿Qué pasa si los datos cambian a mitad?** → El cálculo se corta sin publicar. Por qué: con cesiones, otro trabajo
puede borrar un movimiento que el cálculo tiene en la mano, y leerlo cierra la app en el iPhone; el cambio ya pide otra
pasada. Alternativa descartada: mirar solo la cancelación, que llega un cuadro después.

**D4 · ¿Se re-puentea siempre al aprobar, o solo con tu parte repetida?** → Solo repetida. Por qué: sin repetición no hay
nada que conciliar y el puente reescribe importes y notas. Alternativa descartada: siempre, como dice la opción A a secas.

**D5 · ¿Qué categoría queda si las dos patas tenían una distinta?** → La que se acaba de elegir. Por qué: es la última
decisión de la persona. Alternativa descartada: la de la pata más antigua, que es la que conserva el puente.

**D6 · ¿Y un gasto que pagué yo?** → También se concilia si mi parte vive solo en «Grupos» (puente apagado o sin vida
personal), que tiene el mismo fallo; con su par real, no. Alternativa descartada: solo cuando pagó otra persona.

**D8 · Sin el gasto o el grupo en el teléfono, ¿se concilia sin el puente?** → No, ticket aparte
(`repeated-group-share-stays-when-the-group-is-not-on-this-phone`). Por qué: ya pasaba antes y el encargo fija la opción A.
Alternativa descartada: borrar patas iguales sin mirar el gasto, que es la opción B y no está decidida.

**D7 · Guardar varios de un toque** → El lote se salta el borrador que la aprobación anterior retiró. Por qué: leer un
objeto borrado cierra la app en el iPhone, y este arreglo hace que ocurra. Alternativa descartada: ninguna, es obligado.
