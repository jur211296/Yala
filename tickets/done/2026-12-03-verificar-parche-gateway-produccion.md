---
id: 2026-12-03-verificar-parche-gateway-produccion
status: done
priority: high
area: gateway
created: 2026-12-03
updated: 2026-12-03
source: hallazgo h-e4385779ad (cierre de «IA ampliada en producción», 22-nov) · card tablero-verificar-que-corre-el-gateway-en-pr
---

# Qué corre el gateway en producción, y el parche de «cuenta sola» que no estaba en ningún commit

## Veredicto: ya resuelto

Producción y staging corren hoy exactamente el código de `acc384c18` (2.3, desplegado el 1-dic por Dan), byte a
byte salvo las rutas de `node_modules`. El parche sin commit del hallazgo ya está en 2.3 y en 2.3.1: no hay código que
recuperar ni PR de código que abrir. Desplegar desde `acc384c18` o desde `origin/2.3` no le cambia nada a ningún entorno.

## Lo medido el 2026-12-03 (solo lectura, nada desplegado)

| Entorno | Despliegue vigente | Script | Commit más cercano | Diferencia |
|---|---|---|---|---|
| Producción | `74544eea`, 2026-12-01 11:15 UTC, «Gateway desde 2.3 acc384c18» | etag `3714b4da…` | `acc384c18` | ninguna (solo rutas de `node_modules`) |
| Staging | `da4b5fc0`, 2026-12-01 11:14 UTC, mismo mensaje | etag `3714b4da…` (el mismo) | `acc384c18` | ninguna |
| — | `origin/2.3` | — | igual a `acc384c18` en `gateway/src`, `mcp`, `shared-core` y manifiestos | — |
| — | `origin/2.3.1` (`17ae5cb482`) | — | — | 9 módulos: la capa de IA liviana de la Bandeja (`20262b3b57`), sin desplegar a propósito |

El parche: la versión de producción `86849564` (2026-11-21 13:50 UTC, «cuenta sola al leer (partes 1 y 2):
payment/account en PHOTO_SCHEMA y account en TEXT_PARSE_SCHEMA, sobre e4d8752701 + manifest v8»). Contra la versión
anterior `96979157`, su único cambio son 14 líneas en dos módulos (`src/ai/routes.ts` +7 −2, `src/ai/schemas.ts` +4 −1):
`payment` y `account` en el esquema de la foto y `account` en el de texto, con sus comentarios.

- Las 14 líneas están en lo vivo y en `origin/2.3.1`. La única que no aparece literal es la lista `required` del esquema
  de foto, que hoy lleva además `merchantKind` (captura por foto, 22-nov): la amplía, no la pierde.
- Entraron en 2.3 con `d389ca3c9d` (foto, 20-nov) y `400978c4d7` (texto, 22-nov).
- Producción dejó de correr el parche el 22-nov a las 15:05 UTC, con el despliegue de Dan «desde 2.3 (7002674db)»,
  que ya las traía. El hallazgo se escribió esa misma madrugada (06:44 Lima), antes de ese despliegue.

## Lo que queda en el repo

- `gateway/verificacion-produccion/comparar.py`: compara lo vivo (o una versión anterior) con una rama o un commit, por
  módulos y sin el ruido de `node_modules`. Solo lee.
- `gateway/RUNBOOK.md`, «Comparar lo desplegado con una rama»: el procedimiento y las trampas medidas. Y la línea de la IA
  ampliada que aún decía «con el parche sin commit» deja dicho que desde el 22-nov sale de 2.3.

## Pruebas

- `comparar.py --env production --env staging --ref acc384c18 --ref origin/2.3.1`: los dos entornos `IGUAL` a
  `acc384c18`; `DISTINTO` de 2.3.1 en los 9 módulos de la capa de IA liviana.
- `comparar.py --version 96979157… --version 86849564…`: aísla el parche (los dos módulos de arriba).
- Suite del gateway en el worktree: 958 tests en verde, 86 saltados; typecheck limpio.
