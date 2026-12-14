---
id: 2026-12-13-subida-testflight-2-4-build-2-hecha
status: done
updated: 2026-12-13
area: release
priority: high
created: 2026-12-13
card: YAL-423
---

# TestFlight 2.4 build 2 (subida)

## Cómo quedó

- El barrido dijo «sí», con la condición de que entrara la identidad de la Live Activity. Un primer intento paró
  porque #1465, #1466 y #1457 estaban frenados por el job `gateway` en rojo.
- El rojo venía de una prueba que dependía del día del reloj; se arregló en #1470 por decisión de Jürgen. Entraron los
  cuatro PR pendientes.
- Versión 2.4 (2) en el proyecto. iCloud, Supabase y el Worker estaban al día. El servidor de Apple Pay espera a Dan y no
  frena la app.
- Yala 2.4 (2) subida el 13-dic: preflight OK, extensión firmada, dSYM en Sentry, procesada (VALID) en el grupo «Test
  interno», con «Qué probar» en es-MX.
- Inventario y notas en `docs/qa/testflight-2-4-build-2/`.
