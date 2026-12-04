---
id: 2026-12-01-testflight-2-3-build-16
status: done
priority: high
area: "release, testflight"
created: 2026-12-01
updated: 2026-12-02
source: "Encargo de Jürgen (1-dic): subir Yala 2.3 (16) a TestFlight tras el barrido final; última build antes de producción"
---

# Yala 2.3 (16) a TestFlight

## Qué entró desde la 15

| PR | Qué |
|---|---|
| #1278 | Cuatro bugs del barrido: Temas en «Sistema», propina pedida en Dividir una boleta, Grupos tras «Vuelve a abrir Yala» y «entre todos» en un gasto de grupo desde un recibo |

Lo demás mergeado desde la 15 no cambia la app: #1276 (la propia build 15), #1277 (CI) y #1279 (barrido final, solo
documentos). #1278 estaba en CI al abrir la sesión (cola, sin rojo); entró a las 00:20 y se archivó encima de su merge.
Fuera, a propósito: #1267 (retirar el onboarding viejo), marcado para la 2.4.

## Subida

- Build 16, versión 2.3 (`asc builds next-build-number`: la última procesada era la 15). `CURRENT_PROJECT_VERSION` en
  los 24 bloques.
- iCloud: Producción de `yala` y `yala.groups` tiene los mismos campos que desarrollo (`cktool export-schema`, 1-dic
  23:51). Ningún PR de la build toca modelos SwiftData. La instantánea de Grupos del repo trae los dos campos de
  `SplitMember` (`clientCapability`, `clientCapabilityAt`) que no están en ningún entorno ni los usa el código.
- Extensión `YalaNotificacionSinDuplicar`: en `PlugIns/` del `.xcarchive` y del `.ipa`, versión 2.3 (16), firmada
  «Apple Distribution» en el `.ipa` con `group.com.jurgenschmidt.yala`; `codesign --verify --deep --strict` pasa.
- `scripts/asc-preflight.sh`: OK.
- Sentry: dSYM subidos y commits asociados a `com.jurgenschmidt.yala@2.3+16` (post-action del archivado).
- «Qué probar» (es-MX) cargado al subir: `docs/qa/testflight-2-3-16/notas-que-probar.txt`.

## Guía

Guía de novedades 2.3 al día con la 16 (`docs/guias/novedades-2-3/delta_2026_12_01_build16.json`, 4 ítems nuevos).

## Fuera

- Pase de estrés: no aplica, la subida no cambia la interfaz.
- Pruebas de interfaz: ninguna; no se tocó código de la app.
