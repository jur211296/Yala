---
name: capturas-antes-despues-con-la-misma-prueba
description: Antes/después de varias pantallas con UNA prueba de capturas corrida en la base (git archive) y en el árbol; qué no desplazó y qué sí, y «N/A» que solo sale con «Este mes».
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Antes/después con la misma prueba"
---

Molde que funcionó el 29-nov-2026 (lote 5 de 2.3, Max): `git archive HEAD` a una carpeta del scratchpad + `Secrets.xcconfig`,
la MISMA clase `test_capturas_*` (solo `attach`, sin aserciones de lo nuevo) copiada a las dos copias, `build-for-testing`
con `-derivedDataPath` propio en cada una y `xcresulttool export attachments` para sacar los PNG por nombre.

Lo que se intentó y no funcionó:
- **Desplazar con `coordinate.press(forDuration: 0.05, thenDragTo:)`** en Estadísticas no movió nada (iOS 27.2): la captura
  salía siempre arriba. `window.swipeUp(velocity: .slow)` en bucle hasta dejar el elemento en la franja 15–85 % sí.
- **Capturar Distribución con la semilla `minimal` en «Todo el tiempo»**: no hay período anterior y los chips de cambio no
  salen, así que el «N/A» del antes no se ve. Lanzar con `-defaultPeriod thisMonth`.
- **Elegir la fila pagada del detalle por `scheduled_occurrence` a secas**: la primera es la próxima fecha; filtrar por
  `label CONTAINS "Pagado"`.

**Cómo aplicarlo:** al preparar evidencia de varias pantallas, escribe la prueba de capturas antes de tocar la app y córrela
en la base; arreglar el helper cuesta una recompilación del target de pruebas de la base (minutos), no de la app.
