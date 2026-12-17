---
id: 2026-12-16-subida-testflight-2-4-build-5
status: done
updated: 2026-12-17
area: release
priority: high
created: 2026-12-16
card: YAL-525
---

# TestFlight 2.4 build 5 (subida)

Subir la build 5 de 2.4 al grupo interno con todo lo desarrollado dentro. Card: https://linear.app/yala-pe/issue/YAL-525

## Cómo quedó

- Yala 2.4 (5) subida el 17-dic sobre `c13627fa3`, con los 57 PR del #1486 al #1542 dentro: preflight OK, extensiones firmadas,
  dSYM y commits en Sentry, procesada (VALID) en prueba interna, con «Qué probar» en es-MX.
- No viene invitar a un grupo por correo: falta construirla (YAL-40). Tampoco el pulido chico, a medias (YAL-521).
- iCloud, Supabase y el Worker, al día para la app. De Dan: `web4_01` y `web5_01` (solo la web) y el gateway de #1498.
- La configuración de Sentry de la Max estaba pisada por la plantilla; la build salió bien con una copia propia (YAL-554).
- Inventario y notas en `docs/qa/testflight-2-4-build-5/`.
