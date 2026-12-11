---
name: campo-de-icloud-pendiente-frena-la-subida
description: Antes de archivar una build de TestFlight, mirar pendingProductionDeploy y el esquema vivo de Producción con cktool (hay token en la Mini); un campo sin desplegar para la subida y es decisión de Dan y Jürgen.
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Campo de iCloud pendiente frena la subida"
---

Medido el 2026-11-25 (build 9 de 2.3, Mini): la build escribía `CD_InboxDraft.CD_joinRecordRaw` y Producción no lo
tenía. Lo vi tarde, después del barrido, al leer `scripts/asc-preflight.sh`.

- **Mira primero** `PersonalCloudKitSchemaParityTests.pendingProductionDeploy`: si no está vacío, la subida se para
  (el preflight lo frena y en TestFlight la cuenta dejaría de sincronizar sin aviso).
- **El esquema vivo se lee en la Mini** con `xcrun cktool export-schema --team-id 3WKFFVD66J --container-id
  iCloud.com.jurgenschmidt.yala --environment production --output-file <scratchpad>` (el token de gestión ya está
  guardado; `cktool get-teams` lo confirma). La lista del test puede ir por detrás del despliegue real.
- **Desplegar a Producción no es mío**: CloudKit Console (cktool no despliega a Producción), Dan con el OK de Jürgen.
  En nocturno: checkpoint y card «Espera decisión».

- **Medido el 2026-12-11 (2.4 build 1, Max):** `cktool export-schema` también funciona en la Max. Dan desplegó a
  Producción y avisó «listos», pero no tocó el repo: la sesión de subida tuvo que re-exportar los cuatro
  `Cloudkit Schemas/yala*.ckdb` y vaciar `pendingProductionDeploy` (+ correr la paridad) antes del preflight. Cuéntalo
  en el plan de la subida desde el principio: no es trabajo de Dan.

**How to apply:** en cualquier encargo de subida, este chequeo va en el Paso 0, antes del barrido, para que la card
salga a primera hora y no al final. Relacionado: [[upload-ok-no-es-build-aceptado]].
