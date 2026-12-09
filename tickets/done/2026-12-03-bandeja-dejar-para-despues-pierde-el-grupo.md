---
id: 2026-12-03-bandeja-dejar-para-despues-pierde-el-grupo
status: done
priority: medium
area: inbox
created: 2026-12-03
updated: 2026-12-05
card: tablero-bandeja-dejar-para-despues-con-un-grupo-8ump
source: hallazgo h-4f168627b7 (cierre de la Bandeja, chip de grupo, 22-nov), fuera del lote A de 2.3.1 · card tablero-bandeja-dejar-para-despues-con-un-grupo-8ump
---

# Bandeja: «Dejar para después» con un grupo elegido no guarda el grupo

## El síntoma

En el editor de un borrador de la Bandeja eliges un grupo en el chip y tocas «Dejar para después». Al volver, el
borrador es un gasto personal: el grupo se perdió.

## Qué se midió (3-dic, `origin/2.3.1`)

`InboxDraftEditSheet.saveDraft()` guarda nota, monto, fecha, cuenta, categoría y etiquetas. El grupo elegido es solo
`@State` (`chosenGroupID`) e `InboxDraft` no tiene ningún campo donde guardarlo.

## Por qué no entró en el lote A

Guardarlo pide un campo nuevo en un `@Model` del store personal: campo nuevo de CloudKit (va en los cuatro `.ckdb` y se
despliega a Production antes de publicar, `swiftdata-cloudkit.md` L180) y columna nueva del canal de la nube (con su
`since`). Es una decisión de producto y de despliegue.

## Lo que hay que decidir (en la card)

- **A.** Campo nuevo con su despliegue: el borrador vuelve con su grupo.
- **B.** «Dejar para después» avisa de que el grupo no se guarda (o se apaga con un grupo elegido).

## Decisión y cierre (2026-12-05, lote nocturno D)

Jürgen eligió la **opción A** el 4-dic: campo nuevo que sincroniza con iCloud y con la nube.

- `InboxDraft.chosenGroupID: String?` (UUID del grupo en minúsculas, como `splitGroupZoneID`; un puntero a otro store, no
  una identidad). «Dejar para después» lo guarda; al abrir, el botón «Compartido» vuelve con el grupo si sigue elegible
  (`BandejaGrupoGuardadoLogic`); si no (saliste, se archivó, pasó a ingreso), vuelve vacío. Aprobar como personal lo
  vacía. Un borrador con grupo guardado no se aprueba deslizando ni en «Aprobar todo» (`requiresApprovalForm`): abre su
  editor, donde «Guardar» lo convierte en gasto del grupo.
- Borradores viejos y versiones anteriores: sin el campo salen personales; una versión anterior no lo conoce y lo ignora.
- iCloud: `CD_chosenGroupID STRING` en los dos `.ckdb` de desarrollo y en `pendingProductionDeploy`.
- Nube: `inbox_drafts.chosen_group_id` (`since: 13`), manifest v13, apunte y reemisión al subir de versión, DDL de staging,
  migración `qa/cloud/g40_01_*` con marcha atrás y conductor, tests del gateway a v13.
- Pruebas: `YalaTests/BandejaGrupoGuardado/` (regla, cableado del editor, canal v12 → v13 entre dos teléfonos).

## Lo que le queda a Jürgen ANTES de publicar 2.3.1 (nada de esto se corrió)

Un build que escriba el campo nuevo sin el esquema en Production pierde ese campo sin avisar. En este orden:

1. **iCloud (CloudKit Dashboard).** En los dos contenedores, `iCloud.com.jurgenschmidt.yala` y `iCloud.com.jurgenschmidt.yala.dev`:
   Schema → Development → *Deploy Schema Changes…* a Production. La lista debe traer **solo** el alta de
   `CD_chosenGroupID` (tipo `STRING`) en el record type `CD_InboxDraft`. Si trae cualquier otra cosa, cancelar.
2. **Supabase**, staging primero y producción después (proyectos en `docs/RUNBOOK-staging-ddl.md`):
   `bash qa/cloud/g40_01-remote.sh staging apply`, comprobar con `… staging state` (`chosen_group_id text YES`), y
   luego lo mismo con `production`. El SQL es `qa/cloud/g40_01_inbox_draft_chosen_group.sql` (marcha atrás:
   `g40_01_rollback.sql`).
3. **Gateway (Worker con manifest v13), SOLO después del paso 2**: `cd gateway && npm ci && npm run deploy:staging` y,
   con el paso 2 ya en producción, `npm run deploy:production`. Ese despliegue lleva también lo del lote C (reintento ante
   D1 saturada y el código de Gmail) si ya entró en `2.3.1`. Comprobar: `curl -s -A yala <gateway>/config` trae
   `"manifestVersion":13`.
4. **Re-exportar los `.ckdb`** con `cktool export-schema` (los ocho) y vaciar
   `PersonalCloudKitSchemaParityTests.pendingProductionDeploy`: un caso de ese test falla en cuanto el campo aparece en
   el snapshot de producción. `scripts/asc-preflight.sh` para la subida a TestFlight mientras esa lista tenga algo.
