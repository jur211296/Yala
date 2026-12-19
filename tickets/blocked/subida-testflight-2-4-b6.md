---
id: subida-testflight-2-4-b6
status: blocked
priority: high
area: release
created: 2026-12-18
updated: 2026-12-18
card: YAL-612
source: encargo 2026-12-18-subida-testflight-2-4-b6 (cadena de cierre de 2.4, paso 3 de 3)
---

# TestFlight 2.4 build 6 (subida)

Subir la build 6 de 2.4 al grupo interno con todo lo desarrollado dentro. Card: https://linear.app/yala-pe/issue/YAL-612

## Cómo quedó (18-dic, 22:00 Lima, Mini)

- **No se subió: falta desplegar `CD_installmentPrepaidCount` (INT64, `CD_TransactionItem`) a Production** en
  `iCloud.com.jurgenschmidt.yala` y `iCloud.com.jurgenschmidt.yala.dev`. La build lo escribe al adelantar cuotas y,
  sin él en Production, iCloud rechaza el registro entero. El preflight frena, como debe.
- Ya está en Development de los dos contenedores (importado por esta sesión). En la consola queda solo «Deploy Schema
  Changes…» a Production.
- Listo para la continuación: versión 2.4 (6) en el proyecto, compilación Release limpia, Sentry válido en la Mini,
  inventario y notas en `docs/qa/testflight-2-4-build-6/`.
- La sesión queda en `tickets/blocked/` y no en `tickets/done/` (el `toca:` decía `done/`): la subida no está hecha.

## Para continuar

1. Comprobar con `xcrun cktool export-schema --environment production` que el campo está en los dos contenedores.
2. Vaciar `pendingProductionDeploy` en `YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift`, re-exportar
   `Cloudkit Schemas/yala-production.ckdb` y `yala_dev-production.ckdb`, y correr `PersonalCloudKitSchemaParityTests`.
3. Si #1595 sigue abierto, meterlo. Archivar, preflight, exportar y subir con la receta de la build 5
   (`docs/qa/testflight-2-4-build-6/inventario.md`, «Lo que falta para subir»). Pegar las notas en «Qué probar» (es-MX).
4. Mover este ticket a `tickets/done/`.
