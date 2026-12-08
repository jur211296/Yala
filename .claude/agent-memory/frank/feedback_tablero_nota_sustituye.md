---
name: tablero-nota-sustituye
description: `tablero editar --nota` y `--enlace` SUSTITUYEN el campo entero; para añadir, lee con `tablero ver` y repite lo que había
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "`tablero --nota`/`--enlace` sustituyen"
---

`tablero editar <id> --nota "…"` reemplaza la nota, no la amplía. El 2026-10-05 borró la decisión de Jürgen (opción A, con
su texto) al apuntar el PR; se repuso a mano porque la salida del comando imprimió la nota vieja.

**Why:** la nota de una tarjeta suele guardar la decisión de Jürgen, y no vive en otro sitio del tablero.

**How to apply:** antes de `--nota`, `tablero ver <id>` y escribe `<nota vieja> | <fecha>: <lo nuevo>`.

**Y la nota es multilínea (2026-10-07):** `tablero ver <id> | sed -n 's/^note *//p'` solo captura el
PRIMER párrafo; los siguientes vienen sin el prefijo `note` y se pierden al concatenar. Pasó así y hubo
que reponer dos párrafos a mano. Lee el bloque `/^note/,/^<campo siguiente>/` entero, o copia la nota del
`ver` completo, antes de reescribirla.

**Y `--enlace` también sustituye (2026-10-11):** al apuntar el PR #458 con un solo `--enlace`, las dos tarjetas
perdieron el enlace al ticket y al PR #438. Se repusieron pasando los tres `--enlace` en la misma llamada (es
repetible). Antes de `--enlace`, `tablero ver <id>` y repite los que ya tenía.

**Y el formato tiene dos trampas que no avisan hasta el final (2026-10-18):** `--enlace` va como `"titulo|url"` (con `—`
lo rechaza, y `mover`/`asignar` de la misma línea sí se aplican: la tarjeta queda a medias), y `--agente frank` va DETRÁS
del subcomando (`tablero editar <id> --agente frank …`); delante, `tablero` lo lee como comando y falla.

**Y un script que parsee `ver` tampoco lo ve (2026-10-22):** el segundo párrafo de la nota sale a columna 0, sin la
sangría de 14 espacios de las continuaciones de campo; un parser que solo acepta líneas sangradas lo descarta. Se perdió
la decisión B de Jürgen en `ldqu` y se repuso. Para leer la nota en un script: todo lo que va entre `note` y la
siguiente línea que empiece por un nombre de campo conocido (`contexto`, `siguientePaso`, `hechaCuando`, `origin`…).

**Y un `ver | grep enlaces` no enseña los enlaces (2026-10-28):** los enlaces del segundo en adelante salen en líneas de
continuación sin la palabra `enlaces`; el grep enseñó solo el ticket y borré el «PR #623» de tres cards. Se repuso porque
`editar` imprime el antes. Para leerlos, `ver` entero, o la línea `EDITADA … enlaces: [antes] → [después]` del propio comando.

**Y en un bucle sobre varias cards es donde más cae (2026-12-08):** al pasar las seis del lote P10 a «in qa» con un
`for` que añadía artifact y PR, tres perdieron su enlace previo (recorrido E14, Clever). En un bucle no hay `ver`
delante de cada una: si el lote lleva `--enlace`, léelas primero todas y arma los `--enlace` por card.
