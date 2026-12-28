---
name: selector-de-interfaz-elige-clases-que-se-saltan
description: "interfaz-de-lo-tocado.py llena el techo con clases de capturas que se saltan solas y puede dejar fuera las del control que cambiaste: cuenta las que pasaron de verdad y añade a mano las que usan sus identificadores"
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: El selector de interfaz elige clases que se saltan
---

Medido el 2026-12-27 (YAL-788): pidió 50 clases, y 37 eran de capturas «solo a mano» (145 pruebas saltadas, 19 pasadas). Las
que tocan las flechas de período (`UXAudit22Lote11y16UITests`, `FranjaSaludCambioDePeriodoUITests`…) quedaron fuera por el techo.

**Why:** «50 clases en verde» habría sido falso: 13 ejercitaron la app, y ninguna de las otras usaba el control cambiado.

**How to apply:** tras la tanda, mira `passedTests` y `skippedTests` en el resumen del xcresult y sella solo las clases que
pasaron algo. Busca con grep los identificadores del control en `YalaUITests` y corre a mano las que falten.
