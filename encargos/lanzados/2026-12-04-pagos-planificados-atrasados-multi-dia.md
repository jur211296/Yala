Yala
# Pagos planificados: un pendiente atrasado de un pago semanal de varios días se lee de su día, y asociarle un registro no adelanta la próxima fecha
---
toca: Yala/App/Logic/Calculators/PlannedOccurrenceBuilder.swift, Yala/App/Logic/ScheduledDraftOccurrenceLogic.swift, Yala/App/Services/InboxPlannedJoin.swift, Yala/Services/DraftService.swift, Yala/App/ViewModels/ScheduledPaymentsViewModel.swift, YalaTests/PagosPlanificadosAtrasados/, qa/scripts/checklist-elegir.py, qa/scripts/checklist-elegir-test.sh, qa/checklist-confiabilidad.yaml, tickets/backlog/2026-12-04-pagos-planificados-atrasados-multi-dia.md, tickets/done/2026-12-04-pagos-planificados-atrasados-multi-dia.md, docs/TICKETS.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Jürgen aprobó el 4-dic («Encola lo que recomiendes») los hallazgos de cierres de 2.3.1 sobre pagos planificados. Todo es 2.3.1, nada de UI nueva:
1. (h-e4dddef6ae) El cálculo de qué ocurrencia retiene un pendiente no conoce los días elegidos de un pago semanal de varios días: con un pago de lunes y jueves, un pendiente atrasado de un jueves se lee como si fuera de la próxima fecha. Es anterior a los cambios recientes.
2. (h-0225ec9358) Asociar un registro a una ocurrencia atrasada avanza igual la próxima fecha del pago (debería avanzar solo si era la ocurrencia vigente).
3. (h-f628d900ea) El selector del revisor con checklist (`qa/scripts/checklist-elegir.py`) no se dispara con cambios en la lógica de ocurrencias de pagos planificados. Una sesión lo corrió a mano porque el encargo lo pedía y halló tres fallos reales. Hay que ampliar la regla del selector para que esas rutas lo activen, con su caso en `qa/scripts/checklist-elegir-test.sh`.
4. (h-da70d9ea5f) Asociar un registro a un pago planificado (desde la Bandeja y desde la vista del planificado) descarta todos los pendientes de ese pago, no solo el de esa fecha. Míralo junto con 1 y 2: si comparte la causa (la asociación no distingue ocurrencias), arréglalo en el mismo cambio; si el lote E ya lo resolvió, anótalo como «ya resuelto»; si es otra lógica, déjalo con card.

## Qué se pide
0. Paso 0: localiza los archivos exactos de la lógica de ocurrencias, la asociación (Bandeja y vista del planificado) y el selector del revisor. Compruébalos con `mirar` contra las sesiones vivas y la cola. Lista en el cierre las rutas exactas que tocaste; no toques carpetas enteras de `Yala/` ni de `YalaTests/`.
1. Reproduce cada fallo con una prueba que falle antes del arreglo: pago semanal de lunes y jueves con pendiente atrasado de un jueves; asociación a una ocurrencia atrasada (la próxima fecha no se adelanta); asociación que deja intactos los demás pendientes.
2. Arregla con lo mínimo. No cambies lo que ya está guardado en los teléfonos sin una migración explícita: si el arreglo cambia cómo se leen pendientes ya creados, dilo en el cierre con un ejemplo antes y después.
3. Amplía el selector del revisor (punto 3) y corre el revisor con checklist sobre este mismo cambio: dinero y fechas.
4. Mutante: invierte la condición clave y comprueba que la prueba nueva falla; recompila después.

## Qué NO hay que tocar
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`.
- No cambies la UI de pagos planificados ni los textos. No toques la nube ni el esquema.
- No toques `Yala/App/Services/InboxPlannedJoin.swift` más allá de lo que pida el punto 2 y 4.

## Cómo se sabe que esta bien
Las pruebas nuevas en `YalaTests/PagosPlanificadosAtrasados/` fallan antes y pasan después; la suite unitaria entera en verde; el mutante falla; el selector del revisor se activa con un cambio de prueba en `PlannedOccurrenceBuilder.swift` (caso en `checklist-elegir-test.sh`); el revisor con checklist no deja hallazgos abiertos.

## Cómo trabajar (común)
- Antes de tocar nada, confirma CADA punto contra el código actual de `origin/2.3.1` (revisa commits, PR mergeados y cards done: otra sesión pudo resolverlo). Lo que ya no pase, no lo toques: anótalo en el cierre como «ya resuelto» con la evidencia. Los hallazgos están en la bandeja: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos` (los ids van entre paréntesis).
- Cada punto que sí pase: ticket con su card (enlázala o créala con `tablero`; todo ticket nuevo lleva card), arreglo mínimo y una prueba que fije el comportamiento. Si un punto resulta grande o pide una decisión de producto, diseño o privacidad, déjalo fuera con una card «Espera decisión» (con las opciones) y dilo en el cierre; no lo adivines.
- Si un arreglo toca dinero, nube, migraciones, fechas o formularios, pasa por el revisor con checklist.
- Cualquier cambio visible: `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia del lote, listadas en el cierre.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala (si el trabajo choca con ellos: para y avisa con `BLOQUEANTE:`). Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Arranca sobre `origin/2.3.1`. Un solo rebase antes del PR, con el simulador apagado; un solo build y un solo arranque del simulador.
- Al cerrar deja la Mini limpia: apaga los simuladores que usaste, borra su data, quita el worktree y las cachés de XcodeBuildMCP si el PR ya entró.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la lista de puntos con su resultado (arreglado / ya resuelto / fuera con card) y el informe como Página.

## Paso 0

Medido sobre `origin/2.3.1` (a6e84f422), en la Max.

- **Punto 1 (multi-día): pasa.** `ScheduledDraftOccurrenceLogic.Schedule` no lleva `selectedWeekdays`; `isOccurrence`
  retrocede de semana en semana desde la próxima fecha, así que con lunes y jueves y la próxima fecha en lunes, un jueves
  atrasado no es ocurrencia y `heldOccurrence` devuelve la próxima fecha. Los pendientes de jueves existen: «Pagar ahora»
  (`ScheduledPaymentPayNow`) y la unión de la Bandeja (`InboxPlannedJoin`) crean borradores fechados en cualquier
  ocurrencia del calendario (`paymentDatesInMonth`, que sí conoce los días). Arreglo: `Schedule.selectedWeekdays` y, solo
  con 2+ días, `isOccurrence` mira el día de la semana y el paso de semanas como `weeklyDates`. Con un solo día, igual
  que hoy (no cambia lo guardado).
- **Punto 2 (asociar adelanta la fecha): pasa.** `associateTransaction` llama siempre a `advanceToNextDueDate` y pisa
  `lastPaidDate`. Arreglo: la misma regla que aprobar (`approvalAdvancesPointer`), medida ANTES de enlazar el registro;
  `lastPaidDate` no retrocede (como `recordPaidOccurrence`).
- **Punto 3 (selector): pasa.** Ningún ítem de `qa/checklist-confiabilidad.yaml` casa con la lógica de ocurrencias. Se
  añade el ítem `ocurrencia-de-pago-planificado` (área fechas) con rutas y patrones; `checklist-elegir.py` no cambia
  (las reglas viven en el YAML). Caso nuevo en `checklist-elegir-test.sh` con la checklist real y un cambio en
  `PlannedOccurrenceBuilder.swift`. Ojo: el selector lee la checklist de la base, así que este PR se revisa con el
  ítem nuevo pasado a mano (`--checklist`).
- **Punto 4 (asociar descarta todos): ya resuelto** por el lote E (commit 8180e2ad7, `retiresOnResolving` +
  `AsociarPlanificadoRetiraSoloSuPendienteTests`). Se fija aquí con el caso multi-día.
- **No se tocan:** `InboxPlannedJoin.swift` (no avanza ni retira: funde el que llega en el pendiente del planificado) ni
  `DraftService.swift` (descartar y devolver ya pasan por `heldOccurrence`, que se arregla en la lógica).
- Ficheros: `ScheduledDraftOccurrenceLogic.swift`, `ScheduledPaymentsViewModel.swift`,
  `YalaTests/PagosPlanificadosAtrasados/*`, `qa/checklist-confiabilidad.yaml`, `qa/scripts/checklist-elegir-test.sh`,
  ticket, `docs/TICKETS.md`, `qa/coverage-index.json`.
- Sin cambio visible: no hay capturas.
