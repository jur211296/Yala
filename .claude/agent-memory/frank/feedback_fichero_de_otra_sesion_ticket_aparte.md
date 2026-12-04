---
name: feedback-fichero-de-otra-sesion-ticket-aparte
description: Si el arreglo pide un fichero prohibido que otra sesión de Yala cambia a la vez, no se pide permiso para tocarlo: ticket aparte con diagnóstico, prueba y corrección, y se sigue con el resto
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Fichero de otra sesión: ticket aparte"
---

Cuando la causa de un punto vive en un fichero de «Qué NO hay que tocar» y otra sesión viva de Yala lo está cambiando
(se ve en `turno_merge.py ver`), el punto sale del lote: ticket en `tickets/backlog/` con el diagnóstico medido, la prueba
que lo reproduce (el código entero, dentro del ticket) y la corrección propuesta; va a «Saltado o asumido sin preguntar»
con ese motivo, y la sesión cierra normal.

**Why:** el 29-nov-2026 pregunté si podía tocar `NewTransactionView.swift` para el punto 1 de «Robustez de avisos y
correo» (dos ⌫ seguidos). El coordinador contestó sin esperar a Jürgen: la sesión de textos grandes de la Max lo estaba
cambiando y tocarlo abría un choque de `toca:`; él encola el ticket después de esa sesión.

**How to apply:** antes de preguntar por un fichero prohibido, mira `turno_merge.py ver`: si otra sesión lo declara en su
`toca:`, no preguntes, haz el ticket. Si nadie lo toca, la pregunta sigue siendo la correcta. Y la prueba de interfaz que
sale roja a ratos no entra en el PR: va dentro del ticket. Ver [[indice-medir-y-entregar]].
