Yala
# Retomar la subida final de 2.3.1 a TestFlight con todo dentro, tras la build 2 de la verificación
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-3-1-final/, docs/guias/novedades-2-3/, tickets/backlog/2026-12-05-subida-testflight-2-3-1-todo-dentro.md, tickets/done/2026-12-05-subida-testflight-2-3-1-todo-dentro.md, encargos/lanzados/2026-12-05-subida-testflight-2-3-1-todo-dentro.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/tirones-2-3-1-verificar-continuar
card: tablero-subida-final-de-2-3-1-a-testflight-con-t-0ixs
---

GO de Jürgen (6-dic, 01:22 Lima): «que suba lo que le falta a la sesión para que termine». Continuación del checkpoint nocturno de `Yala/subida-testflight-2-3-1-todo-dentro` (PR borrador #1350, inventario en `~/Claude/entregas/2026-12-06-subida-testflight-2-3-1-todo-dentro/inventario.md`). El encargo original sigue valiendo entero (`encargos/lanzados/2026-12-05-subida-testflight-2-3-1-todo-dentro.md`), salvo lo que cambia aquí.

## Lo que ya cambió
- Dan desplegó el lote D (01:32 Lima): el campo `CD_InboxDraft.CD_chosenGroupID` en Producción de iCloud, Supabase `g40_01` y gateway v13.
- La sesión anterior a esta (`Yala/tirones-2-3-1-verificar-continuar`) re-exportó los `.ckdb`, vació `pendingProductionDeploy` y subió la build 2. Lee su cierre.

## Qué se pide
1. Retoma desde la rama del PR #1350 rebasada sobre `origin/2.3.1`. Rehaz solo la parte del inventario que pudo cambiar desde las 00:07 (PR mergeados o abiertos después, cards movidas). La card de «Dejar para después» con grupo ya tiene su despliegue: compruébalo y no la cuentes como bloqueante.
2. Número de build: el siguiente libre de 2.3.1 según `asc` (debería ser 3 si la build 2 ya subió).
3. Sigue los pasos 3 a 8 del encargo original: preflight, subida, notas «Qué probar» en lenguaje de usuario, guía de novedades, PR #1350 fuera de borrador y en auto-merge, cierre sin esperar el CI, artifact visual con el inventario.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar». La card «Espera decisión» de este trabajo pasa a done al cerrar.
