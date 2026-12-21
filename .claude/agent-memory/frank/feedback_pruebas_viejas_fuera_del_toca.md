---
name: pruebas-viejas-fuera-del-toca
description: Cuando reemplazar una pantalla rompe pruebas viejas fuera del toca, Jürgen las autoriza por nombre con el criterio «solo cambia el camino, sin debilitar lo que se comprueba»
metadata:
  type: feedback
  indice: raiz
---

Si el encargo pide que una pantalla vieja pase a otra nueva y eso rompe pruebas (UI o unitarias de código) que no están
en el `toca:`, se piden por NOMBRE, todas juntas, con la opción recomendada «actualizarlas al camino nuevo». Jürgen las
autoriza (8-dic-2026, Integraciones 2.4 parte 2, tres rondas) con un criterio fijo: solo cambia el camino; no se borra ni
se afloja ninguna comprobación; una fila de un scan de cableado se MUEVE a la vista que ahora hace la lectura, nunca se
borra sin reemplazo; y cada archivo va por su nombre en «Decidido sin consultar».

**Why:** las rondas sueltas costaron tres consultas; el CI rojo no es opción y debilitar un test esconde regresiones.

**How to apply:** antes de pedir, barre TODO lo que referencia los ids y los ficheros reemplazados (UI con `grep` de
ids, y unitarias de source-scan con `grep` del nombre del fichero) y pide la lista completa en una sola consulta.
Relacionado: [[una-linea-fuera-del-toca]].

Segunda vez, 8-dic-2026 (tutoriales 2.4, parte 1): una sola consulta con las dos pruebas por nombre y el cambio exacto de
cada una; llegó «sí, mismo criterio» en minutos. Antes de preguntar, mira si el cableado se puede dejar donde la prueba
vieja lo busca sin trampa (aquí, `IntegracionGuiaView(guia)` siguió en `TutorialsListView` y una de las tres ya no hizo falta).

Tercera vez, 20-dic-2026 (YAL-639, «Tu Yala está listo»): una sola prueba vieja (dos líneas que exigían los bloques
reemplazados) — Jürgen contestó él mismo en el chat «Opción A… no dejes la prueba como rojo conocido». La opción B
(ticket + rojo conocido) ni se plantea: no la ofrezcas como alternativa seria.

Cuarta vez, 21-dic-2026 (YAL-656, imagen detallada de la boleta): cambiar la FORMA de un contenido (de `payerLine` e
ítems en texto a tarjetas por persona) rompía dos pruebas de otras carpetas. Una consulta con A (actualizar, sin aflojar)
y B (dejar vivos los campos viejos solo para ellas): «Opción A… No dejes vivo el formato anterior solo para esas
pruebas». Una comprobación que el formato nuevo ya no expresa en el mismo campo (quién comparte una línea) se traslada a
donde ahora vive (las tarjetas), no se borra.
