---
name: convertir-capturas-solo-las-propias
description: Al convertir o borrar capturas en `capturas/`, la carpeta propia se crea antes de la primera foto; un `*.png` de la raíz se lleva las de otras sesiones
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Capturas: carpeta propia desde la primera"
---

Las capturas de la sesión van desde la primera a `capturas/<slug de la sesión>/`, y todo bucle que convierta o borre
apunta a esa carpeta, nunca a `capturas/*.png`.

**Why:** el 31-dic-2026 (YAL-888) guardé las mías sueltas en `capturas/` y, al pasarlas a webp, el bucle convirtió y
borró también 88 PNG de otras sesiones que están en git. Se recuperaron idénticas porque no se había commiteado.

**How to apply:** antes de un `rm` en bucle, lista a qué alcanza (`git ls-files <carpeta>` tiene que salir vacío). Si ya
pasó, `git ls-files -d` dice qué falta y `git show HEAD:<ruta> > <ruta>` lo devuelve sin tocar nada más.
