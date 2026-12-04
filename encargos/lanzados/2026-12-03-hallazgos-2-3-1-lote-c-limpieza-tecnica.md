Yala
# Limpieza técnica de hallazgos de 2.3.1: índice de tickets, vista sin uso, avisos del compilador, ícono duplicado en el widget y rendimiento al insertar (lote C)
---
toca: Yala/Services/CloudSync/Groups/GroupsSaveSyncTrigger.swift, Yala/Services/WidgetDataCache.swift, Yala/App/Views/Import/, Yala/App/Logic/AmountCurrencyNoticeLogic.swift, YalaTests/HallazgosLoteCLimpieza/, tickets/done/2026-12-03-hallazgos-lote-c-limpieza.md, tickets/backlog/2026-12-03-hallazgos-lote-c-limpieza.md, docs/TICKETS.md
esfuerzo: medium
cierre: cierra-sola
---

## Contexto
Hallazgos aprobados por Jürgen el 3-dic para 2.3.1, de limpieza técnica sin cambio visible:
1. (h-0a040224d4 y afines) El índice de tickets (`docs/TICKETS.md`) no cuadra con el disco: hay tickets sin fila y los contadores del encabezado están desfasados. Regenera el índice con el script que corresponda (no a mano) y verifica que cuadre.
2. Hay una vista de import que no se usa (código muerto; ver `Yala/App/Views/Import/` y las hojas viejas sin uso de los cierres, p. ej. h-657193216d). Bórrala solo si mides que ningún camino la alcanza, con grep en app, tests, widgets y extensiones.
3. Dos avisos del compilador previos, uno de los cuales será ERROR en Swift 6: (h-c0159006ea) dos avisos de concurrencia en `GroupsSaveSyncTrigger.swift` al compilar Yala Dev, y (h-d10966a516) la conformidad de `AmountCurrencyNotice` usada fuera del actor principal. Arréglalos sin cambiar el comportamiento (anotación de actor, `Sendable` o aislamiento correcto), y demuestra con el compilador que el aviso desaparece y que no aparece otro.
4. (h-087a4b4461) `WidgetDataCache` tiene su propia copia del criterio de ícono de los pagos planificados: deja una sola fuente compartida con la app.
5. (h-1e9ece9850) Insertar un movimiento en una cuenta con 20.000 cuesta unos 0,27 s del hilo principal (la lista inversa de la cuenta). Mide, y si el arreglo es chico y seguro (no dinero ni sincronización), hazlo; si no, déjalo con card y el número medido.

## Qué se pide
Confirma cada uno, arregla y deja pruebas que fijen lo arreglado (índice, único criterio de ícono, ausencia de avisos). No cambies comportamiento visible.

## Cómo trabajar (común)
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`. El PR 1267 (onboarding viejo) no es parte de esto.
- Antes de tocar nada, confirma CADA hallazgo contra el código actual de `2.3.1` (algunos son de hace dos semanas y pueden estar resueltos por otra sesión: revisa commits, PR mergeados y cards done). Los que ya no pasen, no los toques: anótalos en el cierre como «ya resuelto» con la evidencia. Los hallazgos están en la bandeja: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos` (los ids van entre paréntesis).
- Cada punto que sí pase: ticket con su card (enlázala o créala con `tablero`; todo ticket nuevo lleva card), arreglo mínimo, y una prueba que fije el comportamiento. Lote de 4 a 6 arreglos en UN PR y UN cierre. Si un punto resulta grande o pide una decisión de producto o diseño, déjalo fuera con su card y dilo en el cierre; no lo adivines.
- Si un arreglo toca dinero, nube, migraciones, fechas o formularios, pasa por el revisor con checklist como en los demás encargos.
- Cualquier cambio visible: `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia del lote y lístalas en el cierre.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear/empujar al final.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la lista de hallazgos con su resultado (arreglado / ya resuelto / fuera con card) y el informe como Página.

## Paso 0 — decisiones (resueltas en semiautónomo; se discuten en el PR)

Medido contra `origin/2.3.1` (ec975ae8d) el 3-dic, en la Max.

1. **Base.** El worktree nació en `main`; se movió con `git reset --keep origin/2.3.1`. PR contra `2.3.1`.
2. **Índice de tickets (h-0a040224d4).** No hay script que lo regenere: el merge driver de casa solo fusiona. Se
   escribe `scripts/indice_tickets.py` (comprobar / `--apply`) con su banco `scripts/indice_tickets_test.sh`. Causa
   medida: un `|---|---|---|` en la línea 298 parte la tabla; el driver cuenta solo 247 de 1.639 filas. Faltan 16
   tickets y sobran 2 filas. La carpeta `tickets/recorrido-bienvenida-2026-11-13/` no es de estado: fuera.
   El formato se queda sin separador tras la cabecera, que es el que entiende el driver. No se engancha al CI
   (eso toca `.github/` y es otra decisión): se anota en el cierre.
3. **Vista de import sin uso.** `ImportResultOverlay` (en `ImportIntroSheet.swift`) tiene cero usos en app, tests,
   widgets y extensiones: se borra. Sus tres textos (`L10n.Import.completed/importError/continueBtn`) quedan sin
   uso: no se tocan (l10n en 16 idiomas, fuera de alcance), se anotan. La «hoja vieja de configuración de línea»
   (h-657193216d, `CashFlowLineConfigSheet`) ya no existe: ya resuelto.
4. **Avisos de concurrencia (h-c0159006ea, h-d10966a516).** Se miden en una compilación base de Yala Dev + tests y se
   arreglan con el aislamiento mínimo; la prueba es la compilación después sin esos avisos y sin otros nuevos.
5. **Ícono de pagos en el widget (h-087a4b4461).** `WidgetDataCache.getPaymentDisplayProperties` es copia literal de
   `ScheduledPaymentsViewModel.paymentDisplayProperties(for:)` (mismo color `#6366F1` = `AppConstants.defaultColorHex`),
   ambos en el actor principal y en el target de la app: se borra la copia y se llama al común. Prueba: paridad y
   cableado (el fuente ya no tiene criterio propio).
6. **Insertar en cuenta con 20.000 (h-1e9ece9850).** El coste es SwiftData reescribiendo la lista inversa al asignar
   `tx.account`. Arreglarlo toca la relación movimiento-cuenta (dinero y nube): no es «chico y seguro». Se mide con
   una prueba temporal y queda con card y el número.
7. **Capturas.** Nada de esto cambia la pantalla: sin capturas de antes y después.
