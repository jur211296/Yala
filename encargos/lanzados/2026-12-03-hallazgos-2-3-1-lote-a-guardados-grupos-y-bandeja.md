Yala
# Arreglar guardados que pierden datos en Grupos y Bandeja (lote A de hallazgos de 2.3.1)
---
toca: Yala/App/Views/Inbox/, Yala/App/Views/Groups/, Yala/Services/CloudSync/Groups/, YalaTests/HallazgosLoteAGuardadosGrupos/, capturas/2026-12-03-hallazgos-lote-a/, tickets/done/2026-12-03-hallazgos-lote-a-guardados-grupos.md, tickets/backlog/2026-12-03-hallazgos-lote-a-guardados-grupos.md
esfuerzo: medium
cierre: cierra-sola
---

## Contexto
Hallazgos de cierres anteriores, propuestos a Jürgen y aprobados por él el 3-dic para entrar en 2.3.1. Todos son «guardados que pierden o ensucian datos»:
1. (h-4f168627b7) «Dejar para después» en la Bandeja con un grupo elegido no guarda el grupo: el borrador vuelve como gasto personal.
2. Si un guardado falla, quedan cambios colgados al editar o borrar un gasto, y también al borrar un pago de grupo (buscar en `Yala/App/Views/Groups/` y en lo de edición de registros; ver los cierres «grupos-guardado-fallido-sin-duplicar» y afines en la bandeja).
3. (h-ccbb43d7c5) Con dos saldos viejos de la misma pareja, la pregunta de «Reemplazar» al añadir enseña solo el más antiguo.
4. (h-8e4d4771d2) La hoja de voz con varios registros ya no pasa sola a pantalla grande, como antes.
5. (h-ab9ae097e2) La prueba de «Apuntar pago» que reintenta tras un fallo escribe la marca de sesión privada en las preferencias del simulador: debe aislarla y limpiarla.
6. (h-7e12bb881c) En grupos del servidor, la orden de quitar a un miembro sale antes de la guarda local de quitarse a uno mismo: invertir el orden (primero la guarda local), con prueba. Hoy protege la pantalla de miembros; confirma si hay camino real donde pase.

## Qué se pide
Confirma cada uno contra `2.3.1`, arregla los que sigan pasando y fija cada uno con prueba. El punto 2 puede ser varios sitios: lista cuáles encontraste y arregla los que lo permitan en un cambio chico.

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

## Paso 0 — decisiones (resueltas por la sesión, modo semi; se discuten en el PR)

Base: la rama nació de `main`; se movió a `origin/2.3.1` (`reset --keep`) antes de tocar nada. Todo medido en `eef0e3a71`.

1. **h-4f168627b7 (grupo en «Dejar para después»): FUERA, con card.** Sigue pasando: `InboxDraftEditSheet.saveDraft()` guarda nota, monto, fecha, cuenta, categoría y etiquetas, pero `chosenGroupID` es solo `@State` e `InboxDraft` no tiene dónde guardarlo. Arreglarlo es un campo nuevo en un `@Model` del store personal ⇒ campo de CloudKit con despliegue a Production y columna en el canal de la nube. No es un cambio chico ni lo decide la sesión.
2. **Guardados fallidos que dejan cambios colgados: se arreglan los tres de Grupos que nombró el cierre de #1123.** `updateExpense`, `deleteExpense` (y `removeOpeningBalance`, que comparte su mecánica) y `deleteSettlement`. Molde de `convertPersonalTransaction`: guardar lo pendiente del contexto ANTES de empezar y, si el guardado propio falla, `rollback()` (sin `await` entre medias, solo se deshace lo de este gesto). En los dos borrados además el gasto o el pago se borran y guardan ANTES de des-puentear: `unbridgeExpense`/`unbridgeSettlement` guardan el contexto entero a mitad, y con el orden de hoy un fallo dejaba el movimiento personal borrado y el gasto «borrado pendiente». Si el des-puente falla después, es el mismo caso que hoy (se avisa y el barredor de huérfanas lo recoge). El rollback se mide con un guardado que falla en cada camino (aprendizajes: «`context.rollback()` aborta la app…»). Los de edición de registros personales (`save-error-alert-lies-when-the-context-autosaves`) no entran: otro ticket.
3. **h-ccbb43d7c5: se arregla.** La pregunta de «Reemplazar» al añadir nombra todos los saldos que `setOpeningBalance` fundiría (el que edita y sus duplicados viejos), no solo el más antiguo. Nueva consulta `openingBalancesThatAddingWouldReplace`; la de uno se queda para el asistente del chat (que solo avisa).
4. **h-8e4d4771d2: se aplica a la voz la decisión 80 de la foto.** Medido: la hoja de voz nunca creció sola con varios (ni antes ni después de «Esto leí»); la decisión 80 se tomó para la foto. Jürgen aprobó el hallazgo para este lote, así que se completa el objeto: con varios, `growsSheetToLarge` y el detent elegido a grande. Decidido sin consultar.
5. **h-ab9ae097e2: se arregla.** `SettlementRetryDuplicateTests` pasa a `.privateSessionCellPinned` (molde de `GruposGuardadoFallidoTests`) y entra en la lista de cableado de `SharedStateIsolationTests`. Las otras ~30 suites que asignan `hasPrivateSession` a mano quedan anotadas en el cierre, fuera.
6. **h-7e12bb881c: se invierte el orden, con prueba.** Las guardas locales que no dependen del servidor (de otro grupo, quitarse a uno mismo, el dueño) van antes del RPC `remove_member`. Camino real hoy: ninguno (la única llamada es `GroupMembersView`, que ya no ofrece «quitar» en tu fila).
- Capturas: escenario de prueba nuevo `-uitest-opening-balance-legacy-pair` (dos saldos de Beto con Ana) y `HallazgosLoteAUITests` para el antes y el después de 3 y 4.
- Pruebas unitarias en `YalaTests/HallazgosLoteAGuardadosGrupos/`.
