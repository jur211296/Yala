# Arreglar el conflicto del PR 1832 de Yala: Avisos, horas de silencio y tu IA conectada en la web (YAL-884)
---
escrito: 2027-01-01
toca: .claude/agent-memory/frank/indice_medir_y_entregar.md, .claude/agent-memory/frank/reference_capturas_de_yala_web_sin_staging.md, .claude/agent-memory/frank/reference_rebase_pierde_lo_del_merge_intermedio.md, .claude/rules/datos-y-nube/fronteras-de-cuenta.md, Yala/App/AppBootstrapper.swift, Yala/App/Logic/Avisos24/Ajustes24.swift, Yala/App/Logic/Avisos24/AvisosEnLaCuenta.swift, Yala/App/Logic/Helpers/InsightsVisibilityUpload.swift, Yala/App/Services/AppPreferences.swift, Yala/App/Services/PreferenceSyncService.swift, Yala/App/Theme/TemaEnLaCuenta.swift, Yala/App/Theme/ThemeManager.swift, Yala/App/ViewModels/NotificationsSettingsViewModel.swift, Yala/App/Views/Profile/PersonalDetailsView.swift, Yala/App/Views/Settings/NotificationsSettingsView.swift, Yala/Resources/de.lproj/Localizable.strings, Yala/Resources/en-GB.lproj/Localizable.strings, Yala/Resources/en.lproj/Localizable.strings, Yala/Resources/es-419.lproj/Localizable.strings, Yala/Resources/es-AR.lproj/Localizable.strings, Yala/Resources/es-ES.lproj/Localizable.strings, Yala/Resources/es.lproj/Localizable.strings, Yala/Resources/fr.lproj/Localizable.strings, Yala/Resources/it.lproj/Localizable.strings, Yala/Resources/ja.lproj/Localizable.strings, Yala/Resources/nl.lproj/Localizable.strings, Yala/Resources/pl.lproj/Localizable.strings, Yala/Resources/pt-BR.lproj/Localizable.strings, Yala/Resources/pt-PT.lproj/Localizable.strings, Yala/Resources/pt.lproj/Localizable.strings, Yala/Resources/zh-Hans.lproj/Localizable.strings, Yala/Services/CloudSync/PreferenceMergeLogic.swift, Yala/Services/Groups/GroupsOnlySignUpPreferenceReset.swift, Yala/Services/NotificationService.swift, Yala/Utils/DataWipeService.swift, Yala/Utils/L10n.swift, YalaTests/CloudSync/PreferenceMergeLogicTests.swift, YalaTests/DataWipeServiceTests.swift, YalaTests/Groups/GroupsOnlySignUpPreferenceResetTests.swift, YalaTests/Paridad3AvisosIa/AvisosEnLaCuentaTests.swift
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1832 («Avisos, horas de silencio y tu IA conectada en la web (YAL-884)», https://github.com/jur211296/Yala/pull/1832) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en webapp/src/worker/escrituraPersonal.ts. La sesión que lo abrió ya cerró. Es el relanzamiento
2 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1832 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-31-paridad3-avisos-ia 2.4` y
   `git switch -C encargo/2026-12-31-paridad3-avisos-ia --track origin/encargo/2026-12-31-paridad3-avisos-ia`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-31-paridad3-avisos-ia` y empuja con `HEAD:encargo/2026-12-31-paridad3-avisos-ia`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-31-paridad3-avisos-ia` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1832 --json autoMergeRequest`); si no,
   `gh pr merge 1832 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1832, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1832 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- El único choque es la lista de funciones de escritura de `webapp/src/worker/escrituraPersonal.ts`, en dos commits: se quedan las de los dos lados (devoluciones, apariencia y avisos).
- El PR #1828 choca en el mismo sitio y va entero dentro de este: no se toca; al entrar este, queda sin cambios propios.
- Asumido: la lista sigue en una sola línea, aunque por eso choque con cada función nueva. Partirla es un cambio que el conflicto no pide.
- Asumido: no se repite el revisor con checklist; el código de la app es idéntico, commit a commit, al que ya revisó.
