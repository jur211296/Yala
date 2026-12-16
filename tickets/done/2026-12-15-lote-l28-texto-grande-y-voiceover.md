---
id: 2026-12-15-lote-l28-texto-grande-y-voiceover
status: done
priority: low
area: "a11y, design-system, iphone, voz"
created: 2026-12-15
updated: 2026-12-15
source: "encargo del lote L28 de 2.4, card YAL-116 (https://linear.app/yala-pe/issue/YAL-116)"
---

# Lote L28 · Texto grande y VoiceOver

Cinco cards en un PR: YAL-66, YAL-79, YAL-82, YAL-83 y YAL-103. La sexta, YAL-86, ya estaba hecha.

## Qué le pasa al usuario

- **YAL-66**: con el texto muy grande, importes y rótulos se cortan en pantallas secundarias.
- **YAL-79**: con el texto muy grande, la hoja de «datos viejos en tu iCloud» deja sus botones fuera de la pantalla.
- **YAL-82**: con VoiceOver, un control que muestra un importe solo lee su nombre.
- **YAL-83**: en el iPhone SE, textos cortados, dos pantallas de éxito sin medir y la tarjeta de la guía que puede salirse.
- **YAL-103**: en el iPhone SE, la hoja de voz a media altura deja «Cancelar» y «Listo» a medias.

Tickets de origen: [[large-text-leftovers-outside-the-main-iphone-screens]],
[[late-icloud-sheet-buttons-may-leave-the-screen-at-large-dynamic-type]],
[[records-summary-chips-hide-their-amount-from-voiceover]] y [[small-screen-leftovers-after-the-iphone-se-audit]].

## Qué se hizo

- **YAL-66**: con texto de accesibilidad un importe encoge antes que cortarse (`AmountText`, en toda la app), los botones
  estándar crecen con su texto y las filas concepto-importe de dieciséis pantallas se apilan.
- **YAL-79**: la hoja se desplaza y los dos botones se alcanzan.
- **YAL-82**: dos controles que tapaban su cifra ahora la dicen, y una prueba recorre la app para que no vuelva a pasar.
- **YAL-83**: la tarjeta de la guía se queda entre las barras, con sus botones a la vista; «Comenzar» de Yala Pro también.
- **YAL-103**: «Cancelar» y «Listo» van fijos al pie, y también los de procesar y los de cada fallo.

Los tamaños de texto que no son de accesibilidad se ven igual, salvo la guía: con el texto más grande que el de fábrica la
tarjeta se aparta de lo que señala.

## Decidido sin consultar

- La pantalla «Gasto guardado» tenía los botones «lado a lado, nunca uno debajo del otro». Con texto de accesibilidad ahora
  se apilan: lado a lado se leía «Reg…» y «Acept…».
- Los botones de la hoja de iCloud se alcanzan desplazando y no van fijos: con AX5 ocuparían más de media pantalla del SE.
- Lo que pedía diseño quedó en [[large-text-leftovers-that-need-a-design-decision]].

Capturas: `~/Claude/entregas/Yala--lote-l28-texto-grande-y-voiceover/evidencia/` (Max).
