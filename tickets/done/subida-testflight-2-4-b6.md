---
id: subida-testflight-2-4-b6
status: done
priority: high
area: release
created: 2026-12-18
updated: 2026-12-18
card: YAL-612
source: encargo 2026-12-18-subida-testflight-2-4-b6 (cadena de cierre de 2.4, paso 3 de 3) y su continuación
---

# TestFlight 2.4 build 6 (subida)

Subir la build 6 de 2.4 al grupo interno con todo lo desarrollado dentro. Card: https://linear.app/yala-pe/issue/YAL-612

## Resultado (18-dic, continuación de las 22:49 Lima, Mini)

- **Subida:** Yala 2.4 (6) en TestFlight para «Test interno». Estado de procesado: **VALID**, `IN_BETA_TESTING`.
- **iCloud:** `CD_installmentPrepaidCount` medido en Production de `iCloud.com.jurgenschmidt.yala` y `.yala.dev`
  (lo desplegó Dan). Los `.ckdb` de Production del repo, re-exportados; `pendingProductionDeploy` vacío y
  `PersonalCloudKitSchemaParityTests` en verde.
- **Base archivada:** `origin/2.4` en `7315606bb` (con #1595) más los commits de la rama. Fuera: #1601, que no toca la app.
- **Controles:** preflight OK, app y cuatro extensiones en 2.4 (6) y firmadas, 5 dSYM en Sentry
  (`com.jurgenschmidt.yala@2.4+6`), notas de «Qué probar» en es-MX.
- Detalle: `docs/qa/testflight-2-4-build-6/inventario.md`.

## Primera sesión (22:00, frenada)

No se subió porque el campo no estaba en Production y el preflight lo frenó. Quedó listo todo lo demás: versión 2.4 (6),
compilación Release, inventario y notas.
