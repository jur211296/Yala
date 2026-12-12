---
id: 2026-12-12-live-activity-identidad-yala
status: backlog
area: "live-activities, widgets"
priority: medium
created: 2026-12-12
updated: 2026-12-12
card: YAL-407
source: "maquetas docs/propuestas/live-activity-identidad-yala/ (pieza 3 de 3 del refinamiento de Live Activities)"
---

# La Live Activity de Apple Pay (y sus tres hermanas) con la identidad de Yala

**Espera la elección de Jürgen.** No se encola hasta que elija en las maquetas
(`docs/propuestas/live-activity-identidad-yala/index.html`). Lo de abajo es la propuesta
**recomendada (B «Tarjeta índigo»)** con los textos recomendados; si elige otra, se reescribe esta sección.

## Qué cambia para la persona

- La tarjeta de la pantalla bloqueada se pinta con el degradado índigo del icono de Yala, con el logo
  escrito «yala» arriba a la izquierda y el monto grande a la derecha. Igual en las cuatro tarjetas
  (Apple Pay, pago planificado, presupuesto, voz).
- En la isla: logo escrito a la izquierda en la compacta, el icono de Yala en la mínima y en la expandida
  el logo con el monto entero; el monto compacto, sin «S/» y sin decimales desde 1 000, ya no se corta.
- Botón «Completar» → «Aprobar en Yala»; «Completar en Yala» (sin monto) → «Poner el monto en Yala».
- Etiquetas «Sin cuenta» / «Sin categoría» → «Falta la cuenta» / «Falta la categoría».

## Archivos que tocaría

- `YalaWidgets/Assets.xcassets/`: dos imagesets nuevos, copias de los de la app — `YalaLogo` (SVG vectorial,
  `preserves-vector-representation`) y `YalaIconBranded` (@2x/@3x).
- `YalaWidgets/Theme/WidgetColors.swift`: dos colores de fondo de la tarjeta viva (claro `#7275F3→#4E47E0`,
  oscuro `#3A35A8→#211D6B`) con su prueba de contraste en `WidgetDesignSystemParityTests` (texto blanco ≥ 4,5:1
  en el punto más claro).
- `YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift`: `TarjetaVivaPantalla` (fondo, fila del logo y
  monto, título + detalle en una línea), `TarjetaVivaBotonVista` (principal blanco con texto índigo),
  `TarjetaVivaPildoras` (ámbar sólido sobre índigo) y `TarjetaVivaIsla` (compacta, mínima, expandida, `keylineTint`).
  Quitar el `.frame(maxWidth: 64)` del lado derecho si el texto corto ya cabe.
- `Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift` (y `Pago`/`Presupuesto`/`Voz` si se
  aplica a las cuatro): el `compacto` corto. Mejor una función pura en `LiveActivities24Logica` con la regla
  «sin símbolo; sin decimales desde 1 000».
- `Yala/Resources/*.lproj/LiveActivities24.strings` (16 idiomas): `boton.completar`, `boton.completarEnYala`,
  `applePay.sinCuenta.pildora`, `applePay.sinCategoria.pildora`, `pago.sinCuenta.pildora`, y las etiquetas
  accesibles que repiten el texto.

## Pruebas

- Unit (Swift Testing, subcarpeta `LiveActivities24/Pruebas`): el monto compacto con 42.90, 954.50, 1,254.90,
  12,480.00 y US$; los textos nuevos de los botones por estado (`botonesApplePay`).
- Paridad l10n de las claves cambiadas.
- Contraste del fondo nuevo en `WidgetDesignSystemParityTests`.
- Capturas en el simulador con `-uitest-live-demo` (applepay, applepay-sin-cuenta, applepay-sin-monto,
  applepay-guardado, pago, presupuesto-90, voz) en claro, oscuro y AX5, **midiendo que la tarjeta no pase de
  160 pt** (la cabecera ya se perdió una vez por eso) y que la isla compacta no corte el monto.
- QA en iPhone real: ver la isla con un pago de prueba por el gancho (sin Apple Pay real).

## Riesgos

- El alto de 160 pt: si el título + detalle en una línea no basta con AX5, caer a la variante A en tamaños
  de accesibilidad.
- El SVG del logo tiene las letras en blanco fijo: sirve sobre índigo; no sirve sobre un fondo claro.
- Las piezas 1 y 2 del refinamiento (cuenta/categoría y cierre de la tarjeta) tocan los mismos ficheros
  (`LiveActivities24Tarjetas.swift`, `LiveActivities24ApplePay.swift`, `LiveActivities24Logica.swift`). Esta
  implementación parte de 2.4 con ellas ya mergeadas y revisa si cambiaron los estados o los botones.
