Yala
# Retomar la verificación de los tirones: subir la build 2 de 2.3.1 y medir el después en el iPhone 14
---
toca: Yala.xcodeproj/project.pbxproj, Cloudkit Schemas/yala-development.ckdb, Cloudkit Schemas/yala-production.ckdb, Cloudkit Schemas/yala_dev-development.ckdb, Cloudkit Schemas/yala_dev-production.ckdb, YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift, docs/qa/testflight-2-3-1-build-2/, docs/rendimiento-2-3-1/verificacion/, tickets/backlog/2026-12-05-tirones-2-3-1-verificar-en-testflight.md, tickets/done/2026-12-05-tirones-2-3-1-verificar-en-testflight.md, encargos/lanzados/2026-12-05-tirones-2-3-1-verificar-en-testflight.md
esfuerzo: high
cierre: cierra-sola
card: tablero-verificar-en-testflight-con-datos-reales-cumc
---

GO de Jürgen (6-dic, 01:22 Lima): «que suba lo que le falta a la sesión para que termine». Continuación del checkpoint nocturno de `Yala/tirones-2-3-1-verificar-en-testflight` (PR borrador #1348, rama `encargo/2026-12-05-tirones-2-3-1-verificar-en-testflight`). Lee su cuerpo, su checkpoint y el encargo original `encargos/lanzados/2026-12-05-tirones-2-3-1-verificar-en-testflight.md` (o `~/Claude/entregas/2026-12-05-tirones-verificacion/tirones-2-3-1-verificar-en-testflight.md`): sigue valiendo todo, incluida la regla DATOS REALES SIN RASTRO, salvo lo que cambia aquí.

## Lo que ya cambió
- Dan desplegó el lote D a las 01:32 Lima: `CD_InboxDraft.CD_chosenGroupID` (STRING) en Producción de `iCloud.com.jurgenschmidt.yala` y `.yala.dev`; Supabase `g40_01` (`chosen_group_id`) en staging y producción; gateway v13 en los dos. Sus exportaciones de esquema están en `~/Claude/worktrees/dan-lote-d-schemas/` de la Mini.
- Dan no tocó el repo. Esta sesión re-exporta los `.ckdb` de `yala` y `yala_dev` (development y production) con `cktool export-schema` (en tmux funciona; por ssh el Llavero falla) y quita `CD_InboxDraft.CD_chosenGroupID` de `pendingProductionDeploy` en `PersonalCloudKitSchemaParityTests`, que queda vacío. Comprueba que la prueba pasa.

## Qué se pide
1. Retoma desde la rama del PR #1348 rebasada sobre `origin/2.3.1`. Si las mediciones del «antes» en la build 1 ya están guardadas en el checkpoint, no las repitas.
2. Re-exporta los esquemas y vacía `pendingProductionDeploy` (arriba). `cktool` en solo lectura salvo la exportación: no despliegues nada.
3. Sube la 2.3.1 build 2 con la receta del encargo original (`asc` para confirmar que el 2 sigue libre, `scripts/asc-preflight.sh` en OK, extensión firmada, grupo interno). Si el preflight frena por otra causa, `BLOQUEANTE:` con su salida y sin subir.
4. Actualiza el iPhone 14 a la build 2 desde TestFlight, mide el «después» y compara con el «antes», como pide el encargo original.
5. Saca el PR #1348 de borrador, déjalo en auto-merge y cierra sin esperar el CI. Entrega: artifact visual de Claude con antes y después.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar». La card «Espera decisión» de este trabajo pasa a done al cerrar.

## Paso 0 — decisiones (resueltas en autónomo (bypass), modo nocturno, 6-dic 01:40 Lima, Frank en la Max)

1. **Base.** El commit del checkpoint (#1348) se reaplica sobre `origin/2.3.1` (6894a6946, ya trae el tirones 7 y el
   barrido) y se empuja a la rama del PR #1348 con `--force-with-lease`: el encargo pide sacar ESE PR de borrador.
2. **El «antes» no se repite**: está en `docs/rendimiento-2-3-1/verificacion/antes/` (pasada de las 21:38 del 5-dic).
3. **Esquemas medidos** con `cktool export-schema` (solo lectura): Producción de `yala` y `yala.dev` ya tiene
   `CD_InboxDraft.CD_chosenGroupID STRING` y Development coincide con Production. Se copian los cuatro `yala*` y
   `pendingProductionDeploy` queda `[:]`. Los `groups*` no se tocan (fuera de `toca:` y sin cambio en este lote).
4. **Build 2 desde la Max** (vale la Mini o la Max, CLAUDE.md), archivada dentro del tmux de la sesión, con
   `CURRENT_PROJECT_VERSION = 2` en los 24 bloques. Sin preflight en OK no se sube.
5. **«Después»** con los mismos guiones y la misma ruta que el «antes», tras actualizar desde TestFlight sin borrar ni
   reinstalar. Solo se mira: ningún dato creado, editado ni borrado.
6. **Gate**: el diff de código es un test y los `.ckdb`; se corre `/gate` completo antes del commit.
