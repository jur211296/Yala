---
id: 2026-12-04-favorito-marcado-al-cerrar-el-teclado
status: done
priority: medium
area: "new-record, favorites"
created: 2026-12-04
updated: 2026-12-04
card: tablero-nuevo-registro-al-tocar-un-favorito-la-f-emxc
source: "encargo pulido 2.3.1 (barrido de QA de 2.3.1)"
---

# Nuevo registro: al cerrar el teclado, el favorito elegido vuelve sin marca

La fila de favoritos se pliega con el teclado. Al cerrarlo volvía con todos los favoritos iguales: el elegido perdía la marca y, si era una bolita, su nombre.

## Hecho cuando

Opción A de Jürgen: al volver, el favorito elegido sigue marcado (y estirado con su nombre si era una bolita). La marca se quita al cambiar de tipo de registro y pasa al nuevo al tocar otro. La fila sigue plegándose con el teclado.

## Resolución

La marca vivía en un `@State` de la fila, que se desmonta con el teclado. Ahora la guarda el formulario (`NewTransactionView.chosenFavorite`) y se la pasa a la fila. Se quita al cambiar de tipo (por el observador del formulario, que sigue montado con el teclado puesto) y al empezar un registro nuevo. El favorito marcado lleva además el rasgo «seleccionado» para VoiceOver. Prueba: `YalaUITests/Pulido231Hallazgos/FavoritoMarcadoTrasTecladoUITests`.
