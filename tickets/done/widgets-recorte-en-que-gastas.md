---
id: widgets-recorte-en-que-gastas
status: done
priority: medium
area: widgets
created: 2026-12-22
updated: 2026-12-22
card: YAL-691
source: "encargo 2026-12-22-widgets-recorte-en-que-gastas (nació de la auditoría de widgets, YAL-680)"
---

# Widget «En qué gastas»: uno en lugar de cuatro

Había cuatro widgets que contestaban lo mismo, en qué se va el dinero: categorías y subcategorías, en lista y en círculo.

## Qué cambió

- **En qué gastas**, nuevo: mediano en lista y grande en círculo. Al editarlo, «Ver por» cambia de categorías (de fábrica) a
  subcategorías, y «Período» sigue como estaba.
- La lista enseña las tres que más gastan y «Otros»: importes y porcentajes suman el total del período. Donde no caben
  cuatro filas, junta una más en «Otros».
- Tocarlo abre Estadísticas › Distribución, por categorías o por subcategorías según la opción.
- Los cuatro de antes ya no salen en la página de Yala de la galería de inicio. iOS los deja en «Otro», al final (opción A
  de Jürgen). Los ya puestos siguen al día: no se borra su código.
- La pantalla bloqueada no cambia.

## Cómo se comprobó

`YalaTests/WidgetEnQueGastas/`; el banco `qa/widget-render/` (claro, oscuro, tintado, iPhone SE, pocos datos, sin gastos,
nombres y montos largos, y el ojo cerrado); y en el simulador, actualizando la app con los widgets viejos ya puestos.
