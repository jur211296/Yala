---
name: preguntar-bot-no-tiene-help
description: preguntar-bot solo tiene --seco; --help, --estado o cualquier otro texto sale como consulta
metadata:
  type: reference
  indice: raiz
  titulo: "preguntar-bot no tiene --help"
---

`preguntar-bot --help` no muestra ayuda: lo toma como la consulta. En nocturno la guardó en
`~/Claude/flota/consultas-nocturnas/<fecha>.consulta` (30-nov-2026) y hubo que borrarla a mano.

**How to apply:** para ver a quién iría sin enviar, `preguntar-bot --seco "..."`; para la ayuda, lee el script.
Si se escapa una consulta basura, bórrala de esa carpeta antes de las 05:30.

Se repitió el 3-dic-2026 a las 21:30 (lote F): salió «HTTP 200», o sea que llegó al bot en el acto. Lo que lo arregla
es mandar enseguida la pregunta real empezando por «Ignora el mensaje anterior («--help»): fue un error mío».

Tercera vez, 9-dic-2026 (opción C del borrado en el relevo), y con esta nota ya escrita: vive en el subíndice de entorno,
que no se carga solo. **Antes de usar un comando de canal (`preguntar-bot`, `decirle`), grep su nombre en la memoria.**

Cuarta vez, 15-dic-2026, y quinta, 22-dic-2026 (prueba de widgets). Por eso esta nota pasó al índice raíz: el uso está en
la cabecera del script y `--seco` enseña a quién iría.

Sexta vez, 30-dic-2026 (YAL-873), con `--estado`: **ninguna opción inventada sirve, solo `--seco`**. No hay forma de
preguntar si ya contestaron; la respuesta llega sola a la sesión por `decirle`.
