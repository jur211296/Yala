Yala
# Subir Yala 2.4 build 6 a TestFlight (continuación tras despliegue CloudKit Production)
---
escrito: 2026-12-18
toca: "Cloudkit Schemas/yala-production.ckdb", "Cloudkit Schemas/yala_dev-production.ckdb", YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift, Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-4-build-6/inventario.md, docs/qa/testflight-2-4-build-6/notas-que-probar.txt, tickets/blocked/subida-testflight-2-4-b6.md, tickets/done/subida-testflight-2-4-b6.md
cierre: cierra-sola
esfuerzo: medium
card: YAL-612
release: no
---

Escrito: 2026-12-18 22:50 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 y en la rama del checkpoint antes de trabajar.

Continuación del checkpoint nocturno 01MA63K8TGAAWB21FXZGSC9K4A (sesión «subida-testflight-2-4-b6», card YAL-612), encolada con el GO explícito de Jürgen del 18-dic a las 22:46 Lima en el chat de Frank (mensaje «Go», decisión t2479u, recibo 01MA66KTTW2K25KH0GPBKYF2PP). Dan desplegó CD_installmentPrepaidCount (INT(64)) a Production en iCloud.com.jurgenschmidt.yala y en iCloud.com.jurgenschmidt.yala.dev, y se verificó en vivo hoy a las 22:26 PET: solo entró esa alta, sin borrados ni otros cambios. Build para el grupo interno; no se envía a la tienda. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar» (salvo lo que gaste dinero: no gastar).

## Contexto
- Checkpoint: /Users/jur/Claude/flota/checkpoints/01MA63K8TGAAWB21FXZGSC9K4A (contexto.md, manifiesto.json, progreso.json; verificado íntegro). Lee la sección «Para la continuación» de contexto.md.
- Rama del checkpoint: encargo/2026-12-18-subida-testflight-2-4-b6 en origin, commit 09071cf41c09dfed46968138f41892d9df3c4e50. PR en borrador: #1600 (https://github.com/jur211296/Yala/pull/1600), contra 2.4.
- Ya hecho en la sesión anterior: versión 2.4 (6) en los 28 bloques de Yala.xcodeproj/project.pbxproj, compilación Release limpia, control de subida sin claves embebidas y con Sentry válido (frenaba solo por el campo de iCloud), inventario en docs/qa/testflight-2-4-build-6/inventario.md, notas en docs/qa/testflight-2-4-build-6/notas-que-probar.txt, registro en tickets/blocked/subida-testflight-2-4-b6.md. El campo quedó importado en Development de los dos contenedores.
- Encargo original: cuerpo 01MA5T2YWFZTAK72FDXNE2386Z de la cola (~/Claude/flota/coordinador/cuerpos/) y encargos/lanzados/2026-12-18-subida-testflight-2-4-b6.md en la rama. Receta: la de la build 5 (PR #1545, docs/qa/testflight-2-4-build-5/) y docs/RELEASE-CHECKLIST-2.1.md.
- Entregas de la sesión anterior: /Users/jur/Claude/entregas/2026-12-18-subida-testflight-2-4-b6/ (inventario, notas, registro, salida del preflight).

## Qué se pide
1. Retoma desde el checkpoint: parte tu rama de origin/encargo/2026-12-18-subida-testflight-2-4-b6 (commit 09071cf41c09) y sigue en el PR #1600 (si no puedes reutilizar esa rama y ese PR, explica por qué en el cierre y enlaza el PR nuevo al #1600).
2. Confirma con xcrun cktool export-schema --environment production en iCloud.com.jurgenschmidt.yala y en iCloud.com.jurgenschmidt.yala.dev que CD_TransactionItem.CD_installmentPrepaidCount (INT64) ya está en Production. Solo lectura. Si en algún contenedor falta, no subas: BLOQUEANTE: con el contenedor y lo que midió.
3. Si está: re-exporta y actualiza "Cloudkit Schemas/yala-production.ckdb" y "Cloudkit Schemas/yala_dev-production.ckdb" con lo que hay hoy en Production, y limpia las entradas de pendingProductionDeploy en YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift. Corre PersonalCloudKitSchemaParityTests compilando una vez (build-for-testing, simulador por su id, -derivedDataPath propio) y filtrando con test-without-building; recompila solo si cambia código.
4. Haz un único rebase sobre origin/2.4 antes de archivar y de dejar listo el PR, con lo que ya esté en origin/2.4 en ese momento (p. ej. el PR #1601 del lote nocturno). Si 2.4 no se movió, sigue.
5. gh pr list -R jur211296/Yala --state open --base 2.4: revisa los PR de 2.4 abiertos sin quedarte a que terminen; si alguno queda fuera de la base archivada, sube igual y anótalo en notas, inventario y cierre.
6. Corre bash scripts/asc-preflight.sh <ruta-al-.xcarchive> antes de subir. Si frena, no edites el script y no subas: BLOQUEANTE: con su salida. Archiva y sube Yala 2.4 build 6 a TestFlight como la build 5 (firma automática, exportar y subir con asc xcode export --wait), comprueba versión y build en la app y en cada extensión, extensiones firmadas, dSYM en Sentry (com.jurgenschmidt.yala@2.4+6), distribución al grupo interno «Test interno» y procesamiento VALID en App Store Connect.
7. Pega las notas de docs/qa/testflight-2-4-build-6/notas-que-probar.txt en TestFlight como «Qué probar» (es-MX); ajústalas solo si algo cambió.
8. Mueve tickets/blocked/subida-testflight-2-4-b6.md a tickets/done/subida-testflight-2-4-b6.md con el resultado, y actualiza el inventario.
9. Quita el borrador al PR #1600, déjalo en auto-merge contra 2.4 tomando el turno de merge con turno_merge.py, y no esperes CI ni merge.

## Cómo se sabe que está bien
- PersonalCloudKitSchemaParityTests en verde con pendingProductionDeploy vacío para ese campo, y los dos .ckdb de Production del repo iguales a lo exportado.
- 2.4 build 6 procesada en TestFlight para el grupo interno, con Sentry activo, preflight en OK, extensiones firmadas y notas en es-MX; registro en tickets/done/subida-testflight-2-4-b6.md; PR #1600 sin borrador y en auto-merge.
- O la subida no se hizo por un BLOQUEANTE: real, explicado para Jürgen.

## Qué NO hay que tocar
- NUNCA despliegues a CloudKit Production, Cloudflare/Worker ni Supabase: el despliegue de CloudKit ya lo hizo Dan. cktool solo para exportar (lectura).
- Fuera de toca: solo lo mínimo. Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros.
- No enviar a la tienda. No subir una build sin Sentry o con el preflight en rojo.
- Datos reales de Jürgen: no se tocan. En el iPhone 14 de QA solo Debug-Dev, nunca cerrar sesión ni desinstalar, reinstalar o actualizar TestFlight; nunca el iPhone personal de Jürgen. Yala Dev solo con test@yala-app.pe.
- Los .ckdb sin commitear de ~/Yala no se tocan.
- Gasto: nada fuera del plan de Claude.

## Pruebas y dispositivos
- Normalmente no hace falta simulador salvo para PersonalCloudKitSchemaParityTests. Permiso para un segundo simulador (tope 2 en la Max, 1 en la Mini) o el iPhone 14 por DeviceMCP solo con Debug-Dev, si de verdad hace falta.
- Al arrancar y al cerrar: borra el DerivedData de esta sesión, el .xcarchive temporal y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## Reglas de la sesión
- Rama base 2.4. Un solo rebase sobre origin/2.4, antes de archivar y dejar listo el PR.
- Commits y PR sin firma de IA.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», con el número de build, la base archivada y el estado de TestFlight.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

- **Rama y PR:** la rama del checkpoint está tomada por el worktree viejo, así que se trabaja en una local nueva que nace de su commit (`09071cf41`) y se empuja a `encargo/2026-12-18-subida-testflight-2-4-b6`: se reutiliza el mismo PR (#1600).
- **CloudKit:** solo `cktool export-schema` (lectura). Si falta el campo en un contenedor, BLOQUEANTE y no se sube. Medido: está en los dos.
- **Rebase:** uno solo, antes de compilar y archivar (2.4 en `7315606bb`, con #1595). #1601 queda fuera: no toca la app.
- **Notas de «Qué probar»:** se pegan tal cual; #1601 no cambia nada para quien prueba, así que no entra en las notas.
- **Gate:** build de los dos schemes, paridad de esquema, sin XCUITest (ninguna clase pasa por lo tocado), revisor no aplica.
- **Ticket:** a `tickets/done/` con el resultado; inventario actualizado.
