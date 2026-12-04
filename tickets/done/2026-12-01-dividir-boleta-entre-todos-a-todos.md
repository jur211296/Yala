---
id: 2026-12-01-dividir-boleta-entre-todos-a-todos
status: done
priority: high
area: "dividir-boleta, cálculo"
created: 2026-12-01
updated: 2026-12-01
card: tablero-dividir-una-boleta-si-la-frase-nombra-a-u6l1
source: "barrido de la 2.3 en el iPhone 14 antes de la build 15 (1-dic-2026)"
---

# Dividir una boleta: lo «Entre todos» se cargaba solo a quien la frase nombra

En el barrido del 1-dic, con Yo, Nero y Ana en «¿Entre quiénes?», el ceviche a Nero y las otras cuatro líneas «Entre
todos», «A cada uno» daba Nero S/ 175 y Yo y Ana S/ 0 (y con la propina a partes iguales, Nero S/ 192.50). Elegir
«Entre todos» a mano en el menú de la línea tampoco lo arreglaba. Evidencia del barrido:
`~/Claude/entregas/2026-12-01-barrido-qa-2-3-iphone-14-antes-build-15/evidencia/H2-*.png`.

**Causa:** `DividirBoletaLogic` usaba la regla de Grupos (`ReceiptSplitLogic.diners`): una línea sin asignar se reparte
entre los nombrados en alguna línea. Con uno solo nombrado, «entre todos» era esa persona. La propina a partes iguales
caía en la misma regla.

## Hecho cuando

«Entre todos» (y un extra a partes iguales) va entre todas las personas de «¿Entre quiénes?», también con una línea
asignada a una sola persona; elegido a mano da lo mismo; el caso del barrido cuadra en la revisión, el resultado y la
imagen; las pruebas nuevas caen sin el arreglo.

## Resolución (2026-12-01)

- `ReceiptSplitLogic` gana `ReceiptEveryone` (`.diners`, por defecto, y `.allPeople`) como parámetro de `diners` y
  `shares`. `DividirBoletaLogic` pasa `.allPeople` en el reparto, el desglose y la imagen. `setEveryone` no cambia: vaciar
  los asignados ya significa toda la mesa.
- La propina «a partes iguales» va entre todas las personas, también las que no tienen línea suya. La proporcional
  sigue a lo consumido.
- **El caso del barrido da Yo 38.67, Nero 97.67 y Ana 38.66** (suma 175.00). El encargo pedía 38.67 para Ana, pero
  38.67 + 97.67 + 38.67 suma 175.01: con céntimos enteros, el que sobra va a los primeros, la regla de siempre. Las tres
  líneas que no se ven en las capturas se fijaron en 24, 21 y 15.
- **Grupos «Desde un recibo» no cambia** (valor por defecto `.diners`). No es el mismo flujo: allí los miembros son todo
  el grupo y no hay «¿Entre quiénes?», así que la regla de los comensales protege a quien no estuvo en la mesa. Lo que sí
  comparte (una sola persona nombrada + «el resto entre todos» = todo a ella) queda para decidir en la card
  `tablero-grupos-desde-un-recibo-con-una-sola-pers-z5ap`.

**Pruebas:** `YalaTests/DividirBoletaEntreTodos/EntreTodosEsTodaLaMesaTests` (13 casos: el caso del barrido en revisión,
dicho con «@all», resultado, imagen «Con detalle» y desglose; «Entre todos» elegido a mano; dos nombradas; una nombrada y
una línea nueva; nadie nombrado; propina a partes iguales, también a quien no consumió; propina en proporción; y Grupos sin
cambios). Con la regla vieja caen 10 de 13; los 3 que pasan son controles. Junto a las de Dividir una boleta y
`ReceiptSplitLogicTests`: 115 pruebas en 14 suites, en verde.

**Simulador** (boleta de prueba `-uitest-receipt-split boleta`, personas Yo, Nero y Ana, el ceviche a Yo y el resto
«Entre todos»): antes Yo S/ 237.00, Nero y Ana S/ 0; después Yo S/ 107.01, Nero S/ 65.00, Ana S/ 64.99, y el resultado
dice «Te deben S/ 129.99». Capturas en `~/Claude/entregas/2026-12-01-dividir-boleta-entre-todos-a-todos-2-3/evidencia/`.
