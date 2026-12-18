---
id: 2026-12-18-bandeja-pulido-icono-avisos-y-deslizar
status: done
priority: high
area: inbox
created: 2026-12-17
updated: 2026-12-18
card: YAL-593
source: encargo 2026-12-18-bandeja-pulido-icono-avisos-y-deslizar (cierra YAL-591, YAL-592 y YAL-593)
---
# Bandeja: ícono real de subcategoría, tarjetas de Avisos y botón de deslizar

Tres arreglos de pulido de la Bandeja que Jürgen vio el 17-dic en la 2.4.

## Qué quedó

- **Ícono real en la píldora de subcategoría (YAL-591).** En «Nuevo gasto» de grupo, la edición de un pendiente de la
  Bandeja, las dos hojas que completan un gasto de grupo, Nuevo registro, la tarjeta de voz y el editor de favoritos,
  la píldora enseña el ícono de la subcategoría elegida; si no tiene, el de su categoría; y solo si ninguno tiene, la
  etiqueta de siempre. Lo resuelve `Subcategory.effectiveIconName` (propiedad calculada: no es un campo de CloudKit).
- **Avisos en tarjetas (YAL-592).** Cada aviso del chip Avisos y de la franja «Por vencer» es una tarjeta propia con el
  molde de Pendientes y Archivados: aire `DS.ListRow`, superficie `.thCard`, radio de tarjeta, sombra suave, tinte del
  acento sin leer, ícono circular de 40 pt, título, hasta dos líneas de detalle y la cápsula del nivel («Pide algo»,
  «Para saber», «Para tu registro») con la forma de la cápsula de origen. Los encabezados dicen «Hoy», «Ayer»… sin
  mayúsculas forzadas. Con texto grande la hora baja bajo el texto, como antes.
- **Deslizar con color (YAL-593).** «Descartar» al deslizar un aviso va en rojo (`DS.Semantic.errorForeground`) y
  «Guardar» al deslizar un pendiente en Pendientes va en el verde de ingreso (`Color.incomeFill`, blanco legible
  encima). Antes las dos acciones heredaban el blanco de la Bandeja y en oscuro salía una píldora vacía.

## Cómo se probó

- Unitarias nuevas en `YalaTests/BandejaPulidoIconoAvisos/`: la resolución del ícono (propio, de la categoría, vacío,
  sin categoría, sin subcategoría) y el cableado de las siete píldoras, los encabezados, los dos tintes y la tarjeta.
- `YalaTests` entero verde (19.615 casos) y las 16 clases de interfaz que eligió `interfaz-de-lo-tocado.py`, con
  `Avisos24UITests` dentro.
- Capturas de antes y después, en claro, oscuro y texto grande: `capturas/2026-12-18-bandeja-pulido-icono-avisos-y-deslizar/`.

## Qué quedó fuera

- El resto de `icon: "tag"` del repo (filtros, presupuestos, exportar, pantallas de éxito): no son la píldora de la
  subcategoría elegida.
