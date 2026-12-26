---
name: reference-grabar-y-comparar-animaciones
description: Cómo grabar y comparar variantes de animación en el simulador (argumento de lanzamiento, axe, simctl) y qué toques se desvían
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: Comparar variantes de animación
---

Maquetas de YAL-29 (25-dic-2026, Mini, iOS 27.2). Lo que ahorra tiempo la próxima vez:

- Una sola build con las variantes detrás de un argumento de lanzamiento, y otra build limpia para «hoy».
- Tras desplazar el Panel, la barra de pestañas se encoge y los toques por coordenada caen en otro sitio: relanzar antes de cada recorrido.
- Para el arranque: sembrar, cerrar y relanzar **sin** semilla mientras se graba.
- El mismo deslizamiento de `axe` no deja la lista siempre en el mismo sitio: mirar la captura previa antes de tocar una tarjeta.
- La maqueta va como parche en `~/Claude/entregas/<sesión>/`, nunca en el PR.

**Why:** Jürgen elige sobre video real y sin tocar producción.
**How to apply:** en cualquier encargo de «propuestas de movimiento». Relacionada: [[feedback-disena-en-lienzo-antes-de-construir]].
