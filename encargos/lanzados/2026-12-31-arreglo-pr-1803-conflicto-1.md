# Arreglar el conflicto del PR 1803 de Yala: Conciliar en la web: cuotas, Bandeja, mover, ajustar, fotos y PDF con contraseña (YAL-868)
---
escrito: 2026-12-30
toca: .claude/agent-memory/frank/feedback_una_lectura_a_medias_no_se_concilia.md, .claude/agent-memory/frank/indice_lecciones_de_codigo.md, .claude/rules/datos-y-nube/fronteras-de-cuenta.md, .claude/rules/swiftdata-cloudkit.md, Yala/App/Services/AppPreferences.swift, Yala/Services/Chat/YalaIAChatRouting.swift, Yala/Services/CloudSync/AIConsentAccountSync.swift, Yala/Services/CloudSync/CloudSyncRuntime.swift, Yala/Utils/DataWipeService.swift, YalaTests/CloudSync/AIConsentAccountSyncTests.swift, YalaTests/CloudSync/CloudSyncRuntimeTests.swift, YalaTests/HallazgosLoteE/AtajoPermisoIAVersionTests.swift, capturas/2026-12-30-paridad2-yala-ia/antes-ajustes.png, capturas/2026-12-30-paridad2-yala-ia/antes-almuerzo-25.png, capturas/2026-12-30-paridad2-yala-ia/antes-chat-vacio.png, capturas/2026-12-30-paridad2-yala-ia/despues-ajustes.png, capturas/2026-12-30-paridad2-yala-ia/despues-almuerzo-25.png, capturas/2026-12-30-paridad2-yala-ia/despues-como-pedirle-390.png, capturas/2026-12-30-paridad2-yala-ia/despues-como-pedirle.png, capturas/2026-12-30-paridad2-yala-ia/despues-crear-pago-390.png, capturas/2026-12-30-paridad2-yala-ia/despues-crear-presupuesto.png, capturas/2026-12-30-paridad2-yala-ia/despues-inicio-390.png, capturas/2026-12-30-paridad2-yala-ia/despues-inicio.png, capturas/2026-12-30-paridad2-yala-ia/despues-nueva-y-deshacer.png, capturas/2026-12-30-paridad2-yala-ia/despues-permiso-390.png, capturas/2026-12-30-paridad2-yala-ia/despues-permiso.png, capturas/2026-12-30-paridad2-yala-ia/despues-privacidad-quitado.png, capturas/2026-12-30-paridad2-yala-ia/despues-privacidad.png, capturas/2026-12-30-paridad2-yala-ia/despues-sin-permiso-pide.png, capturas/2026-12-30-paridad2-yala-ia/despues-temas.png, capturas/2026-12-30-paridad2-yala-ia/despues-varios-390.png, capturas/2026-12-30-paridad2-yala-ia/despues-varios.png, capturas/2026-12-30-paridad3-conciliar/antes-1-subir.png, capturas/2026-12-30-paridad3-conciliar/antes-2-cuotas.png, capturas/2026-12-30-paridad3-conciliar/antes-3-cuenta.png, capturas/2026-12-30-paridad3-conciliar/antes-4-pie.png, capturas/2026-12-30-paridad3-conciliar/despues-1-subir.png, capturas/2026-12-30-paridad3-conciliar/despues-10-ajustado.png, capturas/2026-12-30-paridad3-conciliar/despues-11-clave.png, capturas/2026-12-30-paridad3-conciliar/despues-12-escaneado.png
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1803 («Conciliar en la web: cuotas, Bandeja, mover, ajustar, fotos y PDF con contraseña (YAL-868)», https://github.com/jur211296/Yala/pull/1803) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en webapp/src/worker/escrituraPersonal.ts. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1803 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-30-paridad3-conciliar 2.4` y
   `git switch -C encargo/2026-12-30-paridad3-conciliar --track origin/encargo/2026-12-30-paridad3-conciliar`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-30-paridad3-conciliar` y empuja con `HEAD:encargo/2026-12-30-paridad3-conciliar`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-30-paridad3-conciliar` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1803 --json autoMergeRequest`); si no,
   `gh pr merge 1803 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1803, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1803 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- `escrituraPersonal.ts` e `idiomas.test.ts`: las dos ramas añadían elementos a la misma lista; se quedan todos.
- `Conciliador.tsx`: se queda el lector nuevo del PR y la regla de la base «con saldo a favor no hay deuda» (CTA-13).
- Git no marcó un choque: la base movió `fotoReducida` a `apuntar/imagen.ts`. Se corrige la importación; sin eso, leer fotos fallaba.
- Asumido: la pantalla final del conciliador, que solo existe en el PR, sigue la misma regla CTA-13.
