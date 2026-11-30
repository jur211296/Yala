# QA guiado de la 2.3 build 13 — 30-nov-2026

iPhone 14 de QA con Yala 2.3 (13) de TestFlight. Jürgen toca; Frank mide desde la Mini.

| # | Prueba | Cards y tickets | Estado |
|---|---|---|---|
| 1 | Aviso del correo del banco con la app cerrada | k7gw, 9opb | pasó |
| 2 | Tocar el aviso: borrador con categoría y cuenta, sin Pro | wzha, 9opb | pasó |
| 3 | Un solo aviso «Ya está en tu Bandeja» | y81t · ticket notificacion-sin-duplicar-entre-fuentes | pasó |
| 4 | Los avisos de gastos resueltos se limpian solos | ticket notificaciones-que-se-limpian-solas | pasó |
| 5 | Dictar el reparto en «Dividir una boleta» | qda1 | falló: 2 cards (propina, nombre dictado) |
| 6 | Entrar con Apple en la app | 188b · ticket onboarding-2-3-single-provider-access | en curso |
| 7 | Entrar con Apple en la web | 4yc7, ljz7, yzxs | pendiente |
| 8 | Conecta tu IA (Claude) y el borrador en la Bandeja | r8hi, o9b0 · tickets conecta-tu-ia-diseno, ai-connector-drafts-in-the-inbox, claude-mcp-consent-with-apple-and-google | pendiente |
| 9 | Prueba de Pro con la compra de Sandbox | l1c5, ds65 · tickets onboarding-2-3-getting-started-complete-and-pro-trial, primeros-pasos-paso-7-implementacion | pendiente |
| 10 | «Volver a tu iCloud» sin perder datos | b23b · ticket reverse-on-the-iphone-left-the-local-store-empty | pendiente |

Montaje hecho: build 13 instalada encima de la 12 (medido con `devicectl`, 30-nov).

## Registro de la sesión

- Hallazgo · texto «Prueba de cortesía» cortado (iPhone 14, build 13) → card bug alta 2.4 tablero-bug-el-texto-de-la-prueba-de-cortesia-sa-t4en
- Hallazgo · Primeros pasos, foto: sin «Usar el recibo de ejemplo» → card bug alta 2.4
- Hallazgo · aviso de presupuesto con notificaciones denegadas: silencio → card bug alta 2.4
- Idea · invitar a volver a Pro a quien ya usó la prueba → card 2.4 con pregunta A/B/C
- Idea · invitar a volver a Pro a quien ya usó la prueba → card 2.4 con pregunta A/B/C
- Idea · ofertas y campañas de Pro (propio vs RevenueCat) → card 2.4
- 1/10 PASÓ · aviso del correo del banco con la app cerrada (build 13, iPhone 14) · k7gw → done
- 2/10 PASÓ · tocar el aviso: borrador con categoría y cuenta, sin Pro · wzha y 9opb → done
- 3/10 PASÓ · un gasto, un aviso (Apple Pay + correo) · y81t → done; ticket 2026-11-28-notificacion-sin-duplicar-entre-fuentes → done al cierre
- 4/10 PASÓ · avisos de gastos resueltos se limpian solos · ticket 2026-11-29-notificaciones-que-se-limpian-solas → done al cierre
- 5/10 FALLÓ (bloqueada) · sin grupos no hay «Dividir una boleta» en Compartido → card bug alta 2.3; el dictado queda pendiente hasta tener un grupo
- Hallazgo · Dividir una boleta: tocar fuera no cierra el teclado → card media 2.3
- 5/10 FALLÓ · dictado de Dividir una boleta: el resto OK; «Negro» no se asignó a Nero → card media 2.3; «propina a partes iguales» quedó en proporción → card alta 2.3. qda1 sigue en qa
