# Arreglar el conflicto del PR 1828 de Yala: Perfil, temas, letra y nombres de Ajustes en la web (YAL-883)
---
escrito: 2026-12-31
toca: .claude/agent-memory/frank/reference_capturas_de_yala_web_sin_staging.md, Yala/App/AppBootstrapper.swift, Yala/App/Logic/Helpers/InsightsVisibilityUpload.swift, Yala/App/Services/AppPreferences.swift, Yala/App/Services/PreferenceSyncService.swift, Yala/App/Theme/TemaEnLaCuenta.swift, Yala/App/Theme/ThemeManager.swift, Yala/App/Views/Profile/PersonalDetailsView.swift, Yala/Resources/de.lproj/Localizable.strings, Yala/Resources/en-GB.lproj/Localizable.strings, Yala/Resources/en.lproj/Localizable.strings, Yala/Resources/es-419.lproj/Localizable.strings, Yala/Resources/es-AR.lproj/Localizable.strings, Yala/Resources/es-ES.lproj/Localizable.strings, Yala/Resources/es.lproj/Localizable.strings, Yala/Resources/fr.lproj/Localizable.strings, Yala/Resources/it.lproj/Localizable.strings, Yala/Resources/ja.lproj/Localizable.strings, Yala/Resources/nl.lproj/Localizable.strings, Yala/Resources/pl.lproj/Localizable.strings, Yala/Resources/pt-BR.lproj/Localizable.strings, Yala/Resources/pt-PT.lproj/Localizable.strings, Yala/Resources/pt.lproj/Localizable.strings, Yala/Resources/zh-Hans.lproj/Localizable.strings, Yala/Services/CloudSync/PreferenceMergeLogic.swift, Yala/Utils/DataWipeService.swift, Yala/Utils/L10n.swift, YalaTests/CloudSync/PreferenceMergeLogicTests.swift, YalaTests/DataWipeServiceTests.swift, YalaTests/Groups/GroupsOnlySignUpPreferenceResetTests.swift, YalaTests/Paridad3EstadisticasFiltros/ResumenEnLaCuentaTests.swift, YalaTests/Paridad3PerfilAjustes/Paridad3PerfilAjustesTests.swift, capturas/2026-12-31-paridad3-perfil-ajustes/antes-1-ajustes.webp, capturas/2026-12-31-paridad3-perfil-ajustes/antes-2-perfil.webp, capturas/2026-12-31-paridad3-perfil-ajustes/antes-3-letra-doble.webp, capturas/2026-12-31-paridad3-perfil-ajustes/despues-1-ajustes.webp, capturas/2026-12-31-paridad3-perfil-ajustes/despues-2-temas.webp, capturas/2026-12-31-paridad3-perfil-ajustes/despues-3-temas-pro.webp, capturas/2026-12-31-paridad3-perfil-ajustes/despues-4-perfil.webp, capturas/2026-12-31-paridad3-perfil-ajustes/despues-5-letra-doble.webp
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1828 («Perfil, temas, letra y nombres de Ajustes en la web (YAL-883)», https://github.com/jur211296/Yala/pull/1828) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en .claude/agent-memory/frank/reference_capturas_de_yala_web_sin_staging.md, webapp/src/client/app/Panel.tsx, webapp/src/client/app/ajustes/Listas.tsx. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1828 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-31-paridad3-perfil-ajustes 2.4` y
   `git switch -C encargo/2026-12-31-paridad3-perfil-ajustes --track origin/encargo/2026-12-31-paridad3-perfil-ajustes`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-31-paridad3-perfil-ajustes` y empuja con `HEAD:encargo/2026-12-31-paridad3-perfil-ajustes`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-31-paridad3-perfil-ajustes` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1828 --json autoMergeRequest`); si no,
   `gh pr merge 1828 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1828, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1828 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- Panel sin cuentas: queda lo de `2.4` (la tarjeta «Sin cuentas» de YAL-882), que sustituye a la línea que el PR solo reescribía.
- Gasto de grupo: queda el reparto en cuatro formas de YAL-902; la nota «a partes iguales» del PR ya no es cierta ahí y se va. Sigue al pasar un registro a un grupo.
- Ajustes › Ayuda: conviven «Tutoriales» (2.4) y «Recomendar Yala» (PR). Dividir boleta: escribirla (2.4) y dictarla en el idioma de voz (PR).
- El rebase quitaba los dos colores de la nota de salud en los temas de Pro, que vivían en un merge intermedio: se repusieron.
