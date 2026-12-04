---
name: comparar-ubicaciones-con-estados-reales
description: Al comparar dónde va un control, Jürgen pide capturas reales de cada opción en sus estados incómodos (favoritos, teclado abierto, texto grande, SE) y propone él la variante; una interruptor temporal por argumento las saca del mismo build.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Comparar ubicaciones con estados reales"
---

Cuando Jürgen duda de la ubicación de un control («¿y si lo subimos?»), quiere **capturas reales del simulador de cada
opción**, no maquetas, y en los estados que lo pueden romper: sin nada elegido, con cuenta, con elección, **con la barra
de favoritos, con el teclado abierto y con texto grande**. Se los pasé tarde (primero sin favoritos ni teclado) y los
pidió él. También propuso una variante propia al verlas («ícono + Yo» en vez del ícono suelto) y la eligió.

**Why:** 29-nov-2026, Compartido estándar: la opción del encargo (abajo, en la fila) cortaba la cuenta; solo se vio
al poner las dos lado a lado con datos de verdad. El revisor señaló después que faltaba el iPhone SE con teclado, donde
la fila nueva tapa «Categoría».

**How to apply:** ante una duda de ubicación o de aspecto, un interruptor temporal `-uitest-…` en el código (DEBUG) para
sacar A y B del mismo build, una prueba de capturas que recorra los estados de arriba **incluido el SE con teclado**, y
un artifact A | B por escenario con recomendación. Al decidir, se quitan interruptor y prueba antes del commit.
Relacionado: [[propuestas-como-artifact-visual]], [[disena-en-lienzo-antes-de-construir]].
