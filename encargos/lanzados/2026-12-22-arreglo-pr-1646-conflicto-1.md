# Arreglar el conflicto del PR 1646 de Yala: fix(gateway): el aviso único respeta el silencio, y la tarjeta trae cuenta regresiva y marca de unid
---
escrito: 2026-12-21
toca: encargos/lanzados/2026-12-21-tanda-gateway-liveactivity-silencio-y-cuenta-2026-12-21.md, gateway/src/mail/liveactivity.ts, gateway/src/mail/liveactivityCorreo/contrato.ts, gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/src/mail/notify.ts, gateway/test/liveactivity-correo-completa-applepay/completa.test.ts, gateway/test/liveactivity-correo.test.ts, gateway/test/liveactivity-silencio-nocturno/silencio.test.ts
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1646 («fix(gateway): el aviso único respeta el silencio, y la tarjeta trae cuenta regresiva y marca de unid», https://github.com/jur211296/Yala/pull/1646) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: docs/DECISIONS.md choca y el driver no lo resolvió solo (los dos lados cambiaron lo mismo). La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1646 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-21-tanda-gateway-liveactivity-silencio-y-cuenta-2026-12-21 2.4` y
   `git switch -C encargo/2026-12-21-tanda-gateway-liveactivity-silencio-y-cuenta-2026-12-21 --track origin/encargo/2026-12-21-tanda-gateway-liveactivity-silencio-y-cuenta-2026-12-21`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-21-tanda-gateway-liveactivity-silencio-y-cuenta-2026-12-21` y empuja con `HEAD:encargo/2026-12-21-tanda-gateway-liveactivity-silencio-y-cuenta-2026-12-21`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-21-tanda-gateway-liveactivity-silencio-y-cuenta-2026-12-21` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1646 --json autoMergeRequest`); si no,
   `gh pr merge 1646 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1646, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1646 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.
