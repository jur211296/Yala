Yala
# Arreglar tres comportamientos de 2.3.1: versión del permiso de IA en el atajo de gasto rápido, pendientes al asociar un pago planificado y categoría al editar un gasto compartido (lote E de hallazgos)
---
toca: Yala/App/Intents/QuickExpenseIntent.swift, Yala/App/Logic/ScheduledDraftOccurrenceLogic.swift, Yala/App/Logic/GroupsAssociationLogic.swift, Yala/App/Logic/BridgedEditPolicy.swift, Yala/App/Logic/GroupBridgeEditedAccountLogic.swift, YalaTests/HallazgosLoteE/, tickets/backlog/2026-12-03-hallazgos-lote-e-permiso-y-bandeja.md, tickets/done/2026-12-03-hallazgos-lote-e-permiso-y-bandeja.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/bandeja-sugerencias-de-descripcion-como-nuevo-registro
---

## Contexto
Hallazgos aprobados por Jürgen el 3-dic para 2.3.1 (lote E). Los tres tocan dinero, permisos o la Bandeja:
1. (h-ca013f02e9) El atajo de gasto rápido (`QuickExpenseIntent`) mira si el permiso de IA está aceptado, pero no en qué versión del texto se aceptó. Debe usar la misma comprobación que el resto de la app (`AIConsentRevision.hasCurrentProcessingConsent()`), sin llamar a la IA si la versión aceptada no es la vigente, con pruebas con el permiso apagado, con versión vieja y con versión vigente. Esta misma sesión de la rama 2.3.1 ya corrigió Apple Pay y los avisos del banco en el PR de legal y privacidad (PR 1300): reutiliza su ayudante, no escribas otro.
2. (h-da70d9ea5f) Asociar un registro a un pago planificado, desde la Bandeja y desde la vista del planificado, descarta todos los pendientes de ese pago y no solo el de esa fecha. Debe descartar solo el pendiente de la ocurrencia asociada y dejar los demás, con prueba.
3. (h-73dcbb8c98) Si cambias la categoría en «Editar» de un gasto compartido cuyo registro ya tenía categoría, tu registro conserva la vieja porque el puente nunca la pisa. Define la regla con el código y las decisiones vigentes de Compartido (si el registro de la persona fue elegido a mano, se respeta; si vino del puente sin tocar, sigue la nueva) y fíjala con pruebas. Si la regla correcta es una decisión de producto que no está escrita, no la adivines: déjala fuera con su card y dilo en el cierre.

## Cómo trabajar
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`. Esta sesión espera a la de los chips de la Bandeja porque tocan archivos cercanos: parte de `origin/2.3.1` ya con ese PR dentro.
- Antes de tocar nada confirma CADA hallazgo contra el código actual de `2.3.1` (revisa commits, PR mergeados y cards done); los que ya no pasen, no los toques: anótalos en el cierre como «ya resuelto» con la evidencia. Los hallazgos: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`.
- Cada punto que sí pase: ticket con su card (enlázala o créala con `tablero`), arreglo mínimo y una prueba que fije el comportamiento. Todo en UN PR y UN cierre. Los tests nuevos van en `YalaTests/HallazgosLoteE/`. Si necesitas tocar un archivo que no está en `toca`, dilo en el cierre y no ensanches carpetas enteras.
- Dinero, nube, migraciones, fechas o formularios pasan por el revisor con checklist, como en los demás encargos.
- Si algo es visible: `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia, listadas en el cierre.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear/empujar al final.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la lista de hallazgos con su resultado (arreglado / ya resuelto / fuera con card) y el informe como Página.

## Paso 0 (auto-contestado, modo nocturno)

- **Base:** `origin/2.3.1`. El PR del que depende (chips de la Bandeja) y el que lleva debajo (emparejar y sugerir) siguen abiertos y sin checks; no toco sus ficheros salvo una línea de `ScheduledPaymentPaidSheet.swift`, y rebaso una vez antes del PR.
- **H1 (permiso de IA del atajo):** confirmado en `QuickExpenseIntent.swift:307` (solo lee «aceptado»). Arreglo: `AIConsentRevision.hasCurrentProcessingConsent()`, el ayudante que ya usan la Bandeja y la foto. Pruebas: apagado, versión vieja, vigente; y el cableado del intent.
- **H2 (asociar descarta todos los pendientes):** confirmado en `ScheduledPaymentsViewModel.associateTransaction` → `rejectPendingDraft(for:)`, que marca rechazados todos los pendientes del pago. Los dos caminos (vista del planificado y Bandeja) entran por `ScheduledPaymentPaidSheet`, que ya conoce la ocurrencia. Arreglo: la hoja pasa la ocurrencia; solo se retira el pendiente que retiene esa ocurrencia (`ScheduledDraftOccurrenceLogic.heldOccurrence`, con el calendario de antes de avanzar). `skipOccurrence` usa el mismo `rejectPendingDraft` y tiene el mismo defecto (saltar una fecha tiraba los pendientes de las demás, y «Deshacer» solo recrea el suyo): se arregla igual, por la regla de buscar todas las instancias.
- `toca` nombra `GroupsAssociationLogic.swift`, que es la asociación de cuenta de Grupos, no la de un pago: no se toca. Ficheros fuera de `toca`: `ScheduledPaymentsViewModel.swift`, `ScheduledPaymentPaidSheet.swift` (una línea), `YalaTests/ExternalEntriesLote15Tests.swift` (su source-scan fija el literal viejo).
- **H3 (categoría al editar un gasto compartido):** confirmado (el puente nunca pisa una subcategoría ya puesta: `GroupTransactionBridge.swift`, rama preserve+update del Caso A y la virtual del Caso B). La regla pedida («elegida a mano se respeta, heredada del puente sigue la nueva») necesita saber de dónde salió la categoría del registro, y eso no se guarda: ni en el modelo ni en una decisión de Compartido. Hacerlo pide un campo nuevo (migración) o una heurística por nombre. Es decisión de producto no escrita: queda fuera con su card.
