---
name: un-techo-en-segundos-se-prueba-con-el-mutante
description: Un techo de tiempo absoluto en una prueba puede no haber cazado nunca el defecto que nombra; al acortarla, pon el defecto y compara contra una medida de la misma corrida
metadata:
  type: feedback
  titulo: Un techo en segundos se prueba con el mutante
  indice: lecciones-de-codigo
---

Al acortar una prueba de rendimiento, pon primero el defecto que su comentario dice cuidar y mira si cae.

**Why:** en el lote L25 (2026-12-16) el techo de 1 s de «deshacer el borrado de 3.000» decía cazar un coste cuadrático, y con
él puesto tardaba 0,35 s en la Max: salía verde. Relativo a pedir el mismo borrado en la misma corrida, el defecto da 70-130×.

**How to apply:** techo relativo a otra medida de la misma corrida, la mejor de tres vueltas. Y antes de acortar una card de
«prueba lenta» o «CI roto», mide si sigue pasando: dos de las nueve de ese lote ya no se reproducían. Para los tiempos del CI,
el artefacto `unit-tiempos-N` del run; el log de la tanda 3 llega cortado.
