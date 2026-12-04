---
id: 2026-11-30-dividir-boleta-bugs-qa-guiado-2-3
status: done
priority: high
area: groups
created: 2026-11-30
updated: 2026-11-30
---
# Dividir una boleta y Compartido: cuatro bugs del QA guiado de la 2.3 build 13

Pedido de Jürgen del 30-nov-2026 (noche), antes de la build 14. Todo Compartido es gratis (decisión del 29-nov). Las
decisiones del Paso 0 están en el encargo y en el PR. Cards: «Bug: sin grupos creados, Compartido no enseña «Dividir una
boleta»», «propina a partes iguales…», «si el dictado transcribe «Negro» por «Nero»…» y «tocar fuera del campo no
cierra el teclado…».

## Qué cambia para quien usa la app

1. **Compartido sin grupos enseña «Dividir una boleta»**, bajo la fila de Nuevo gasto · Voz · Foto · Yala IA, también en
   una cuenta gratis, y también en la tarjeta de pasos (sin cuenta) y con solo grupos archivados. Antes solo salía con
   grupos activos, y en Free la otra entrada (la foto de Registros) pide Pro.
2. **«La propina a partes iguales» se reparte a partes iguales.** La IA dice ahora cómo repartir cada cargo
   (`chargeSplit`: «a partes iguales» o «según lo que consumió cada uno»); sin decirlo, sigue en proporción. **Necesita
   que Dan despliegue el gateway**: el esquema estricto de hoy no deja pasar el campo, y sin él la app lee como antes.
3. **«Negro» por «Nero» con artículo.** Medido contra staging: el modelo nunca devuelve el nombre vacío; devuelve lo
   dicho, y con artículo si la frase lo lleva («Ceviche para el negro» → «el negro»). La app probaba «el» y no casaba;
   ahora prueba sin el artículo. El prompt no cambia (el encargo pedía no tocarlo si no llegaba vacío).
4. **Tocar fuera del campo cierra el teclado** en «¿Entre quiénes?» (nombres y frase), el total a mano, la hoja de
   propina o servicio y «Tu nombre» del resultado, sin quitarle el toque a los botones ni a las filas.

## Medición del caso «Negro» (staging, 30-nov-2026, `receipt.photo`, gpt-6-luna, foto de ejemplo con «Ceviche Mixto»)

| Frase | `people` del ceviche (veces) |
|---|---|
| «Negro pagó el ceviche» | `["Negro"]` ×3 |
| «el ceviche es de Negro, la cerveza de Ana» | `["Negro"]` ×2 |
| «negro pagó el ceviche» | `["negro"]` ×2 |
| «El ceviche lo comió negro, los lomos son míos y de Carla, la propina a partes iguales» | `["negro"]` ×2 (propina `["@all"]`) |
| «Ceviche para el negro. Cervezas para todos.» | `["el negro"]` ×2 ← no casaba |
| «Yo y Carla el lomo, negro el ceviche, la chicha entre todos y la propina a partes iguales» | `["negro"]` ×2 |

El prompt nuevo de `chargeSplit` con el esquema nuevo, contra el modelo de la fila (OpenAI directo, 8 lecturas):
«la propina a partes iguales» → `equal` 2/2; «según lo que consumió cada uno» → `proportional` 2/2; «propina 10 %» → `null`
2/2; sin propina → `null` 2/2, y los consumos siempre `null`.

## Pruebas

- `YalaUITests/DividirBoletaQAGuiado23/DividirBoletaQAGuiado23UITests`: Compartido sin grupos en cuenta gratis toca
  `groups_dividir_boleta` y abre el flujo sin Pro; tocar fuera cierra el teclado en nombres, frase, propina (lista) y
  resultado, y «+» y las filas de reparto siguen respondiendo. Mutante: sin el reconocedor de la hoja de propina, rojo.
- `YalaTests/DividirBoletaQAGuiado23/`: `PropinaPartesIgualesTests` (golden de la respuesta con y sin el campo),
  `NombreConArticuloTests` (las respuestas de staging tal cual) y `DividirBoletaQAGuiado23CableadoTests` (todo fichero de
  DividirBoleta con `TextField` cierra el teclado; el botón en las tres ramas vacías).
- `gateway/test/ai.receipt-split.test.ts`: el esquema estricto exige `chargeSplit` anulable; el prompt de la app lo pide y
  el decodificador lo trata opcional.

## Queda para el iPhone (cards en «in qa», asignadas a Jürgen)

- Dictar «Negro pagó el ceviche» con Nero en la boleta y ver el ceviche asignado a Nero.
- Teclado: tocar fuera en nombres, propina y resultado lo cierra con el dedo; los botones siguen respondiendo.
- «La propina a partes iguales»: solo después del despliegue del gateway de Dan.
