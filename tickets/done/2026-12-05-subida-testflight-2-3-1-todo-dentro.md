---
id: 2026-12-05-subida-testflight-2-3-1-todo-dentro
status: done
priority: high
area: "release, testflight"
created: 2026-12-05
updated: 2026-12-06
source: "Pedido de Jürgen (5-dic, 17:48 Lima): tras los tirones, barrido de QA y subida a TestFlight que compruebe que todo 2.3.1 está dentro con sus PR"
---

# Subida final de 2.3.1 a TestFlight con todo dentro

## Cierre (6-dic-2026)

- **2.3.1 (3) subida** a TestFlight para el grupo interno. Preflight en OK, extensión de notificaciones firmada, dSYM y
  commits en Sentry.
- **Inventario:** `docs/qa/testflight-2-3-1-final/inventario.md`. Todos los PR con base `2.3.1` están dentro salvo
  #1285 (prueba del ruleset, cerrado a propósito); #1348 va dentro por su rama. Las cards done tienen su PR dentro.
- **Notas «Qué probar»:** `docs/qa/testflight-2-3-1-final/notas-que-probar.txt`.
- **Guía de novedades:** 20 ítems nuevos de la 2.3.1 (2)/(3) en `docs/guias/novedades-2-3/` (ids estables). El artifact
  publicado sigue sin rearmar (README de la guía).

## Historia

- 6-dic, 00:06: la primera sesión midió el inventario y no subió: faltaba `CD_InboxDraft.CD_chosenGroupID` en iCloud
  Producción. Checkpoint nocturno (PR #1350 en borrador).
- 6-dic, 01:32: Dan desplegó el lote D (iCloud, Supabase `g40_01`, gateway v13). La sesión de los tirones subió la build 2.
- 6-dic, 03:25: GO de Jürgen; esta sesión retomó y subió la build 3.
