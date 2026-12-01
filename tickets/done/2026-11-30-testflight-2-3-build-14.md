---
id: 2026-11-30-testflight-2-3-build-14
status: done
priority: high
area: "release, testflight"
created: 2026-11-30
updated: 2026-12-01
source: "Encargo de Jürgen (30-nov, noche): subir Yala 2.3 (14) a TestFlight con lo mergeado esta noche"
---

# Yala 2.3 (14) a TestFlight

## Qué entró antes de archivar

| PR | Qué | Cómo entró |
|---|---|---|
| #1254 | Cursor del monto en los campos que faltaban y ajustar la foto del logo propio | Verde, entró a las 01:45 (arregla dos pruebas que caían el día 1 del mes) |
| #1252 | Dividir una boleta: entrada sin grupos, teclado, propina a partes iguales y «el negro» | `update-branch` tras #1254 y su CI; entró a las 03:38 |
| #1250 | Primeros pasos: recibo de ejemplo, franja de la voz, aviso sin notificaciones y vuelta a la cuenta | `update-branch` tras #1254 y su CI; entró a las 04:10 |

**No entró:** #1253 (activar Yala completo con la conversación de la bienvenida). Chocó dos veces solo en índices
(lo destrabó la sesión de arreglo de la Max) y al archivar volvía a chocar tras #1250, con otra vuelta de CI por delante.
El CI de GitHub corría un job de macOS a la vez: la espera pasó de los 60 min del encargo porque era cola, no rojo.
Corte a las 04:11 para que la build llegara antes de las 6.

## Subida

- Build 14, versión 2.3 (`asc builds next-build-number`: la última procesada era la 13). `CURRENT_PROJECT_VERSION`
  en los 24 bloques.
- iCloud: Producción de `yala` y `yala_dev` (`cktool export-schema`) tiene todos los campos de desarrollo y
  `pendingProductionDeploy` está vacío. Medido a las 01:47 y tras los merges (04:12). Ningún PR de la build toca modelos.
- Extensión `YalaNotificacionSinDuplicar`: en `PlugIns/` del `.xcarchive` y del `.ipa`, versión 2.3 (14), firmada
  «Apple Distribution» con `group.com.jurgenschmidt.yala`; `codesign --verify --deep --strict` pasa.
- `scripts/asc-preflight.sh`: OK. Export con las opciones de la 13 y `asc builds upload` con las notas en es-MX.
- Sentry: dSYM subidos por el post-action. `set-commits` ahora lleva `--ignore-missing`, que salta el error de la 13
  (release anterior sin commit en el historial); aparece otro (sentry-cli no lee un objeto de git desde un worktree):
  card «Sentry: asociar commits a la release falla desde un worktree».

## Notas y guía

- «Qué probar» (es-MX): `docs/qa/testflight-2-3-14/notas-que-probar.txt`, pegadas al subir.
- Guía de novedades 2.3 al día con la 14 (`docs/guias/novedades-2-3/delta_2026_12_01_build14.json`): 16 ítems de 6 PR,
  1 cambio, 4 PR descartados; los dos de #1253 como «Aún no en TestFlight». https://claude.ai/artifact/DCdK3iFdof1A7f4zYmqAcr

## Fuera

- Pase de estrés: no aplica, la subida no cambia la interfaz.
- Pruebas de interfaz: ninguna clase pasa por lo tocado.
- No se envió a revisión de Apple.
