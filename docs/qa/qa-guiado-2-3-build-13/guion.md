# QA guiado de la 2.3 build 13 — 30-nov-2026

En el iPhone 14 de QA, con Yala 2.3 (13) de TestFlight instalada encima de la 12. Jürgen tocaba el teléfono y Frank
medía desde la Mini, con el código y capturas por Device MCP. El guion juntaba la tanda del barrido de la build 13 y los
cuatro montajes de las builds 7 y 8 que nunca se habían corrido.

## Resultado: 9 pasaron, 1 falló

| # | Prueba | Resultado | Cards |
|---|---|---|---|
| 1 | Aviso del correo del banco con la app cerrada | Pasó | k7gw → done |
| 2 | Tocar el aviso: borrador con categoría y cuenta, sin Pro | Pasó | wzha, 9opb, 3w7z → done |
| 3 | Un gasto, un aviso: Apple Pay y correo del mismo pago | Pasó. Se adaptó: el barrido pedía reenviar el mismo correo, y dos avisos de la misma fuente nunca se unen | y81t → done |
| 4 | Los avisos de gastos resueltos se limpian solos | Pasó | (ticket, sin card) |
| 5 | Dictar el reparto en «Dividir una boleta» | Falló: el dictado funciona, pero «Negro» no se asignó a Nero y la «propina a partes iguales» quedó en proporción | qda1 sigue en qa · 2 cards nuevas |
| 6 | Entrar con Apple a la cuenta creada con Google | Pasó: «Ya tienes una cuenta» con el correo, misma cuenta | 188b → done |
| 7 | Entrar con Apple en la web | Pasó: mismo saldo, nada se sale | 4yc7, ljz7 → done · yzxs sigue (falta Google y QR) |
| 8 | Conecta tu IA (Claude) | Pasó: Jürgen ya lo probó en su cuenta | r8hi, o9b0 → done |
| 9 | Pro con la compra de Sandbox | Dada por buena por Jürgen, sin repetir: la cuenta de Sandbox ya usó la prueba | l1c5, ds65 → done |
| 10 | «Volver a tu iCloud» sin perder datos | Dada por buena por Jürgen, sin repetir | b23b → done |

## Bugs e ideas nuevos (cards en el tablero)

| Card | Versión | Prioridad |
|---|---|---|
| Sin grupos creados, Compartido no enseña «Dividir una boleta» (y en Free no hay otra entrada) | 2.3 | alta |
| «Propina a partes iguales» dicha o escrita se reparte según lo que consumió cada uno | 2.3 | alta |
| Primeros pasos vuelve a empezar al volver a entrar a una cuenta que ya los había completado (pregunta A/B/C) | 2.3 | alta |
| El dictado transcribe «Negro» por «Nero» y la línea queda sin asignar | 2.3 | media |
| Dividir una boleta: tocar fuera del campo no cierra el teclado | 2.3 | media |
| El texto de la «Prueba de cortesía» sale cortado en el iPhone 14 | 2.4 | alta |
| En la práctica de Primeros pasos, la foto no ofrece «Usar el recibo de ejemplo» | 2.4 | alta |
| Con las notificaciones de Yala apagadas, pedir un aviso de presupuesto no dice nada (5 flujos) | 2.4 | alta |
| Yala Pro recuerda a quien ya estuvo: «Volver a Pro» en vez de «Suscribirse» (idea de Jürgen) | 2.4 | media |
| Ofertas y campañas de Yala Pro: con lo nuestro o con RevenueCat (idea) | 2.4 | media |

## Lo que el guion no traía

Había 43 cards de 2.3 en «in qa» fuera del guion. Con el OK de Jürgen se revisaron una a una:

- **38 a done.** Su PR entró en 2.3 antes de la build 13 y se verifican con sus pruebas, sin iPhone (filtro del barrido).
- **Siguen en qa, con nota de qué falta:** h8tt (Vaciar datos en modo nube, reproducir en el iPhone), o1yy (confirmar
  producción y Sentry), pn3l (Gmail con varias cuentas hasta agregar el reenvío), ev4e («Eliminar mi cuenta» ya se ve;
  falta el borrado completo) y qda1 (Dividir una boleta, por los dos bugs nuevos).
- Las de espera o visto bueno siguen como estaban: buzón y gateway, telemetría, MCP en producción, gastos hormiga,
  logos, sugerencias, medio de pago en Yala IA, repartir un recibo y el reel de Lola.

## Tickets que pasaron y siguen en `tickets/qa/`

El `toca:` del encargo no incluía `tickets/qa/`, así que no se movieron. Pasaron y se pueden cerrar:
`2026-11-28-notificacion-sin-duplicar-entre-fuentes`, `2026-11-29-notificaciones-que-se-limpian-solas`,
`2026-11-22-conecta-tu-ia-diseno`, `ai-connector-drafts-in-the-inbox`, `claude-mcp-consent-with-apple-and-google`,
`onboarding-2-3-single-provider-access`, `onboarding-2-3-getting-started-complete-and-pro-trial`,
`2026-11-20-primeros-pasos-paso-7-implementacion` y `reverse-on-the-iphone-left-the-local-store-empty`.

## Informe visual

https://claude.ai/artifact/JqQd1i7EZUJWD3t4boiNcW (público)

## Evidencia

`~/Claude/entregas/2026-11-30-qa-guiado-2-3-build-13/evidencia/`: «Dónde viven tus datos» en la nube, «Tu cuenta de
Yala» con Google, «Ya tienes una cuenta» al entrar con Apple y Primeros pasos reaparecido en «2 de 7».

## Registro de la sesión

- Build 13 instalada encima de la 12 (medido con `devicectl`).
- 1/10 pasó · aviso del correo del banco con la app cerrada (k7gw).
- 2/10 pasó · borrador con categoría y cuenta, sin Pro (wzha, 9opb, 3w7z).
- 3/10 pasó · un gasto, un aviso con Apple Pay y correo (y81t).
- 4/10 pasó · los avisos resueltos se limpian solos.
- 5/10 falló · dictado de Dividir una boleta: nombre dictado y propina a partes iguales.
- 6/10 pasó · Tu cuenta de Yala con Google y entrar con Apple (188b); hallazgo: Primeros pasos reaparece.
- 7/10 pasó · web con Apple (4yc7, ljz7).
- 8/10 pasó · Conecta tu IA, probado por Jürgen en su cuenta (r8hi, o9b0).
- 9/10 y 10/10 · dadas por buenas por Jürgen (l1c5, ds65, b23b).
- Hallazgos sueltos: texto de cortesía cortado, recibo de ejemplo ausente, aviso de presupuesto sin permiso, teclado
  de Dividir una boleta, botón sin grupos, y dos ideas de Pro.
