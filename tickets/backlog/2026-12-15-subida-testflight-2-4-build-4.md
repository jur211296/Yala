---
id: 2026-12-15-subida-testflight-2-4-build-4
status: backlog
updated: 2026-12-16
area: release
priority: high
created: 2026-12-15
card: YAL-481
---

# TestFlight 2.4 build 4 (subida)

Subir la build 4 de 2.4 al grupo interno con el rediseño de la Bandeja y el resto de la mascota Yala IA.
Card: https://linear.app/yala-pe/issue/YAL-481

## Cómo quedó (16-dic, 13:40 Lima)

- **No se subió.** El rediseño de la Bandeja (PR #1501) no está dentro de `origin/2.4` (`bfecb942b`). El encargo
  pide no subir en ese caso.
- Causa medida: #1501 está en auto-merge y sin conflicto, pero su check `tests` está rojo. La propia rama 2.4 está
  roja en el mismo job `webapp` (`test/lote5.test.ts`, es-AR: espera «Debés» y recibe «Debes») desde el merge del
  lote L30. Mientras 2.4 siga roja ahí, ningún PR de la mascota puede entrar por auto-merge.
- Tabla de qué entró y qué no: `docs/qa/testflight-2-4-build-4/inventario.md`.

## Para retomar

1. Que 2.4 vuelva a verde (el rótulo es-AR de la web) y que #1501 entre.
2. Relanzar la subida con este mismo encargo: el paso 0 vuelve a medir qué entró.
