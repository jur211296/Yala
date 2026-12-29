---
id: 2026-12-28-web-rediseno-06-bandeja
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 6 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-806.
---
# App web: la Bandeja como pantalla propia

**Qué cambia para quien usa la web.** La Bandeja ya no es un panel encima de otra pantalla. A la izquierda va la lista, con la categoría de cada borrador o lo que le falta; a la derecha, el elegido, listo para corregir y guardar. «Guardar los completos» guarda de una vez los que tienen todo.

## Qué quedó hecho

- **Más de 1.120 px:** lista y detalle de 372 px. Siempre hay uno a la vista: el elegido o el primero. **Hasta 1.120:** el detalle se abre en una hoja.
- **«Guardar los completos»** pide confirmación y los guarda uno por uno. Entran los que tienen monto, cuenta, categoría y fecha. Quedan fuera los de un grupo y los marcados «Ya registrado», como en el iPhone.
- **Sin categoría:** la Gota propone hasta tres que la persona ya usó en registros con ese nombre. Si no hay ninguna, no sale.
- **Lo corregido no se pierde** al pasar a otro borrador: la fila lo enseña y el guardado en bloque lo usa. Sí se pierde al salir de la Bandeja sin tocar «Guardar» o «Dejar para después».
- **Botones con el nombre del iPhone:** «Guardar» y «Dejar para después» en vez de «Aprobar» y «Guardar cambios».
- **Vacía:** la Gota con lo que llega ahí (voz, fotos, correo, Apple Pay, Siri, pagos planificados).
- Siguen la dirección `/bandeja`, el contador, los filtros, los archivados y lo que espera al iPhone.

## Para las piezas que siguen

- **Lógica sin pantalla:** `app/bandejaMotor.ts` (qué está completo, qué falta, qué se propone).
- **Una pantalla que pinta su título** con una acción al lado: `conSuTitulo`, en `Shell.tsx`.
- **`paso.debajo`** ya no lo usa la Bandeja; siguen usándolo una cuenta desde el Panel y un registro desde la búsqueda.
- **El «✓» del Panel** que dibuja la maqueta sigue sin estar: la fila abre el borrador. `aprobacionDe` ya da lo que hace falta para mandarlo.

## Diferencias con la maqueta

- La maqueta guarda al primer clic; aquí se confirma, porque son registros de verdad.
- Hasta 1.120 px la maqueta pone el detalle debajo de la lista; aquí es una hoja, para que tocar un borrador se note.

## Comprobado

Con el arnés local: antes y después, en claro y oscuro, a 1440, 900 y 390 px, y además a 1140 en francés. Nada se superpone; un nombre largo se recorta con puntos suspensivos. Se probó en el navegador: elegir la categoría propuesta, pasar a otro borrador y volver, guardar cuatro de una vez, descartar, abrir uno de grupo y Atrás. No se probó contra staging ni se desplegó.
