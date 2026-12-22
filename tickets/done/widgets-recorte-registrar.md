---
id: widgets-recorte-registrar
status: done
priority: medium
area: widgets
created: 2026-12-22
updated: 2026-12-22
card: YAL-690
source: "encargo 2026-12-22-widgets-recorte-registrar (nació de la auditoría de widgets, YAL-680)"
---

# Widget «Registrar»: uno en lugar de cuatro, y el primero de la galería

Había tres widgets para registrar y otro con los últimos registros, y en la galería se pasaban 22 páginas para llegar al
primero.

## Qué cambió

- «Nuevo registro» se llama **Registrar** en todos sus tamaños y es el primero de la galería. Los ya puestos se conservan.
- Pequeño: al editarlo se elige qué abre, a mano (de fábrica), voz o foto. Mediano: las tres vías, como antes.
- Grande, nuevo: las tres vías y los tres últimos registros. Tocar la lista abre Registros.
- «Registrar por voz», «Foto o archivo» y «Últimos registros» ya no salen en la página de Yala de la galería de inicio.
  iOS los deja en «Otro», al final (opción A de Jürgen). Los ya puestos siguen al día: no se borra su código.
- La guía «Primeros pasos» manda a elegir «Registrar», con el nombre de la galería en cada idioma.
- La pantalla bloqueada y el Centro de Control no cambian.

## Cómo se comprobó

`YalaTests/WidgetRegistrar/`; el banco `qa/widget-render/` (claro, oscuro, tintado, iPhone SE, sin registros, textos largos,
«Solo gastos» y el ojo cerrado); y en el simulador, actualizando la app con los widgets viejos ya puestos.
