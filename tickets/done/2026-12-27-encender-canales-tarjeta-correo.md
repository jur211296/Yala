---
id: 2026-12-27-encender-canales-tarjeta-correo
status: done
priority: high
area: "live-activities, gateway, correo-del-banco"
created: 2026-12-27
updated: 2026-12-27
card: YAL-761
source: "Jürgen, 27-dic-2026: «Ok» a encender los canales en producción (t2581u-1)"
---

# Encender en el servidor que la tarjeta del correo del banco se vaya sola por canal

## Qué cambia para quien usa Yala

La tarjeta de un gasto del correo del banco se va a los 5 minutos aunque Yala esté cerrada deslizándola, y queda un solo aviso.
**En producción empieza cuando se despliegue el Gateway.** No hace falta un build nuevo de la app.

## Qué se hizo

- `LIVEACTIVITY_CORREO_CANAL = "on"` en staging y en producción (`gateway/wrangler.toml`). `LIVEACTIVITY_PUSH` sigue en `"off"`.
- La prueba `wrangler.toml` de `gateway/test/liveactivity-correo.test.ts` fija los dos valores.

## Qué se comprobó antes, en solo lectura (27-dic-2026)

- En `origin/2.4` (`0efbf97629`) están la migración 0012, `src/push/apnsCanales.ts`, el camino por canal y el cron de cada minuto
  en los dos entornos.
- La 0012 está aplicada en las dos bases D1 desde el 24-dic-2026, con sus columnas `canal_id` y `cierre`.
- `POST /v1/debug/canales` de staging: `ok: true`, `quedan: 0`. Consta en la QA del 26-dic; no se repitió.

## Qué falta

1. **Desplegar el Gateway (Dan), después del merge:** desde `2.4` al día, en `gateway/`, `npm run deploy:staging` y
   `npm run deploy:production`. No hay migraciones pendientes para esto.
2. Tras desplegar, en `npx wrangler tail --env production`, el primer gasto de un correo debe dejar `abrir … porCanal=1` y, a los
   5 minutos, `cron cerradas=1 sinPermiso=0`. Si sale `porCanal=0`, el canal no se creó y la tarjeta se abrió como antes.
3. Sin probar: guardar el gasto desde otro teléfono. No hay un segundo iPhone de pruebas; Jürgen lo sabe y aprobó igual.

**Para volver atrás:** `"off"` en `[env.production.vars]` y desplegar. Las tarjetas ya abiertas por canal se cierran por él.
