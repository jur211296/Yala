---
id: cierre-2-4-y-nueva-subida-testflight
status: done
priority: high
area: release
created: 2026-12-24
updated: 2026-12-25
card: YAL-766
source: encargo 2026-12-24-cierre-2-4-y-nueva-subida-testflight (quinta y última; la cuarta fue el barrido, YAL-765)
---

# Cierre de 2.4 después de los tres lotes: build 9 en TestFlight

Card: https://linear.app/yala-pe/issue/YAL-766

## Resultado (25-dic, Max)

- **Subida:** Yala 2.4 (9) en TestFlight para «Test interno». **VALID**, `IN_BETA_TESTING`, notas en es-MX.
- **Base archivada:** el árbol de `origin/2.4` en `aa295aca0`, el merge de #1708, más el número de build.
- **PR abiertos:** #1709 y #1708 entraron sin choques. Queda #1695, borrador con material de la tienda de OpenAI, que no es de la app.
- **Controles:** preflight OK, app y cuatro extensiones en 2.4 (9) y firmadas, 5 dSYM en Sentry.
- **iCloud:** nada que desplegar.
- **Para Dan, no frena:** Yala web y el conector (#1701, #1709), `web8_03` en Supabase (#1706), y la migración `0012` con el gateway
  (#1702, #1705, #1706). Qué hay desplegado en Cloudflare y Supabase no se midió: la Max no tiene sesión de esas cuentas.
- Detalle: `docs/qa/testflight-2-4-build-9/inventario.md`. Resumen visual: https://claude.ai/artifact/WtbGYMeDSnhQC5zwVfZeW4
