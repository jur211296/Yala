---
id: editar-un-gasto-de-grupo-a-la-vez-desde-la-web-o-con-otra-gente
status: done
priority: medium
area: "groups, sync, gateway, yala-web"
created: 2026-12-23
updated: 2026-12-24
card: YAL-748
source: "encontrado en lote-dinero-3-grupos-web-widgets-flujo (YAL-740)"
---

# Dos ediciones a la vez del mismo gasto de grupo aún pueden no cuadrar en tres casos

Desde YAL-740 la app reutiliza el reparto de cada persona al editar, y entre dos teléfonos con esa versión gana la última edición.
Leído en el código, sin reproducir:

1. **Desde Yala web.** `gateway/src/web/groupsWriter.ts` borra los repartos vivos y crea otros con id nuevo (`editShareId`). Si un
   teléfono editó el gasto sin conexión y su edición es posterior, al subir revive los suyos y quedan los dos juegos.
2. **Con una versión anterior de la app** en uno de los teléfonos: borra y crea, como antes.
3. **Una persona añade a alguien y otra cambia el reparto sin él.** Cada persona tiene un solo reparto, pero el añadido se queda y la
   suma pasa del gasto.

## Propuesta

Para el 1, que la web reutilice también el id del reparto de cada persona. Para el 3, que el reparto entero sea una unidad en el
servidor, o que la app avise cuando los repartos no suman el gasto.

## Hecho cuando

Con dos ediciones a la vez, desde la app o la web, los repartos suman el gasto y hay uno por persona.

## Resuelto (2026-12-24, YAL-748)

Los tres casos. La web conserva la cuota de cada persona, y la app quita las partes que dejó una edición anterior. El detalle y lo que
no cubre, en `grupos-y-saldo-de-tarjeta`.
