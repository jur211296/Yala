---
id: 2026-11-30-dividir-boleta-conteo-de-grupos-inestable-en-tanda
status: backlog
priority: low
area: pruebas
owner: frank
created: 2026-11-30
updated: 2026-12-01
source: gate del relanzamiento que destrabó el conflicto del PR #1237
---
# «Dividir una boleta no crea ningún grupo» todavía cuenta 2 tarjetas en una tanda larga

El PR #1237 cambió la última aserción de `DividirBoletaSinGrupoUITests.test_groups_equalSplit_noNewGroup` para contar
las tarjetas de grupo cuando el conteo se asienta (`settledCount`, 1,5 s sin cambios) y la dio por estable con 5 de 5
seguidas, aislada.

El 30-nov, en la interfaz del gate sobre el merge de 2.3 en esa rama (21 clases, ~15 min, centinela limpio: nadie
corrió encima), cayó una vez: `XCTAssertEqual failed: ("2") is not equal to ("1")`. El conteo se quedó en 2 durante
~1,6 s, desde el toque en «Listo» (t = 38,3 s) hasta la aserción (t = 41,7 s). Aislada justo después, con
`-test-iterations 2`, pasó 2 de 2.

Lo que se vio y lo que no:

- El último fotograma del vídeo del `.xcresult` aún enseña la hoja «Reparto» con «Listo» atenuado: la hoja no había
  terminado de cerrarse cuando el test ya veía `groups_dividir_boleta` como tocable y empezaba a contar. Inferido, no
  medido: el árbol con la hoja a medio cerrar sigue duplicando la lista de Grupos más de 1,5 s en una corrida cargada.
- Lo que entraba de 2.3 en ese merge no toca Grupos ni esta hoja: el rojo no viene del merge.
- No se descartó del todo un grupo de más de verdad: las instantáneas de la interfaz del `.xcresult` acaban antes del
  conteo.

Hecho cuando: la aserción espera a que la hoja haya desaparecido del árbol (por ejemplo, a que
`dividir_boleta_done` deje de existir) antes de contar, o cuenta solo las tarjetas de la lista de Grupos, y la clase
pasa 5 de 5 dentro de una tanda de interfaz larga, no solo aislada.

**Otra vez el 1-dic** (gate del lote de bugs del barrido antes de la 2.3 final, 10 clases, ~21 min, centinela limpio):
la misma aserción, `("2") is not equal to ("1")`, con todo el reparto anterior en verde. El cambio de esa sesión no toca
Grupos ni la creación de grupos (solo cómo se compara el total impreso). Aislada justo después pasó (1 de 1, 43 s). Dos caídas en tanda en dos días: candidata a la cuarentena si vuelve.
