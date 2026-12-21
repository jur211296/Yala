---
id: 2026-12-20-destrabe-diario
status: done
priority: medium
area: "ci, gateway"
created: 2026-12-20
updated: 2026-12-20
source: encargo destrabe-diario-2026-12-20 (rutina del destrabe diario de noche)
---

# Destrabe diario del 20-dic: la prueba del gateway acepta la tarjeta del correo encendida

## Qué cambia para quien usa la app

Nada por sí solo. Deja entrar en 2.4 el cambio que alinea el repo con lo desplegado: la tarjeta en vivo del gasto
del correo del banco está encendida en staging y en producción desde el 18-dic, y el próximo despliegue desde el
repo ya no la apagaría.

## Por PR

| PR | Rojo | Qué se hizo |
|---|---|---|
| `fix(gateway): LIVEACTIVITY_CORREO en «on» en wrangler.toml` (rama `encargo/2026-12-20-liveactivity-wrangler-flag-correo-on`) | job `gateway`, `npm test`: `test/liveactivity-correo.test.ts` exigía `LIVEACTIVITY_CORREO = "off"` en `[vars]` y `[env.production.vars]` | La prueba exige ahora `"on"` en las dos secciones y, además, `LIVEACTIVITY_PUSH = "off"` en las dos, que antes no vigilaba nadie. El cron de cada minuto se sigue comprobando igual. |

## Evidencia (2026-12-20, en la rama del PR)

- `npm test` en `gateway/`: 82 ficheros pasan y 4 saltados; 1368 pruebas pasan y 94 saltadas; 0 fallos.
- `npm run typecheck` en `gateway/`: limpio (los dos `tsc --noEmit`, el del código y el de las pruebas).
- Nada desplegado a Cloudflare; `gateway/wrangler.toml` no se tocó en este destrabe.
