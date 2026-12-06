---
name: build-2-de-2-3-1-espera-el-campo-de-icloud
description: La build 2 de 2.3.1 (verificar los tirones en TestFlight) quedó parada el 5-dic-2026 porque Producción de iCloud no tiene CD_InboxDraft.CD_chosenGroupID; el «antes» ya está medido
metadata:
  type: project
  indice: estado-del-trabajo
  titulo: "Build 2 de 2.3.1 espera el campo de iCloud"
---

El 5-dic-2026 (noche, Max) la sesión de verificar los tirones en TestFlight no subió la build 2: el lote D de 2.3.1
(«Dejar para después» guarda el grupo) escribe `CD_InboxDraft.CD_chosenGroupID` y el esquema de Producción del contenedor
`iCloud.com.jurgenschmidt.yala` no lo tiene (medido con `cktool export-schema`; Desarrollo sí). El preflight lo frena.
Se dejó checkpoint nocturno con card «Espera decisión»: lo despliega Dan con el OK de Jürgen.

**Why:** una build que escribe un campo que Producción no tiene ve rechazados esos registros sin aviso: la Bandeja de
quien use iCloud dejaría de sincronizar.

**How to apply:** la continuación mide primero si el campo ya está en Producción (`cktool export-schema`), retira la
entrada de `pendingProductionDeploy` y re-exporta el `.ckdb`; después sube y mide el «después» con los guiones de
`docs/rendimiento-2-3-1/verificacion/scripts/` (el «antes» de la build 1 ya está en el informe de esa carpeta).
Relacionado: [[campo-de-icloud-pendiente-frena-la-subida]], [[medir-testflight-con-instruments]].
