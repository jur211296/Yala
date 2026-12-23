# Arreglar el conflicto del PR 1674 de Yala: El abanico del «+»: cada nombre sale de su botón, con su color
---
escrito: 2026-12-23
toca: .claude/agent-memory/frank/MEMORY.md, .claude/agent-memory/frank/feedback_diseno_con_voto_final_de_jurgen.md, .claude/agent-memory/frank/feedback_mascota_separada_y_sin_amarillo.md, Yala/App/Logic/MascotaGruposFrase.swift, Yala/App/Theme/DesignTokens.swift, Yala/App/Views/Panel/FinancialScoreCompactCard.swift, Yala/App/Views/Settings/PersonalizationSettingsView.swift, Yala/App/Views/Settings/YalaIAMascota/YalaIAMascotaSettingsView.swift, Yala/App/Views/Shared/BotonMas.swift, Yala/App/Views/Shared/GotaVivaSobreElMas.swift, Yala/Resources/de.lproj/MascotaGrupos.strings, Yala/Resources/de.lproj/MascotaVacios.strings, Yala/Resources/en-GB.lproj/MascotaGrupos.strings, Yala/Resources/en-GB.lproj/MascotaVacios.strings, Yala/Resources/en.lproj/MascotaGrupos.strings, Yala/Resources/en.lproj/MascotaVacios.strings, Yala/Resources/es-419.lproj/MascotaGrupos.strings, Yala/Resources/es-419.lproj/MascotaVacios.strings, Yala/Resources/es-AR.lproj/MascotaGrupos.strings, Yala/Resources/es-AR.lproj/MascotaVacios.strings, Yala/Resources/es-ES.lproj/MascotaGrupos.strings, Yala/Resources/es-ES.lproj/MascotaVacios.strings, Yala/Resources/es.lproj/MascotaGrupos.strings, Yala/Resources/es.lproj/MascotaVacios.strings, Yala/Resources/fr.lproj/MascotaGrupos.strings, Yala/Resources/fr.lproj/MascotaVacios.strings, Yala/Resources/it.lproj/MascotaGrupos.strings, Yala/Resources/it.lproj/MascotaVacios.strings, Yala/Resources/ja.lproj/MascotaGrupos.strings, Yala/Resources/ja.lproj/MascotaVacios.strings, Yala/Resources/nl.lproj/MascotaGrupos.strings, Yala/Resources/nl.lproj/MascotaVacios.strings, Yala/Resources/pl.lproj/MascotaGrupos.strings, Yala/Resources/pl.lproj/MascotaVacios.strings, Yala/Resources/pt-BR.lproj/MascotaGrupos.strings, Yala/Resources/pt-BR.lproj/MascotaVacios.strings, Yala/Resources/pt-PT.lproj/MascotaGrupos.strings, Yala/Resources/pt-PT.lproj/MascotaVacios.strings, Yala/Resources/pt.lproj/MascotaGrupos.strings, Yala/Resources/pt.lproj/MascotaVacios.strings
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1674 («El abanico del «+»: cada nombre sale de su botón, con su color», https://github.com/jur211296/Yala/pull/1674) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: docs/DECISIONS.md choca y el driver no lo resolvió solo (los dos lados cambiaron lo mismo). La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1674 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-22-abanico-mas-diseno 2.4` y
   `git switch -C encargo/2026-12-22-abanico-mas-diseno --track origin/encargo/2026-12-22-abanico-mas-diseno`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-22-abanico-mas-diseno` y empuja con `HEAD:encargo/2026-12-22-abanico-mas-diseno`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-22-abanico-mas-diseno` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1674 --json autoMergeRequest`); si no,
   `gh pr merge 1674 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1674, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1674 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- **¿Qué choca?** Solo `docs/DECISIONS.md`: cada lado agregó decisiones del 22-dic arriba y regeneró el índice. Fuera de ese archivo, los dos lados se unen solos.
- **¿Qué se conserva?** Las tres decisiones: los despliegues pasan solos a Dan (del PR), el diseño visual en modo manual y el lote de las 07:18 (de `2.4`).
- **¿Qué orden lleva el índice?** El que ya tiene `2.4`, con la línea nueva arriba. Regenerarlo reordena las entradas del mismo día y volvería a chocar con los demás PR.
- **¿Código?** Ninguno: el conflicto no lo pide.
