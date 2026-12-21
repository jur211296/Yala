---
id: boleta-hoja-linea-selector-y-reparto
status: done
area: groups
created: 2026-12-21
updated: 2026-12-21
source: Jürgen tras la cena de 13 con «Dividir una boleta» (20-dic-2026); eligió selector B y reparto B el 21-dic; card YAL-655
---

# Boleta: hoja de la línea con selector de personas y reparto flexible

Piezas 3 a 6 del plan de `tickets/done/maquetas-redisenio-division-boleta.md`. La imagen compartida (A) va en la pieza
siguiente y aquí no se tocó.

## Qué cambia para quien usa la app

- En «Revisa el reparto», la cápsula de cada línea dice cuántos van y cómo se parte («12 de 13 · Iguales»). Sin nadie
  marcado sigue diciendo «Entre todos», como siempre.
- Tocarla abre la hoja de la línea: la lista entera de personas con casillas, «Todos», «Ninguno» e «Invertir», y bajo
  cada nombre cuánto le toca mientras marcas. Marcar no cierra la hoja: «Todos» y quitar a Lucho son dos toques.
- Arriba, Iguales · Porciones · % · Monto. En % y Monto, una franja dice en vivo cuánto falta o sobra y Listo no se
  activa hasta que cuadre; «Repartir lo que falta entre los vacíos» completa a quienes quedaron sin poner.
- Cancelar deja la línea como estaba.

## Decisiones menores (tomadas en la sesión)

1. El reparto flexible es un dato opcional de la línea (`ReceiptSplitLine.split`). Sin él, el cálculo es exactamente el
   de antes; «Dividir con IA» de Grupos nunca lo pone y no cambia.
2. La línea se reparte entera en proporción a los valores de los marcados, en céntimos enteros; los céntimos que faltan
   van de a uno con la misma rotación de siempre. Porciones iguales dan lo mismo que Iguales.
3. Si alguien se quita de la boleta, su % o su monto se reparte entre los que quedan en proporción a lo que tenían
   (60-30-10 sin el del 10 pasa a 66,67-33,33): la línea sigue cuadrando. Una línea que queda sin nadie vuelve a
   «Entre todos».
4. «Entre todos» es una fila propia arriba de la lista (igual que en el menú de antes). Sin nadie marcado, Listo guarda
   «Entre todos».
5. 13 de 13 marcados a mano dice «13 de 13 · Iguales» (no «Entre todos»): mismo reparto, otra forma de decirlo.
6. En %, la franja da el dinero y el % («Falta asignar S/ 2.40 · 10 %»). Porciones de 0 a 9 por persona.
7. «Por igual» de la boleta entera ignora el reparto flexible, como ya ignoraba quién comió qué.

## Quedó fuera

- La imagen «Con detalle» todavía no dice cómo se partió una línea no pareja (pieza 10 del plan): suma bien, pero una
  línea 60-30-10 sale como «entre 3».
- Grupos puede recibir la misma hoja más adelante sin rehacer el cálculo.
