---
name: preguntar-bot-no-tiene-help
description: preguntar-bot no tiene --help; cualquier texto lo toma como consulta (en nocturno la guarda para las 05:30)
metadata:
  type: reference
  indice: entorno
  titulo: "preguntar-bot no tiene --help"
---

`preguntar-bot --help` no muestra ayuda: lo toma como la consulta. En nocturno la guardó en
`~/Claude/flota/consultas-nocturnas/<fecha>.consulta` (30-nov-2026) y hubo que borrarla a mano.

**How to apply:** para ver a quién iría sin enviar, `preguntar-bot --seco "..."`; para la ayuda, lee el script.
Si se escapa una consulta basura, bórrala de esa carpeta antes de las 05:30.
