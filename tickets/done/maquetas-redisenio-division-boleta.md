---
id: maquetas-redisenio-division-boleta
status: done
area: groups
created: 2026-12-20
updated: 2026-12-20
source: Jürgen tras la primera cena real con «Dividir una boleta» (13 personas, 20-dic-2026); card YAL-636
---

# Maquetas: rediseño de «Dividir una boleta» (selector, reparto flexible e imagen compartida)

Propuesta con maquetas interactivas para que Jürgen elija antes de tocar código. No cambia la app.

- **Artifact (público):** https://claude.ai/artifact/96A1odsE3dtmTvsPCzpq1B
- **Fuente en el repo:** `docs/propuestas/2026-12-20-redisenio-division-boleta/` (`index.html`, `img/`, capturas originales de Jürgen).

## Qué se propone (recomendada en cada frente)

1. **Selector de personas por línea — B:** tocar la cápsula abre una hoja con casillas, «Todos / Ninguno / Invertir»,
   contador «12 de 13» y el tipo de reparto de la línea. Alternativas: A (el menú de hoy que no se cierra), C (por persona).
2. **Reparto flexible — B:** Iguales · Porciones · % · Monto en esa hoja, con «Falta asignar» en vivo y «Listo» desactivado
   hasta que cuadre. Alternativas: A (solo porciones), C (+/− tras partir igual).
3. **Imagen compartida — B:** una fila por persona (quien pagó primero) y «Detalle de la boleta» una sola vez, con la
   cantidad separada del nombre, título de la salida y regla de propina. ≈ 3070 px de alto frente a 4160 hoy.
   Alternativas: A (mismo molde, ≈ 5650 px), C (dos imágenes).

## Los dos fallos de la imagen (causa medida)

- **Monto encogido (Raqs, Gaby):** `AmountLabel` en `DividirBoletaShareCard.swift` (líneas 103-105) fija el ancho pero no
  el alto y permite encoger al 60 %; con 13 filas, las de 5 renglones lo encogen. Reproducido en SwiftUI de macOS;
  `.fixedSize()` en los dos ejes lo corrige. Falta confirmarlo en simulador en la pieza que lo arregle.
- **Rayita fucsia suelta:** el pie del diseño «Yala» (línea 296) dibuja un rectángulo rosa pegado a la izquierda, pero
  `YalaLogo.svg` trae margen transparente a la izquierda (viewBox desde x = −720): las letras empiezan ~57 pt más a la
  derecha. El logo ya trae su rayita; el rectángulo sobra.

## Por qué el selector obliga a 11 vueltas

`DividirBoletaItemRow` (`DividirBoletaReviewStep.swift`, líneas 307-334) usa un `Menu` del sistema con un `Button` por
persona; cada toque cierra el menú. No hay `menuActionDismissBehavior` en el repo.

## Plan de piezas (se encolan cuando Jürgen elija)

1. Arreglo: monto de la imagen a tamaño fijo.
2. Arreglo: quitar la rayita suelta del diseño «Yala».
3. Hoja de la línea con casillas, Todos, Ninguno e Invertir.
4. Cápsula con contador «12 de 13».
5. Cálculo de una línea por porciones, % y monto (revisor de dinero; decidir si Grupos lo recibe: comparte `ReceiptSplitLine`).
6. Porciones, % y monto en la hoja, con «Falta asignar».
7. Imagen: cantidad aparte del nombre, título «Detalle de la boleta» y propina con su regla.
8. Título de la salida editable en el resultado (hoy `merchant` solo llega de la IA; si no, «Boleta»).
9. Imagen B: una fila por persona, quien pagó primero.
10. La imagen dice cómo se partió una línea no pareja.
