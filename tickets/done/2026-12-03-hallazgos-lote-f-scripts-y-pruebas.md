---
id: 2026-12-03-hallazgos-lote-f-scripts-y-pruebas
status: done
priority: medium
area: groups
created: 2026-12-03
updated: 2026-12-03
source: hallazgos de cierres aprobados por Jürgen el 3-dic para 2.3.1 (card tablero-hallazgos-de-cierres-lote-f-scripts-de-l-j75i)
---

# Lote F de hallazgos de 2.3.1: scripts de la flota, pruebas que ensucian el simulador y el aviso de Yala IA

## Qué cambia para quien usa Yala

- **La deuda de antes que se crea desde Yala IA ya no se guarda a ciegas cuando no se pudo mirar qué reemplazaría.**
  Antes, si la app no podía comprobar si ya había una deuda entre esas dos personas (no eres administrador del grupo, el
  grupo está congelado o ya no se encuentra), la confirmación no decía nada, como si no hubiera nada que reemplazar. Ahora
  la confirmación enseña el mismo error que el formulario de «Saldo inicial», y al confirmar no guarda.
- Lo demás es de trabajo, no de la app: las pruebas dejan el simulador como lo encontraron y dos scripts de la flota
  miran la rama de la que sale cada lote (2.3.1, 2.4) en vez de suponer 2.3.

## Hallazgos y resultado

| Hallazgo | Resultado |
|---|---|
| h-f2fab3b980 · la memoria al PR compara con 2.3 | Arreglado en `scripts/memoria_al_pr.py` (el encargo nombraba `pull_memoria.py`, que no compara bases) |
| h-3e346d9bd8 · `turno_merge.py` dice base 2.3 en un lote de 2.3.1 | Arreglado en `~/.claude/scripts/turno_merge.py` (fuera del repo) |
| h-efee940f62 · ~30 pruebas escriben la marca de sesión privada en el simulador | Arreglado: trait común en 28 suites y un escáner que lo exige |
| h-ade830b1a8 · Yala IA lee una consulta fallida como «nada que reemplazar» | Arreglado |
| h-d50948a7ca, h-0a040224d4, h-1404875ac5 · índice de tickets desfasado | Lo arregla el lote C (PR #1305, `scripts/indice_tickets.py`); aquí no se duplica |

## Cómo se arregló

- **Base de la rama (puntos 1 y 2).** La base por defecto es la rama remota de primer nivel de la que sale la rama: la
  que deja menos commits propios por delante (desempate: menos por detrás, luego la preferida). Un PR abierto o `--base`
  siguen mandando; las opciones no cambian. `memoria_al_pr.py` gana `base_cercana`; su banco
  (`scripts/memoria_al_pr_test.py`, caso 14) monta 2.3.1 saliendo de 2.2 con una nota ajena entrada en 2.3.1 y exige que
  no viaje. `turno_merge.py` gana `rama_base_cercana`, con banco nuevo `~/.claude/scripts/turno_merge_test.py`.
- **Pruebas (punto 3).** Asignar `SessionState.shared.hasPrivateSession` persiste: escribe la marca del eje, con `false`
  borra el testigo del Apple ID, «nació de activar» y «Solo grupos», y publica al App Group la clave del widget. El trait
  nuevo `.privateSessionMarksIsolated` (`YalaTests/HallazgosLoteF/PrivateSessionMarksIsolation.swift`) toma el turno de
  estado compartido, guarda las seis claves, entra con ellas vacías, y al salir las devuelve y re-lee el espejo, también
  con el test en rojo. Va en la `@Suite` de cada fichero que asigna; los cuerpos de los tests no cambian.
  `PrivateSessionMarksIsolationTests` fija el ayudante y el criterio: barre `YalaTests` y exige que toda asignación en
  tiempo de ejecución viva en una suite con `.privateSessionMarksIsolated` o `.privateSessionCellPinned`.
- **Yala IA (punto 4).** `ChatGuidedCreator.openingBalanceReplaceLookup` devuelve `.nothing`, `.replaces` o `.failed`
  con el texto de `OpeningBalanceErrorCopyLogic`. La confirmación (`ChatGuidedGroupFlowCard`) lo enseña
  (`chat_guided_debt_replace_unreadable`) y `createOpeningBalance` vuelve a mirar antes de guardar y no sigue si falla,
  como `GroupOpeningBalanceFormView.askBeforeReplacing`. Sin textos nuevos.

## Pruebas

- `YalaTests/HallazgosLoteF/`: `ChatGuidedReplaceLookupTests` (8 casos) y `PrivateSessionMarksIsolationTests` (6).
- Mutantes, cada uno rojo donde debe: la consulta que vuelve a `.nothing` al fallar (2 casos), el ayudante sin
  restaurar (3 casos) y una suite sin el trait (el escáner nombra sus dos líneas).
- Bancos de scripts: `scripts/memoria_al_pr_test.py` 14/14 y `~/.claude/scripts/turno_merge_test.py` 7/7, con mutante.

## Ficheros de prueba con el trait (28)

ActivarDesdeSoloGruposConverge/ActivarDesdeSoloGruposConvergeTests, AsistentePagoCompartido/AsistentePagoCompartidoTests,
CloudSync/{GroupBridgeCaseBPreserve, GroupBridgeCloudSyncIntegration, GroupBridgeCollected, GroupBridgeSale,
GroupBridgeSplitLines, GroupBridgeSplitLinesTransplant, GroupSplitLinesService}Tests, GroupBridgeEditedAccountTests,
GroupBridgeRemotePassBlindTests, GroupExpenseLinkDraftTests, GroupExpenseSecondAccountDraftTests,
GroupExpenseSuccessBridgeTraceTests, GroupJoinerBridgeReachesRealAccountTests, GroupOpeningBalance{Admin, Date,
Frozen}Tests, GroupScheduledExpenseSingleDraftTests, GroupSettlementDeletionTests, GroupsBridgeRestoreConvergenceTests,
GroupsDetachedLedgerExitTests, GroupsPendingBridgeDurabilityTests, HandoverGroupsDomainTests,
IAGuiadosGrupos/ChatGuidedGroupStoreTests, OpeningBalanceReplacePromptTests, PersonalToGroupConversionTests,
SettlementAmountChangeNoticeTests.

## Queda

- Si la consulta falla al pintar la confirmación y funciona al guardar, se guarda reemplazando sin que la persona viera
  el aviso «Reemplazará…» (vio el error). Es la misma carrera que tiene el formulario; no se cubre aquí.
- `ChatGuidedCreator.openingBalancesToReplace` queda solo para `ChatGuidedGroupStoreTests`.
