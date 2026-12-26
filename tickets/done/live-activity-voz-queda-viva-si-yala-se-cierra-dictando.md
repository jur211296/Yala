---
id: live-activity-voz-queda-viva-si-yala-se-cierra-dictando
status: done
card: YAL-684
priority: low
area: "live activities, voz"
created: 2026-12-22
updated: 2026-12-25
source: "hallazgo de YAL-659, medido en la Mini el 2026-12-22"
---

# La tarjeta «Escuchando…» se queda si Yala se cierra a mitad de un dictado

Con Pro, dictar un gasto abre una tarjeta en vivo. Si la persona cierra Yala (o iOS la cierra) sin tocar «Listo» ni
«Cancelar», nadie retira esa tarjeta: sigue diciendo «Escuchando…» o «En pausa» sobre un dictado que ya no existe.

- **Medido** (simulador iPhone 17 Pro, iOS 27.2): tras cerrar la app a mitad del dictado, iOS conserva la tarjeta y
  vuelve a abrir la app para atenderla al reinstalarla («liveactivitiesd: Launching com.jurgenschmidt.yala.dev»).
- **Leído en el código:** solo la hoja de voz cierra su tarjeta. `LiveActivities24Gestor.barrer` la deja fuera a
  propósito, y `LiveActivities24Voz` solo recuerda la de su propio proceso: tras relanzar no la conoce.
- **Sin mirar:** qué hacen «Listo», «Cancelar» y «Seguir» en esa tarjeta, y cuánto la mantiene iOS en un iPhone.

Qué hacer: al arrancar Yala no hay ningún dictado en marcha, así que toda `Activity<TarjetaVozAtributos>` que exista es
de un proceso anterior y se puede cerrar. Con su prueba.

## Cerrado el 2026-12-25 (lote nocturno, YAL-781)

En la primera activación de cada proceso, `LiveActivities24Gestor.barrer(alArrancar:)` cierra la tarjeta que dejó un dictado
anterior. Visto en el simulador: la tarjeta sigue con Yala muerta y desaparece al relanzarla. Detalle en
`tickets/done/2026-12-25-lote-nocturno.md`.
