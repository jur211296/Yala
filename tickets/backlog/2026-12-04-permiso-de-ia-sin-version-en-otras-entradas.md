---
id: 2026-12-04-permiso-de-ia-sin-version-en-otras-entradas
status: backlog
priority: medium
area: "ia, privacidad"
created: 2026-12-04
source: "revisión de escapes de diciembre 2026 (docs/verificacion/escapes/2026-12.md, candidato C)"
---

# Varias entradas de la IA miran si el permiso se aceptó alguna vez, no si se aceptó su versión vigente

Card del tablero (tablero-varias-entradas-de-la-ia-miran-si-el-per-bvxg): «Varias entradas de la IA miran si el permiso se aceptó alguna vez, no si se aceptó su versión
vigente».

## Qué pasa

El 22-nov un PR versionó el permiso de «Procesamiento de voz e imágenes» (`hasCurrentAIDataConsent`,
`AIConsentRevision.hasCurrentProcessingConsent`). No tocó el atajo de gasto rápido de Siri, que siguió mandando el
texto a la IA a quien había aceptado la versión anterior. Lo arregló el lote E de hallazgos de 2.3.1 el 3-dic, y
`AtajoPermisoIAVersionTests` vigila solo ese atajo.

Medido el 4-dic sobre `origin/2.3.1`: quedan 23 lecturas de `aiDataConsentAccepted` en `Yala/` que no pasan por la
comprobación de versión, en vistas de Grupos, la Bandeja, el Panel y Registros. **No se comprobó** si alguna manda
datos a la IA: puede que solo decidan si enseñar un aviso.

## Qué hacer

1. Triar las 23: cuáles mandan datos a la IA y cuáles solo deciden qué se enseña.
2. Las que mandan datos pasan a `hasCurrentAIDataConsent`.
3. Ampliar `AtajoPermisoIAVersionTests` a un escaneo de todo `Yala/`, con lista de excepciones para las que solo
   enseñan.
