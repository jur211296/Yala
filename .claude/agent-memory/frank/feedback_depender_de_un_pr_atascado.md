---
name: feedback-depender-de-un-pr-atascado
description: Si el lote toca ficheros de un PR ajeno atascado sin fallo de código, la rama se monta encima con sus commits tal cual y no se espera
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: Depender de un PR atascado
---

Cuando un lote necesita código de un PR ajeno que sigue abierto (atascado por el CI, no por su código), la rama va encima
de la suya con un merge, con sus commits sin reescribir y los propios aparte. El gate cubre las dos cosas.

**Why:** lo decidió Frank (el bot) el 2026-12-23 en el lote de conciliación y Bandeja, que tocaba ficheros nuevos del PR
1679: esperarlo frenaba la cola y copiar su código habría dejado dos versiones.

**How to apply:** no tocar, relanzar ni cerrar el PR ajeno. `git fetch` justo antes de abrir el propio: si el ajeno ya
entró, un solo rebase; si no, seguir. El PR y el cierre dicen que lo incluye y que el ajeno queda contenido si el propio
entra primero. Si lo que falla es su código y el arreglo es grande, los puntos que dependen de él van a otra card.
