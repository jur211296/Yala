---
id: 2026-12-12-cuotas-editar-conserva-primera-cuota
status: done
priority: high
area: "cuotas, tarjetas"
created: 2026-12-12
updated: 2026-12-12
source: "encargo 2026-12-12-cuotas-editar-conserva-primera-cuota · card YAL-389 · hallazgo H5 del PR «Cuotas: pasar a cuotas una compra que ya iba en cuotas en el banco» (card YAL-411)"
---

# Cuotas: editar una compra en curso conserva la primera cuota

Card: [YAL-389](https://linear.app/yala-pe/issue/YAL-389/cuotas-editar-cuotas-de-una-compra-ya-en-curso-corre-la-primera-cuota).
Cierra también lo que quedó abierto en la card YAL-411 (el chip de cuotas de Nuevo registro).

## Qué cambia para quien usa la app

Al editar un gasto que ya iba en cuotas y cambiar solo el número de cuotas o la TEA desde el chip de cuotas de Nuevo
registro, la primera cuota ya no salta al pago del corte siguiente a hoy: se queda donde estaba. El formulario de
cuotas, abierto desde el chip, enseña la primera cuota guardada. Solo se mueve si la persona cambia la gracia a
propósito, y entonces se mueve desde lo guardado.

Con una tarjeta sin días de corte ni de pago, «Editar cuotas» del detalle tampoco mueve la primera cuota.

Una compra nueva sigue contando desde la compra y «Pasar a cuotas» un gasto sin cuotas sigue contando desde hoy.

Antes y después, con capturas y el resultado de las pruebas: https://claude.ai/artifact/AnotXXMoKYfkRcY6YXiqRk

## Medido antes de construir

- El PR vecino «Cuotas: pasar a cuotas una compra que ya iba en cuotas en el banco» (YAL-396) ya había entrado en
  2.4 y había arreglado «Editar cuotas» del detalle (`CompraEnCuotasLogic.baseGuardada`). Su prueba de ida y vuelta
  pasa y no se rehízo.
- Seguía roto el chip: `CompraEnCuotasService.elegidas(de:)` medía la gracia desde la primera cuota de HOY y la
  recortaba a 0…3, y `escribir(_:en:yaGuardada:)` volvía a calcular desde hoy.
- Y un hueco del editor: `baseGuardada` solo leía la base desde la compra si «el corte de la compra ya cerró», que
  sin día de pago nunca es verdad.

## Qué se tocó

- `CompraEnCuotasService`: `CuotasElegidas.base` (opcional, `nil` en compras nuevas y al pasar a cuotas);
  `elegidas(de:)` lee base y gracia con `baseGuardada`, sin tope; `primeraCuota`/`primerPago` aceptan la base y la
  usan con un registro guardado.
- `CompraEnCuotasLogic.baseGuardada`: lee la base desde la compra siempre que lo guardado sea anterior a lo de hoy, y
  también cuando solo la compra reproduce al día la fecha guardada (tarjeta sin día de pago, cuota en el mes de hoy
  + 1 o después: hallazgo del revisor).
- `CompraEnCuotasEditorView`: `baseCargada` (de lo guardado en «Editar cuotas», de `elegidas.base` en el chip), la
  usa al calcular la primera cuota aunque no haga la pregunta, quita el tope de 3 meses del chip y la devuelve en
  «Listo». `NewTransactionView` no se tocó.

## Pruebas

- `YalaTests/Cuotas24/EditarConservaPrimeraCuota/EditarConservaPrimeraCuotaTests` (12 pruebas, `hoy` y calendario de
  Lima fijos): solo TEA, solo cuotas, ida y vuelta de 1 a 12 meses atrás × 2 bases × gracia 0…3, gracia de 5 meses,
  tarjeta sin fechas (cuota dos meses antes y en el mes de hoy + 1 o después, con gracia 0, 2 y 3), sin cambios no
  reescribe, cambiar la gracia mueve desde lo guardado, y los dos caminos que no
  cambian (compra nueva, pasar a cuotas). Editor: compra en curso y tarjeta sin fechas.
- **En 2.4 sin el arreglo: 7 rojos** (los 6 del chip y el editor sin fechas).
- `EditarConservaPrimeraCuotaCableadoTests`: el formulario carga, usa y devuelve la base (source-scan sin
  comentarios), y el servicio escribe con ella.
- **Con el arreglo: 160/160 en las 15 suites de Cuotas24** (CorteCuadra, PrimeraCuotaCorte, ChipRegistro,
  CompraEnCuotasLogic y YaIbaEnCuotas incluidas).
- **Mutante** (el chip vuelve a ignorar la base al escribir): caen los 6 casos del chip, la ida y vuelta en 43
  combinaciones. Restaurado.
- Simulador, semilla `tarjeta-limite`: «Supermercado QA» (29 nov, corte 2, pago 23) pasada a cuotas con «Ya iba»
  (primera el 23 dic). Desde el chip, 6 → 7 cuotas y guardar: en 2.4 el detalle decía «7 cuotas · Empieza en ene.
  2027»; con el arreglo, «7 cuotas · Cuota 1 de 7» y «Editar cuotas» sigue en el 23 dic.

## Saltado o asumido sin preguntar

- `NewTransactionView.swift` no hizo falta tocarlo: la base viaja dentro de `CuotasElegidas`.
- La prueba del editor se escribe sobre la lógica que usa la vista (`baseGuardada` + `primeraCuota(…base:)`), no
  sobre la vista.
- **Límite conocido, sin arreglar** (revisor, ronda 2; Jürgen lo dio por bueno): con una tarjeta sin días de corte ni
  de pago, un gasto pasado a cuotas «ahora» un día distinto del de la compra y editado otro día distinto sigue moviendo
  la primera cuota unos días al editar (ejemplo: compra del 20 nov, pasada a cuotas el 3 dic con primera cuota el 3
  ene, editada el 12 dic: queda el 12 ene). Esa fecha no se puede escribir como «base + meses de gracia». Ya pasaba
  en 2.4. Arreglarlo pide llevar la fecha guardada en `CuotasElegidas` o un tercer tipo de base.
- La cabecera del cableado de la vista se fija con un source-scan (`EditarConservaPrimeraCuotaCableadoTests`), no con
  una prueba de interfaz nueva: el encargo limita la prueba nueva a `YalaTests/Cuotas24/EditarConservaPrimeraCuota/`.

## Decidido sin consultar

- La base va en `CuotasElegidas` y no como la fecha guardada: si la persona cambia la fecha de la compra en el
  formulario y además las cuotas o la TEA, la primera cuota sigue a la fecha nueva. Si cambia solo la fecha, las
  cuotas no se reescriben y la primera cuota queda donde estaba (como en 2.4; señalado por el revisor, sin tocar).
- `base` solo se llena con «Ya iba en cuotas»; con «La paso ahora» queda `nil`, que es el cálculo de siempre de un
  registro guardado. Así una prueba vieja del chip («vuelven al chip como se eligieron») no cambia.
- La tarjeta sin fechas entra en el arreglo: es el mismo fallo (editar mueve la primera cuota) por otra rama.

## Lección

Un arreglo de «editar no mueve X» tiene que recorrer todas las puertas de edición: el PR vecino arregló «Editar
cuotas» del detalle y dejó el chip de Nuevo registro, que guarda por otro servicio. Y una condición de dominio («el
corte ya cerró») usada como guarda de una lectura de lo guardado deja fuera los casos donde esa condición no aplica
(tarjeta sin fechas).
