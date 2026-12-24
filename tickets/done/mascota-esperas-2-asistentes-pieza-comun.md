---
id: mascota-esperas-2-asistentes-pieza-comun
status: done
priority: medium
area: "ui-ds-v4, primeros-pasos, yala-ia-guiados"
created: 2026-12-23
updated: 2026-12-23
card: YAL-726
source: "maquetas E1 a E4 de «La mascota en las esperas», aprobadas por Jürgen el 23-dic-2026"
---

# «La Gota pregunta»: una sola forma para la bienvenida, los asistentes y las preguntas del chat

Había tres marcos distintos para lo mismo (una pregunta, sus respuestas y lo que se va armando) y el chat tenía un cuarto,
con su caja y su borde.

## Qué cambia para quien la usa

1. **La Gota hace la pregunta** en su globo, a 72 pt, en la bienvenida, en Primeros pasos (cuenta, presupuesto y pago), en
   los asistentes «Nuevo…» (cuenta, presupuesto, pago, préstamo, grupo y favorito) y en las preguntas guiadas de Yala IA.
2. **Arriba, dónde vas**: el título, «2 de 4» y los tramos.
3. **Lo que se crea, siempre a la vista.** En los asistentes «Nuevo…» la tarjeta salía solo en el resumen; ahora se llena
   desde la primera pregunta.
4. **Una sola fila de opción** (icono en su cuadro, borde del acento en la sugerida y la elegida) y el campo de texto o de
   monto con el borde del acento.
5. **En el chat, sin caja**: la tira con lo que se crea y sus tramos, la Gota que pregunta y las opciones a todo el ancho.
   La frase de entrada va dentro del globo de la primera pregunta: una Gota, no dos.
6. **Al terminar, la Gota celebra**: en la bienvenida, en Primeros pasos, en el chat (en lugar del ✓) y en «Nuevo…», donde
   la hoja se cierra sola a los 1,4 s. En el resumen, la Gota propone.

Preguntas, orden, textos, valores sugeridos, «Usar formulario», «Ahora no», «Cambiar» y «Lo dijiste tú» siguen igual.

**Mascota apagada:** la misma cabecera, tarjeta y opciones, con la pregunta suelta. Los asistentes se cierran al crear, sin
espera, y el chat conserva su burbuja y su ✓. **Letra de accesibilidad:** igual, sin la Gota al lado. **Reducir
movimiento:** la Gota quieta y los pasos sin animación.

## Dónde vive

`Yala/App/Views/Shared/MascotaPregunta/`. `MascotaPreguntaLogic` decide el paso, los tramos y qué hace la Gota; las vistas
son la cabecera, la pregunta, el final, la opción y las tarjetas. `TutorialOptionButton` y `AsistenteOpcion` conservan su
firma y pintan la opción común. Los 72 pt pasan del tope de 64 de la mascota en uso: se decide en la pieza, porque aquí la
Gota es quien pregunta y no un avatar.

## Pruebas

- `YalaTests/MascotaPregunta/`: paso actual, tramos, celebración al final, tamaños, textos en los 16 idiomas y el cableado de
  los marcos.
- Cobertura: `qa/coverage/yala-ia-guiados/2026-12-23-la-gota-pregunta.json`.
