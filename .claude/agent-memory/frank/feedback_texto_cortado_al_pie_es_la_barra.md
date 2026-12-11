---
name: texto-cortado-al-pie-es-la-barra
description: En una captura de barrido, un texto «cortado» en la última fila visible suele ser un salto de línea tapado por la barra de pestañas; amplía el recorte antes de crear la card
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Texto «cortado» al pie: mira la barra antes de la card"
---

En el barrido de 2.4 parte A (11-dic-2026) creé una card por «la frase de predicción del presupuesto se corta en el
SE con texto XXL» mirando una hoja de contacto reducida. Al ampliar el recorte, la frase saltaba a una segunda línea
que quedaba bajo la barra de pestañas flotante. Tuve que cerrar la card como falso hallazgo en la misma sesión.

**Why:** las hojas de contacto a 300 px y la barra de pestañas con vidrio esconden justo la segunda línea de la
última fila; la auditoría de accesibilidad («Text clipped») tampoco basta para afirmarlo.

**How to apply:** antes de crear una card de texto cortado, recorta la zona a resolución completa
(`magick … -crop`) y comprueba que la fila no esté al pie bajo la barra; si lo está, desplaza y vuelve a fotografiar.
Relacionado: [[conductor-de-barrido-por-secciones]].
