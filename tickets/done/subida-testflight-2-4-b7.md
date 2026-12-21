---
id: subida-testflight-2-4-b7
status: done
priority: high
area: release
created: 2026-12-21
updated: 2026-12-21
card: YAL-664
source: encargo 2026-12-21-subida-testflight-2-4-b7 (paso 2 de 2; el 1 fue el barrido, YAL-663)
---

# TestFlight 2.4 build 7 (subida)

Subir la build 7 de 2.4 al grupo interno con todo lo desarrollado dentro. Card: https://linear.app/yala-pe/issue/YAL-664

## Resultado (21-dic, Mini)

- **Subida:** Yala 2.4 (7) en TestFlight para «Test interno». Estado de procesado: **VALID**, `IN_BETA_TESTING`.
- **Base archivada:** `origin/2.4` en `98205d314` (merge de #1628) más el commit de versión. Ningún PR de 2.4 quedó fuera.
- **Controles:** preflight OK, app y cuatro extensiones en 2.4 (7) y firmadas, 5 dSYM en Sentry
  (`com.jurgenschmidt.yala@2.4+7`), notas de «Qué probar» en es-MX.
- **iCloud:** nada que desplegar.
- **Para Dan, no frena:** `web8_02` en Supabase, después el Worker con el manifiesto 19 y, aparte, la D1 `0011`, la web y el
  sitio (`/pro` da 404).
- Detalle: `docs/qa/testflight-2-4-build-7/inventario.md`. Resumen visual: https://claude.ai/artifact/QVQATcegyyhJizmE5oPuPA
