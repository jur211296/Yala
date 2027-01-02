# Arreglar el conflicto del PR 1844 de Yala: Grupos en la web: configurar, administrar, invitar, entrar y traer un grupo (YAL-934)
---
escrito: 2026-12-31
toca: .claude/agent-memory/frank/feedback_una_linea_fuera_del_toca.md, Web/src/pages/invite.astro, Yala/App/ViewModels/GroupDetailViewModel.swift, Yala/App/Views/Groups/GroupDetailView.swift, Yala/App/Views/Groups/GroupMembersView.swift, Yala/Services/Groups/GroupBalanceService.swift, YalaTests/Paridad3GruposAdministrar/Paridad3GruposInvitarTests.swift, capturas/grupos-web-administrar/antes-ajustes.png, capturas/grupos-web-administrar/antes-invitacion.png, capturas/grupos-web-administrar/antes-invitar.png, capturas/grupos-web-administrar/antes-lista.png, capturas/grupos-web-administrar/antes-nuevo-grupo.png, capturas/grupos-web-administrar/antes-saldos.png, capturas/grupos-web-administrar/antes-salir.png, capturas/grupos-web-administrar/celular-ajustes.png, capturas/grupos-web-administrar/celular-invitar.png, capturas/grupos-web-administrar/celular-saldos.png, capturas/grupos-web-administrar/celular-traer-vista.png, capturas/grupos-web-administrar/celular-unirse.png, capturas/grupos-web-administrar/despues-ajustes-pie.png, capturas/grupos-web-administrar/despues-ajustes.png, capturas/grupos-web-administrar/despues-ceder.png, capturas/grupos-web-administrar/despues-eliminar-bloqueado.png, capturas/grupos-web-administrar/despues-emparejar.png, capturas/grupos-web-administrar/despues-invitacion.png, capturas/grupos-web-administrar/despues-invitar.png, capturas/grupos-web-administrar/despues-lista.png, capturas/grupos-web-administrar/despues-menu-miembro.png, capturas/grupos-web-administrar/despues-nuevo-grupo.png, capturas/grupos-web-administrar/despues-pares.png, capturas/grupos-web-administrar/despues-presupuesto.png, capturas/grupos-web-administrar/despues-quitar-con-deuda.png, capturas/grupos-web-administrar/despues-saldo-inicial.png, capturas/grupos-web-administrar/despues-saldos.png, capturas/grupos-web-administrar/despues-salir-de-todos-confirma.png, capturas/grupos-web-administrar/despues-salir-de-todos-resumen.png, capturas/grupos-web-administrar/despues-salir.png, capturas/grupos-web-administrar/despues-traer-vista.png, capturas/grupos-web-administrar/despues-unirse.png, capturas/grupos-web-administrar/iphone-miembros-admin.png
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1844 («Grupos en la web: configurar, administrar, invitar, entrar y traer un grupo (YAL-934)», https://github.com/jur211296/Yala/pull/1844) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/Grupos.tsx. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1844 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-31-yal-934-grupos-en-la-web-las-pantallas-para-configurar-a 2.4` y
   `git switch -C encargo/2026-12-31-yal-934-grupos-en-la-web-las-pantallas-para-configurar-a --track origin/encargo/2026-12-31-yal-934-grupos-en-la-web-las-pantallas-para-configurar-a`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-31-yal-934-grupos-en-la-web-las-pantallas-para-configurar-a` y empuja con `HEAD:encargo/2026-12-31-yal-934-grupos-en-la-web-las-pantallas-para-configurar-a`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-31-yal-934-grupos-en-la-web-las-pantallas-para-configurar-a` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1844 --json autoMergeRequest`); si no,
   `gh pr merge 1844 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1844, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1844 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- **Asistente de «Nuevo grupo» (YAL-936) y «Traer de Splitwise» (YAL-934):** se conservan los dos. La entrada de «Traer» va también en la
  primera pregunta del asistente, como en el iPhone (`AsistenteGrupoView.swift:137`); si solo quedara en el formulario, habría que
  pasar por «Usar formulario» para verla.
- **Los saldos traídos se apuntan una sola vez** (`apuntarTraido`): el asistente puede reintentar los ajustes de un grupo ya creado, y
  apuntarlos otra vez duplicaría los ya puestos.
- **El commit del orden de las deudas se salta:** `2.4` ya lo tiene, copiado de este PR por YAL-937, con su ticket y su cobertura.
- **Interfaz del gate:** el Swift del PR no cambió al rebasar. Corren las cuatro clases de miembros e invitación, no los 30 min completos.
