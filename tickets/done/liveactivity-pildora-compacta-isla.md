---
id: liveactivity-pildora-compacta-isla
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-665
source: "encargo 2026-12-21-liveactivity-pildora-compacta-isla (captura de Jürgen del 21-dic-2026: la píldora de Yala recortada junto a otra Live Activity)"
---

# La píldora compacta del Live Activity ya no se recorta

## Qué cambia para quien usa Yala

En la Dynamic Island, la tarjeta de Yala ya no enseña el monto en su forma chica. Lleva el logo de Yala a la izquierda y
a Yala IA a la derecha; mientras graba una nota de voz, el reloj; al guardar, un «✓» verde. Nada se amontona ni se
corta. Al tocarla o mantenerla pulsada, la isla grande sigue con el monto completo y los botones, y la pantalla bloqueada
no cambia.

## Opción elegida: A (logo a la izquierda, mascota a la derecha)

- **Por qué:** la guía de Apple pide lados de tamaño parecido y que cada uno quepa en un círculo de 28 pt cuando hay
  poco ancho (iPhone girado). Antes la izquierda juntaba logo y mascota (~48 pt) y la derecha la cifra (hasta 64 pt): la
  captura de Jürgen («ala» cortado por la izquierda, media mascota y «20.00» apretado) es ese recorte. Con A cada lado
  lleva una pieza (logo ~24 pt, mascota 20 pt). B (solo el logo) dejaba la isla con un solo lado y sin Yala IA.
- **La derecha, por prioridad:** reloj de la voz › «✓» › Yala IA › vacía (presupuesto o mascota apagada; iOS deja ese
  lado en negro). Nunca la cifra: tampoco el % del presupuesto ni la cifra verde que salía al terminar.
- **La mínima** (cuando conviven varias Live Activities) sigue con el ícono de Yala: medida limpia.

## Referencias

- Apple, Human Interface Guidelines › Live Activities (leída el 21-dic-2026): compacta 52,33 × 36,67 pt por lado en un
  iPhone de 393 pt (62,33 en uno de 430); mínima 36,67–45 × 36,67; con ancho limitado, 28 × 28; «Maintain a balanced
  layout with similarly sized views for both leading and trailing elements»; con varias Live Activities, iOS usa la
  mínima para hasta tres; un lado sin sentido se deja vacío.
- Mobbin: sin sesión en el Chrome de la Mini; no se pudo consultar.
- `~/Claude/referencias-ui/`: no hay referencias de Dynamic Island.

## Qué se hizo

- `YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift`: la izquierda de la compacta, solo el logo; la derecha
  (`TarjetaVivaIsla.derecha(_:mascota:)`), reloj › «✓» › mascota, con tope de 44 pt (antes 64). La expandida, la mínima
  y la pantalla bloqueada no se tocaron. La lógica sigue calculando `estado.compacto` (lo usan los tests de textos).
- `YalaTests/LiveActivityIslaCompacta/IslaCompactaTests`: qué va a cada lado y en qué orden, sin cifra, la mínima con
  el ícono y que cada lado quepa en 28 pt. Un mutante (devolver la cifra verde al «✓») sale rojo.
- `IdentidadTarjetaTests` no cambió: el logo sigue a la izquierda.

## Capturas (simulador iPhone 17 Pro, iOS 27.2, `simctl io recordVideo`)

En `/Users/jur/Claude/entregas/2026-12-21-liveactivity-pildora-compacta-isla/evidencia/`:
- Antes: `antes-1-compacta-sola-oscuro`, `antes-3-compacta-sola-claro`, `antes-2-conviviendo-oscuro`.
- Después: sola `despues-1-compacta-sola-oscuro` y `despues-1b-compacta-sola-claro`; conviviendo con otra app
  `despues-2-conviviendo-oscuro` y `despues-3-conviviendo-claro`; voz `despues-4`, guardado `despues-5`,
  presupuesto `despues-6`, monto grande `despues-7`. Cada una con su recorte `-isla.png`.

## Device-QA (iPhone, no bloquea)

1. Instala Yala Dev en el iPhone 14 y abre una tarjeta de prueba (gancho `-uitest-live-demo applepay`).
2. Ve al inicio y abre una app que gire (por ejemplo Fotos con una foto). Gira el iPhone a lo ancho.
3. Mira la isla: el logo y la mascota deben verse enteros, sin cortes.
4. Con un temporizador del Reloj en marcha, comprueba que Yala sale como ícono completo.
