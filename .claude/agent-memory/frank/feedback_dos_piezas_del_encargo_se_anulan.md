---
name: dos-piezas-del-encargo-se-anulan
description: Si dos pasos de un encargo se anulan entre sí, manda el fin que Jürgen aprobó; se mide quién consume cada pieza y se consulta con una alternativa que cumpla el fin
metadata:
  type: feedback
  indice: raiz
  titulo: "Dos piezas del encargo que se anulan: manda el fin"
---

Un encargo puede pedir dos pasos correctos por separado que juntos rompen lo aprobado. El 24-dic-2026 (YAL-661, doble
aviso de Apple Pay y correo) pedía que el aviso del correo llevara `reemplaza` y que la app cancelara el suyo; la
extensión solo deja sonar el primero si encuentra el segundo programado, así que el gasto no sonaba nunca.

**Why:** el encargo describe un medio; lo aprobado es el fin («que suene una vez»). La respuesta llegó en minutos: va la
alternativa que cumple el fin, y sustituye el punto del encargo y sus pruebas.

**How to apply:** antes de implementar, sigue cada pieza hasta quien la consume, también si está en «no tocar». Si se
anulan, una sola consulta con lo medido, la opción recomendada y la literal, y avanza con la parte que no depende.
Relacionado: [[feedback_la_condicion_del_encargo_puede_no_ser_suya]].
