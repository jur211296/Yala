---
id: 2026-12-13-live-activity-identidad-tarjeta-construida
status: done
area: "live-activities, widgets"
priority: medium
created: 2026-12-13
updated: 2026-12-13
card: YAL-421
source: "decisión de Jürgen del 13-dic (todas las recomendadas de las maquetas de YAL-407); pieza 2 de 2 (la cara)"
---

# La tarjeta viva con la cara de Yala: índigo, logo e icono (pieza 2 de 2)

Cards: YAL-421 (esta pieza), YAL-420 (pieza 1, textos y monto corto de la isla), YAL-407 (maquetas y refinamiento).
Sustituye a `tickets/backlog/2026-12-12-live-activity-identidad-yala.md`, que se borra.

## Qué cambia para la persona

- Las cuatro tarjetas de la pantalla bloqueada (Apple Pay, pago planificado, presupuesto y voz) se pintan con el
  degradado índigo del icono de Yala, con el logo escrito «yala» arriba a la izquierda y la cifra grande a la derecha.
  El título y el detalle van en una línea; lo que falta («Falta el monto», «Sin cuenta») en ámbar sólido; el botón
  principal es blanco con texto índigo.
- En la isla: el logo escrito a la izquierda en la compacta, el icono de Yala en la mínima y, en la expandida, el logo
  con la cifra entera y debajo título, detalle, etiquetas y botones. El borde de la isla, índigo.
- Guardar, Editar, Deshacer y los demás botones hacen lo mismo que antes. Con las Live Activities apagadas no cambia nada.

## Qué se tocó

- `YalaWidgets/Assets.xcassets/YalaLogo.imageset/` y `YalaIconBranded.imageset/`: copias byte a byte de los de la app.
- `YalaWidgets/Theme/WidgetColors.swift`: `tarjetaVivaArriba`/`tarjetaVivaAbajo` (el degradado), `tarjetaVivaRelleno`
  (etiquetas, botones secundarios y carril), `tarjetaVivaAviso`/`tarjetaVivaAvisoTexto` (el ámbar) e `islaRelleno`.
- `YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift`: `TarjetaVivaPantalla`, `TarjetaVivaCabecera`,
  `TarjetaVivaLinea`, `TarjetaVivaLogo`, `TarjetaVivaIconoYala`, `TarjetaVivaPildoras`, `TarjetaVivaBotonVista` y
  `TarjetaVivaIsla`, con `TarjetaVivaSuperficie` (índigo o isla) para los rellenos.
- Pruebas: `YalaTests/LiveActivities24/IdentidadTarjeta/IdentidadTarjetaTests` (los imagesets son copia exacta, el logo
  sigue vectorial, cada `Image("…")` de la tarjeta existe en el catálogo del widget, la cara pieza a pieza) y
  `WidgetDesignSystemParityTests.laTarjetaVivaIndigoDaAAAlTextoBlanco`.

## Qué quedó de la pieza 1 (YAL-420)

No estaba en `origin/2.4` al abrir el PR (ni abierta como PR). Por eso:
- Los textos siguen siendo los de hoy («Completar», «Completar en Yala», «Sin cuenta»): las capturas los enseñan así.
- El `.frame(maxWidth: 64)` del lado derecho de la isla compacta se queda: quitarlo toca a quien acorte el monto
  (pieza 1), en la misma línea de `TarjetaVivaIsla.isla`.

## Medido

- **Alto** (marco de la tarjeta en la pantalla bloqueada del iPhone 17 Pro, `axe describe-ui`): todas ≤ 160 pt. Apple
  Pay 151,6 pt (hoy 144,2); en AX5, 159,7 pt (hoy 187,9). Con el aire vertical de siempre, en AX5 medía 167,5 pt; con
  texto de accesibilidad el aire baja de `md` a `sm`. Tabla entera en `capturas/2026-12-13-live-activity-identidad-tarjeta/altos-*.txt`.
- **Contraste**: blanco sobre el punto más claro del degradado 4,61:1 en claro (#6063F1) y 9,31:1 en oscuro (#3A35A8);
  sobre las etiquetas y los botones secundarios, 6,32:1 y 5,56:1; texto del ámbar 9,33:1; botón principal 8,83:1.
- **Mutante**: con el punto claro de la maqueta (#7275F3), `laTarjetaVivaIndigoDaAAAlTextoBlanco` cae («El blanco da
  3,78:1 sobre el fondo claro arriba»). Restaurado.
- **Botones** en la pantalla bloqueada del simulador, con la tarjeta de verdad (`-uitest-live-applepay tarjeta`, sin
  Apple Pay real): «Guardar» la pasa a «Guardado ✓» con «Deshacer», y «Deshacer» a «Volvió a la Bandeja».
- La pantalla bloqueada pinta la tarjeta siempre en su variante oscura (con el aparato en claro sale igual: medido); la
  variante clara existe por si iOS la usa en otro sitio.

## Pendiente en el iPhone (Jürgen)

La isla no sale en las capturas del simulador. En el iPhone 14, con un pago de prueba por el gancho (sin Apple Pay real):
1. Con Yala Dev de esta versión instalada, Frank abre la tarjeta de prueba con el gancho (`devicectl … -uitest
   -uitest-live-demo applepay`, sin Apple Pay real) y Jürgen sale a la pantalla de inicio.
2. Mirar la isla compacta: logo «yala» a la izquierda y el monto a la derecha.
3. Abrir otra app que use la isla (un temporizador del Reloj): la mínima de Yala enseña el icono.
4. Mantener pulsada la isla: logo y monto entero arriba, título, detalle, etiquetas y botones debajo.

## Saltado o asumido sin preguntar

- Punto claro del degradado `#6063F1` en vez del `#7275F3` de la maqueta: con este, el blanco no llega a 4,5:1 (3,78).
- Texto secundario en blanco entero (al 80 % de la maqueta daba 3,56:1); etiquetas y botones secundarios en claro con
  negro al 18 % (el blanco al 20 % daba 3,27:1). En oscuro, el blanco al 20 % de la maqueta.
- La variante A en tamaños de accesibilidad no hacía falta: la B cabe (159,7 pt) bajando el aire; y la A, que es la
  tarjeta de hoy con otro icono, medía 187,9 pt en AX5.
- La isla mínima enseña siempre el icono, también al terminar (antes, «✓»).

## Lección

- Tras conducir la pantalla bloqueada a mano (Live Activities de demo, bloquear, tocar), las unitarias no arrancaron
  dos veces («The test runner hung before establishing connection», 0 casos); `simctl erase` del simulador lo curó.
