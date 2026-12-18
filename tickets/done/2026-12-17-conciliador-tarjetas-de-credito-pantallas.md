---
id: 2026-12-17-conciliador-tarjetas-de-credito-pantallas
status: done
priority: medium
area: accounts
created: 2026-12-17
updated: 2026-12-17
source: Pedido de Jürgen del 17-dic-2026 en el chat de Frank, card YAL-566. Parte 2 de 2; la 1 (motor) es YAL-565.
---
# Conciliador en tarjetas de crédito · Parte 2: pantallas de doble moneda y cuotas

## Qué cambia para la persona

- La fila «¿No cuadra con tu banco?» sale también en la hoja de una tarjeta de crédito, en el mismo sitio que en una
  cuenta (bajo «Así se forma tu saldo»). No sale en las archivadas ni en las de Grupos. En una tarjeta en soles y
  dólares abre la tarjeta entera, sea cual sea la moneda a la vista.
- Con día de corte se elige el **ciclo** («21 oct – 20 nov»), por defecto el último cerrado; sin día de corte, el mes de
  siempre. El rótulo dice «Ciclo», y la lectura, el título y el cierre nombran el ciclo («Comparando con tus registros
  del 21 oct al 20 nov», «Tu ciclo del 21 oct al 20 nov cuadra con tu banco»). Un ciclo de otro año lleva el año.
- En una tarjeta en dos monedas, arriba del resultado va «Soles · 1 | Dólares · 1» (o «· Cuadra» si en esa moneda no
  falta nada y el saldo cuadra). La lista y la barra siguen a la moneda elegida; «Registrar los N» y «A la Bandeja»
  guardan lo marcado de las dos, cada fila en su línea.
- La barra de una tarjeta que debe dice «Tu deuda terminaría en S/ 584.90 · El banco dice S/ 584.90», en positivo, como
  la hoja de la tarjeta.
- Las cuotas que el banco lista de una compra que Yala ya tiene en cuotas van en «Ya registradas en cuotas · N»,
  plegada, con cada fila desmarcada: «Cuota 2 de 6 · PRUEBA Celular» y el aviso «Ya registrada en cuotas: marcarla
  duplicaría el gasto». Se puede marcar (cuenta como faltante y suma al botón).
- El cierre va moneda por moneda: «Soles: cuadra con tu banco», «Dólares: quedó a US$ X del banco», cada una con su
  saldo y su «Ajustar» (solo si no cuadra y nada quedó en la Bandeja).
- Una cuenta normal y una tarjeta de una sola moneda se ven como antes (sin selector, cierre de siempre).

## Qué se hizo

- `ConciliadorLogica.ofreceConciliar` ya no excluye las tarjetas (se quitó el parámetro) y suma `esMesCalendario`.
- `ConciliadorTexto` detecta si el período es un ciclo y usa los textos de la tabla nueva `ConciliadorTarjeta.strings`
  (16 idiomas, `L10n+ConciliadorTarjeta.swift`). Así cambian también la lectura y el estado «cuadra»/«vacío» sin tocar
  sus vistas. En un ciclo también cambian la explicación de Ajustes, «Del ciclo completo» y «… de fuera del ciclo no
  entró en la comparación».
- Ajustes: selector de ciclos (`ConciliadorTarjeta.periodosElegibles`, días de la principal).
- Resultado: selector de moneda propio (cápsula con id por moneda, apilado a tamaños de accesibilidad), resultado,
  moneda y saldo de la línea elegida, sección de cuotas, barra de deuda y botones con el total de las dos monedas.
- Listo: bloque por línea con su «Ajustar» (`ConciliadorModelo.ajustar(linea:)` de la parte 1).
- Hoja de la tarjeta: la fila y el período por defecto `ConciliadorTarjeta.periodoPorDefecto`.

## Pruebas

- XCUITest `YalaUITests/ConciliadorTarjeta/ConciliadorTarjetaUITests` (semilla `-uitest-conciliador tarjeta`): fila en la
  hoja de la tarjeta, «Ciclo», segmentos con lo que falta, soles y dólares con su lista y su barra, la cuota desmarcada
  en su sección, «Registrar» con cierre por moneda y la segunda conciliación del mismo ciclo sin lo registrado.
  `test_capturas` saca la evidencia. `ConciliadorUITests` de siempre: 5/5 verde.
- Unit `YalaTests/ConciliadorTarjeta/ConciliadorTarjetaPantallasTests`: quién ve la fila, ciclo ≠ mes (también el que
  empieza el día 1), rango sin año en el año en curso y con año si no, sin rótulos repetidos en el selector, la tabla en
  los 16 idiomas con los mismos huecos, el cableado de la hoja y de las pantallas.

## Capturas

`capturas/2026-12-17-conciliador-tarjetas-de-credito-pantallas/`: `antes-claro-01-fila.png` (la hoja de la tarjeta sin
fila) y `despues-{claro,oscuro,ax5}-0{1..6}-*.png` (fila, ciclo, soles, cuotas, dólares, cierre).

## Mobbin

Sin sesión iniciada en Chrome: no se consultó. El selector sigue el molde de `GenericSegmentedPill` de la app.

## Decidido sin consultar

- La fila abre la tarjeta entera aunque la hoja enseñe la línea en dólares (el modelo concilia todas las líneas).
- El segmento dice «Soles · N» si falta algo, «Soles · Cuadra» si no falta nada y cuadra, y solo «Soles» si no falta
  nada pero queda otra diferencia (monto distinto o algo solo en Yala).
- «Marcar todos / Quitar todos» no toca las cuotas: marcarlas duplicaría el gasto.
- El cierre de varias monedas titula «Tu ciclo … cuadra con tu banco» si cuadran todas y «Quedó diferencia con el banco»
  si no; el detalle va por moneda.
- La tarjeta archivada sin fila queda cubierta por la prueba unitaria: ninguna semilla siembra una tarjeta archivada y
  añadirla tocaría la semilla de la parte 1.
- En el cierre, el saldo de la tarjeta sigue en negativo («Saldo en Yala: S/ -584.90»), igual que «Saldo hoy» de la hoja.

## Device-QA (opcional, iPhone 14 con Yala Dev)

1. Crea una tarjeta «PRUEBA-Visa» en S/ con línea en US$, corte el 20 y pago el 10, con un par de gastos del ciclo
   pasado en cada moneda.
2. Abre su hoja: la fila «¿No cuadra con tu banco?» sale bajo «Así se forma tu saldo».
3. Tócala: el rótulo dice «Ciclo» y el valor es el último ciclo cerrado.
4. Sube un PDF de estado de cuenta real de una tarjeta bimoneda: comprueba los segmentos, la barra de cada moneda y que
   «Registrar» deja cada fila en su línea.
5. Borra «PRUEBA-Visa» al terminar.

## Encontrado (fuera del alcance)

- `ConciliadorEstadoView` sigue diciendo «empezar el mes siguiente cuadrado» y «parte del mes» en una tarjeta: esa
  vista no estaba en el toca.
