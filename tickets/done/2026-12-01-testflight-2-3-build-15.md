---
id: 2026-12-01-testflight-2-3-build-15
status: done
priority: high
area: "release, testflight"
created: 2026-12-01
updated: 2026-12-01
source: "Encargo de Jürgen (1-dic, 17:15): subir Yala 2.3 (15) a TestFlight con lo mergeado desde la build 14"
---

# Yala 2.3 (15) a TestFlight

## Qué entró desde la 14

| PR | Qué |
|---|---|
| #1253 | Activar la parte personal desde solo Grupos con la conversación de la bienvenida |
| #1257 | pt-PT con «Táxis & TVDE» y «registar», y vídeos de vista previa rehechos |
| #1261 | pt-PT de la app sin palabras ni giros de Brasil |
| #1262 | Borrar la cuenta en la nube sin que la app se cierre, y tres pulidos de la 14 |
| #1268 | Mes en inglés en las gráficas, Sentry desde la Mini y regla del teclado |
| #1270 | Idiomas: cada variante con sus palabras (barrido de la 2.3) |
| #1272 | Dividir una boleta: «Entre todos» se reparte entre toda la mesa |
| #1273 | Grupos: «Solo crear mi cuenta» con Google ya no se queda girando |
| #1275 | Activar Yala completo desde solo Grupos: lo traído ya no cambia al volver a entrar |

**Espera:** Jürgen pidió (16:14) esperar #1272, #1273 y #1275, por encima del tope de 60 min del encargo. #1272 chocó
dos veces con `2.3` solo en los índices (al entrar otros PR); se rebasó con el driver de merge local las dos veces y
entró a las 20:35. Archivado a las 20:37.

## Subida

- Build 15, versión 2.3 (`asc builds next-build-number`). `CURRENT_PROJECT_VERSION` en los 24 bloques.
- iCloud: Producción de `yala` y `yala_dev` tiene todos los campos de desarrollo (`cktool export-schema`). Ningún PR
  de la build toca modelos SwiftData.
- Extensión `YalaNotificacionSinDuplicar`: en `PlugIns/` del `.xcarchive` y del `.ipa`, versión 2.3 (15), firmada
  «Apple Distribution» en el `.ipa` con `group.com.jurgenschmidt.yala`; `codesign --verify --deep --strict` pasa.
- `scripts/asc-preflight.sh`: OK. App Store Connect la procesó `VALID`, subida `COMPLETE` sin avisos; en pruebas
  internas (`IN_BETA_TESTING`) para «Test interno», que recibe todas las builds. No se envió a revisión.
- «Qué probar» (es-MX) cargado al subir: `docs/qa/testflight-2-3-15/notas-que-probar.txt`.
- Sentry: dSYM subidos y commits asociados a `com.jurgenschmidt.yala@2.3+15` (el arreglo de #1268 funciona en la Mini).

## Guía

Guía de novedades 2.3 al día con la 15 (`docs/guias/novedades-2-3/delta_2026_12_01_build15.json`), misma URL:
https://claude.ai/artifact/DCdK3iFdof1A7f4zYmqAcr

## Fuera

- Pase de estrés: no aplica, la subida no cambia la interfaz.
- Pruebas de interfaz: ninguna; no se tocó código.
- La instantánea del esquema de Grupos en el repo trae dos campos (`SplitMember.clientCapability` y
  `clientCapabilityAt`) que no están en Producción ni en desarrollo; ningún código los usa, así que no bloquea.
