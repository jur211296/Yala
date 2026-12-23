---
name: revisor-de-fondo-colgado
description: Un agente de fondo (el revisor del gate) puede colgarse sin avisar; mira la hora de su fichero de salida a los 5 min y, si no se mueve, páralo y relánzalo más acotado
metadata:
  type: feedback
  titulo: Un revisor de fondo colgado no avisa
  indice: medir-y-entregar
---

El 22-dic-2026 (YAL-698) el revisor con checklist se colgó al minuto de arrancar y lo esperé 30 min: ni avisa ni falla. El
segundo intento, con el diff ya en un fichero y un tope de tiempo en el encargo, tardó 4 min y encontró una regresión real en
la pieza de dinero.

**Why:** la espera parecía trabajo del revisor, y el resto del gate ya estaba en verde.

**How to apply:** al lanzar un agente de fondo, a los 5 min mira la fecha de su salida (`stat -L`, sin leerla). Si no se
mueve en 5 min más, páralo y lánzalo otra vez con menos alcance. No te saltes la lectura si el cambio toca dinero.
