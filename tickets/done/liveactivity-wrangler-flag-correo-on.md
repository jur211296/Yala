---
id: liveactivity-wrangler-flag-correo-on
status: done
priority: medium
area: "gateway, live-activities"
created: 2026-12-20
updated: 2026-12-20
card: YAL-629
source: "auditoría de Live Activities y notificaciones (YAL-625) · hallazgo H16, pieza P6"
---

# wrangler.toml dice LIVEACTIVITY_CORREO «off» y producción la tiene encendida

La auditoría del 20-dic midió, en la lista de versiones de Cloudflare (solo lectura), que la versión del Gateway
desplegada el 18-dic al 100 % tiene `LIVEACTIVITY_CORREO = "on"` en staging y en producción, mientras
`gateway/wrangler.toml` decía `"off"` en las dos. El próximo despliegue desde el repo habría apagado la tarjeta del
correo del banco sin que nadie lo decidiera.

## Hecho cuando

`gateway/wrangler.toml` tiene `LIVEACTIVITY_CORREO = "on"` en `[vars]` (staging) y en `[env.production.vars]`,
ninguna otra bandera cambia y el TOML es válido. Nada desplegado.

## Resolución (2026-12-20)

- Las dos líneas pasan a `"on"`. Los comentarios de al lado dicen ahora que está encendida desde el despliegue del
  18-dic; lo demás del comentario (migración 0010, build con YAL-561, qué pasa con «off») sigue siendo cierto.
- `LIVEACTIVITY_PUSH` sigue en `"off"` en las dos; ninguna otra bandera se tocó.
- Verificación: `npx wrangler deploy --dry-run` y `--env production --dry-run` (con los manifiestos copiados como hace
  `sync:manifest`) compilan y listan `env.LIVEACTIVITY_CORREO ("on")` y `env.LIVEACTIVITY_PUSH ("off")`. No se
  subió nada a Cloudflare.
- El valor desplegado no se volvió a medir en esta pieza: se toma de la medición de la auditoría (solo lectura del
  18-dic) porque el encargo prohíbe tocar Cloudflare.
