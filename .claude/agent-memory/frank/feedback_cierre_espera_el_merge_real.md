---
name: cierre-espera-el-merge-real
description: SUSTITUIDA el 4-dic-2026 — las sesiones vuelven a cerrar al dejar el PR en auto-merge con el CI en marcha; lo rojo lo recoge el destrabe nocturno
metadata:
  type: feedback
  indice: raiz
  titulo: "Cierre: ya no espera el merge (4-dic)"
---

Regla vigente de Jürgen (2026-12-04, 22:17, t2255u): la sesión **cierra apenas deja su PR abierto con auto-merge y el
CI en marcha**; no espera el merge. Lo rojo o trabado lo recoge el destrabe diario de noche. Sustituye a la del
2026-11-19 (12:55), que mandaba esperar a ver el PR `MERGED` y arreglar conflictos y rojos antes de cerrar.

**Why:** esperar el merge costaba horas de sesión y casi siempre acababa en el tope sin verlo; el destrabe nocturno ya
retoma lo que se queda colgado.

**How to apply:** `/cerrar-total` en modo cola: auto-merge puesto, la espera corta del `CLAUDE.md` (solo hasta saber si
choca), y cierre. Ver [[no-esperar-ci-ajeno]].
