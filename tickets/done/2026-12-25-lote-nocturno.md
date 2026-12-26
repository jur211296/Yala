---
id: 2026-12-25-lote-nocturno
status: done
priority: medium
area: "live-activities-2-4, records-transaction-detail, ai-connector-drafts"
created: 2026-12-25
updated: 2026-12-25
card: "YAL-781, YAL-685, YAL-684, YAL-682, YAL-412"
source: "Lote nocturno del 25-dic-2026 (encargo 2026-12-25-lote-nocturno-2026-12-25)"
---

# Lote nocturno 2.4: tarjeta de dictado huérfana, detalle con texto grande y origen «Yala web» en el conector

## Qué cambia para quien usa Yala

- **Dictado (YAL-684).** Si Yala se cierra a mitad de un dictado, la tarjeta «Escuchando…» o «En pausa» se quita al volver
  a abrir la app. Salir y volver con un dictado en pausa no la quita.
- **Detalle de un registro (YAL-412).** Con texto de accesibilidad, Recurrente, Duplicar y Eliminar van al final del
  contenido. Antes quedaban fijos y tapaban casi toda la hoja, importe incluido. Con los demás tamaños se ve igual.
- **Conector de IA (YAL-682).** Un movimiento apuntado en Yala web dice «Yala web», no «Aviso del banco o automatización».
  **Hace falta desplegar el conector (`mcp/`)** para que se note.
- **Solo pruebas (YAL-685).** La prueba de «Guardar» de Apple Pay ya no elige una categoría de sistema; sale de la
  cuarentena.

## Qué se tocó

- `LiveActivities24Gestor.barrer(alArrancar:)`, que `AppBootstrapper.handleBecameActive` pide solo en la primera
  activación del proceso. Respeta la tarjeta del dictado de este arranque y la que ya terminó.
- `TransactionDetailSheet.pinsFooter`: el pie es fijo salvo con texto de accesibilidad.
- `inboxSourceLabel` en `mcp/src/inboxTool.ts`.
- `LiveActivities24PruebaUI.applePay` (solo DEBUG) y `qa/cuarentena.json`.

## Cómo se probó

- `YalaTests/LoteNocturno20261225/`: la regla de la tarjeta huérfana y la del pie, por tamaño de texto.
- `CuotasFilaDetalleUITests.test_filaCuotas_conTextoMaximo_elPieNoLaTapa`: rojo antes del arreglo, verde después.
- Simulador, pantalla bloqueada: la tarjeta sigue con Yala muerta y desaparece al relanzarla.
- `mcp`: `verBandeja.test.ts` y la suite entera.

## Fuera

- Al avisar de un posible duplicado, el conector sigue llamando «Aviso del banco o automatización» a lo apuntado en Yala
  web que ya está en la Bandeja: `inboxFuente` manda `automation` sin mirar la marca. Cambiarlo toca la regla de
  duplicados del gateway.
