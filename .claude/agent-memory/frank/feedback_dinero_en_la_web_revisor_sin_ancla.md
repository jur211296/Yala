---
name: dinero-en-la-web-revisor-sin-ancla
description: Un cambio que mueve o borra dinero (borrar cuentas, convertir monedas) pide un revisor nuevo con la referencia iOS delante, aunque la checklist del gate no aplique; las pruebas propias no ven el orden ni dos pestañas a la vez
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "Dinero en la web: revisor nuevo aunque el gate no lo pida"
---

Antes de commitear una operación de la web que mueve, borra o convierte dinero, un solo revisor con contexto limpio, la lista de
ficheros nuevos y los de iOS que imita, y la orden de reproducir cada hallazgo.

**Why:** en YAL-847 (29-dic-2026) la checklist del gate dijo «no aplica» (el diff es de `webapp/`), 2407 pruebas y 62 casos SQL
estaban en verde, y el revisor reprodujo cinco fallos: un saldo escrito en soles que se guardaba en dólares si fallaba el paso
siguiente, y dos pestañas que dejaban registros en una cuenta borrada. Los dos eran de ORDEN: guardar primero lo que no se deshace,
y leer antes de tomar el candado.

**How to apply:** en la hoja, lo reversible se guarda antes que lo irreversible. En SQL, el candado va antes de la primera lectura,
y se prueba con dos sesiones (`webapp/test/paridad2-cuentas/sql/correr.sh`).

**Segunda vez, YAL-848 (29-dic-2026), con el mismo resultado:** 71 casos SQL en verde y el revisor reprodujo cuatro fallos más. Dos
que conviene probar siempre: una protección que depende de un NOMBRE se pierde al renombrar (la nube no guarda `systemRole`), y el
candado consultivo por fila de `web_personal_apply` agota la tabla de candados con unas 12.000 filas (web9_07 sigue con él).

**Tercera vez, YAL-852 (29-dic-2026):** 2658 pruebas y 52 casos SQL en verde, y ocho fallos reproducidos. Los dos graves, en una
operación de DOS pasos por servicios distintos (el gateway crea el gasto y luego la base quita el pendiente): el segundo paso falla y
reintentar crea otro gasto. Se cura con un id que sale del pendiente, comprobar antes del primer paso y repetir solo el segundo.
Otro que se repite: un `conflict` puede ser de lo elegido, no del pendiente, y la página lo daba por resuelto y lo escondía.

**Cuarta vez, YAL-922 (31-dic-2026), portando un cálculo del iPhone a la web:** 4136 pruebas en verde y cinco fallos. El que más
se repite: un envoltorio del lector que filtra TODA lectura de `tx_items` (`paraEstadisticas`, `soloConCuenta`) también recorta la
lectura auxiliar que decide cuánto vale otra fila. Al añadir una, busca cada `reader.all =` de `webapp/src/worker/`.
