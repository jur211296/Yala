---
id: 2026-12-07-lote-asistentes-y-nuevo-registro-2-4
status: done
priority: medium
area: "favorite-creation-wizard, budget-creation-wizard, nuevo-registro, favorites"
created: 2026-12-07
updated: 2026-12-07
card: tablero-asistente-de-favorito-si-cambias-de-gast-zvtu
source: "encargo nocturno del 7-dic-2026 (lote de asistentes y Nuevo registro, 2.4)"
---

# Asistentes que vuelven bien al resumen, «Guardar» que no tapa el monto en el SE y favoritos de transferencia con el ícono de su cuenta

Cuatro arreglos, una card cada uno:

- `tablero-asistente-de-favorito-si-cambias-de-gast-zvtu`: en el asistente de favorito, cambiar de gasto a transferencia desde el resumen volvía al resumen sin preguntar la cuenta de destino.
- `tablero-en-los-asistentes-atras-desde-el-resumen-ztn0`: «Atrás» desde el resumen obligaba a repetir todas las preguntas siguientes.
- `tablero-en-el-iphone-se-con-letra-grande-el-boto-zqzy`: en el iPhone SE con la letra más grande, la barra de «Guardar» tapaba el monto y no dejaba arrastrar el formulario desde él.
- `tablero-los-favoritos-de-transferencia-usan-el-i-9ffx`: los favoritos de transferencia usaban el ⇄ genérico en la lista de favoritos.

## Hecho cuando

1. Pasar de gasto a transferencia desde el resumen pregunta «¿A qué cuenta va?» y después vuelve al resumen.
2. Tras «Atrás» desde el resumen, «Siguiente» vuelve al resumen si lo demás ya estaba contestado; si el cambio invalida una respuesta, solo se pregunta esa. Vale para los cinco asistentes.
3. En el SE con el texto al máximo el monto queda a la vista y arrastrar desde él desplaza el formulario. En los demás tamaños nada cambia. El plegado de favoritos con teclado sigue igual.
4. Un favorito de transferencia lleva el ícono y el color de su cuenta de destino en Nuevo registro y en la lista; sin destino o con la cuenta borrada, ⇄. VoiceOver sigue diciendo «Transferencia».

## Resolución (2026-12-07)

1 y 2 se arreglaron en el navegador común de los asistentes (`AsistenteCreacionNavegador`):
- «Siguiente», cuando se vuelve al resumen, salta a la primera pregunta que falte por contestar.
- «Atrás» desde el resumen recuerda volver.
- El asistente de favorito olvida la categoría, y el nombre propuesto si no se escribió a mano, cuando cambia el tipo.

3: con poco alto (menos de 650 pt) y texto de accesibilidad, la línea «Para guardar, falta…» baja al final del formulario (`NewTransactionFormLayout.missingLineGoesInForm`). Antes medía 204 pt dentro de la barra.

4: una sola pieza de estilo (`FavoriteChipStyle`) para la lista y para Nuevo registro.

Pruebas:
- Unitarias en `YalaTests/LoteAsistentes24/`, con 5 mutantes muertos.
- Interfaz en `YalaUITests/LoteAsistentes24/`, en el 17 Pro y en el SE. El mutante de interfaz del SE cae.
- Capturas en `capturas/2026-12-07-lote-asistentes-y-nuevo-registro-2-4/`.
