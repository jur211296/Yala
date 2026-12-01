# Segundo barrido de la 2.3 tras los arreglos, antes de la build 15 — 1-dic-2026

Mini, sesión semi (15:45–16:15 de Lima). iPhone 14 de pruebas (iOS 27.2.1) por Device MCP con **Yala Dev compilada de
`origin/2.3` (`d2b8e16b94`) más los dos PR de arreglos todavía en cola** —Dividir una boleta (`421cd93405`) y Grupos con
Google (`17e987e877`)— contra staging. Los dos PR esperaban su CI; se probó su código mezclado en local para no esperar.

**Qué entró desde el primer barrido.** Solo un PR con algo de la app: los rojos de UI de la nocturna, y no toca nada
bajo `Yala/` (`git diff --stat acd67b4aec d2b8e16b94 -- Yala/` vacío). Lo demás del primer barrido no se repitió: sigue
probado y sin cambios.

**Decisión de Jürgen incorporada** (capturada el 1-dic 14:07): el push a 2.3 solo compila y la nocturna corre en 4
tandas; estabilidad de pruebas de interfaz y pulido chico pasan a 2.4, ahora solo bugs importantes; tras los arreglos de
Dividir una boleta y de Grupos con Google, otro barrido, y recién entonces la build de TestFlight. Este barrido es ese
paso; la parte del CI la aplica el encargo del CI de macOS.

## Resultado

| Qué | Dónde | Resultado |
|---|---|---|
| Usuario nuevo por la puerta de Grupos: bienvenida › Dividir gastos con amigos › Entrar con Google › **Solo crear mi cuenta** (cuenta de nube recién borrada) | iPhone 14, staging | **Pasa**: de «Continue» en Google al consentimiento de Grupos en ~3 s, sin girar · `01-*.png` |
| Consentimiento, nombre y Grupos vacío | iPhone 14 | Pasa · `02-*.png` |
| Crear grupo (asistente de 6 pasos) y registrar un gasto del grupo | iPhone 14 | Pasa · `03-*.png` |
| **Activar Yala completo desde solo Grupos, en la nube**: conversación (nombre, moneda, qué llevar) › «¿Traemos tus gastos de grupo?» › Sí | iPhone 14, staging | **Pasa**: Panel con Primeros pasos, el gasto del grupo traído, sin cierre de la app · `04-*.png` |
| Registrar un gasto personal (Nuevo registro) | iPhone 14 | Pasa tras crear la primera cuenta · `05-*.png` · hallazgo H6 |
| **Dividir una boleta con foto y texto**: boleta real de S/ 175, Yo, Nero y Ana, «Nero paga el ceviche y el resto entre todos» | iPhone 14, staging | **Pasa**: Yo S/ 38.68, Nero S/ 97.67, Ana S/ 38.65 (suma 175.00), «Te deben S/ 136.32»; «Registrar mi parte» guarda S/ 38.68 · `06-*.png` · hallazgo H8 |
| Dividir una boleta con voz | iPhone 14 | **No con voz real**: el iPhone no oye el altavoz del Mac. El dictado no cambia desde el 29-nov y Jürgen lo probó en su QA guiado del 30-nov; el arreglo actúa sobre el texto ya transcrito y la misma frase escrita pasa |
| Usuario que vuelve por la puerta principal: cerrar sesión › Entrar con Google › Cargar mis datos y entrar | iPhone 14, staging, dos veces | Pasa: entra en segundos con sus registros · `07-*.png` |
| Tras volver a entrar, el gasto de grupo traído al activar | iPhone 14 | **FALLA** (hallazgo H7): sale de Registros y del saldo (+S/ 48) y aparece en la Bandeja pidiendo la cuenta. **Arreglado en esta sesión** (abajo) |
| Control: gasto de grupo hecho después de activar («Helado», reflejado en Efectivo), y otra vuelta de cerrar y entrar | iPhone 14 | Pasa: sigue en Registros y en el saldo |

Tiempo en el iPhone 14: ~25 min. Pruebas de interfaz (XCUITest): ninguna en esta sesión; el presupuesto no aplicó.

## Hallazgos

| # | Qué | Prioridad | Card |
|---|---|---|---|
| H7 | **Al volver a entrar (o en otro teléfono), los gastos de grupo que trajiste al activar Yala completo desde solo Grupos cambian de forma.** No se pierden: salen de las finanzas y vuelven como borrador de la Bandeja («¿de qué cuenta salió?»). Causa medida en el store del iPhone: la activación los dejaba con la forma de solo Grupos y el primer re-puente en Yala completo los convertía. Jürgen decidió que la build 15 espere el arreglo; hecho y probado en el iPhone 14 en esta sesión, en el PR «Activar Yala completo desde solo Grupos: lo traído ya no cambia al volver a entrar» (https://github.com/jur211296/Yala/pull/1275). Card en done. | alta, 2.3 | `tablero-al-volver-a-entrar-desaparecen-de-tus-fi-og2p` |
| H6 | Nuevo registro sin ninguna cuenta: la hoja «Cuenta» dice «Aún no tienes cuentas» y no deja crear una. Igual que en la 2.2, pero en la 2.3 la bienvenida ya no crea cuenta. | media, 2.4 | `tablero-nuevo-registro-sin-cuentas-la-hoja-cuent-x40x` |
| H8 | Dividir una boleta: el redondeo por línea deja siempre el céntimo de menos a la última persona (Ana paga 3 céntimos menos que Yo por lo mismo; la suma cuadra). | baja, 2.4 | `tablero-dividir-una-boleta-el-redondeo-por-linea-iwu8` |

## Encontrado sin card

- Los textos con «vosotros» del asistente de grupo («¿Cómo soléis dividir…?») salen de la traducción de España: el
  iPhone 14 está en español de España. No es un fallo.
- Un aviso de Slack del iPhone de Jürgen se llevó un toque y abrió Slack, como en el primer barrido. No se escribió nada.
- El Device Hub de Xcode tenía tomado el reflejo del iPhone 14 al empezar; se recuperó con «Reconnect» de Device MCP.

## Destino de las cards de 2.3 en «in qa»

| Card | Destino | Motivo y evidencia |
|---|---|---|
| `tablero-dividir-una-boleta-mas-clara-personaliza-qda1` | done si su arreglo entró al cerrar; si no, qa | Reparto «Entre todos» correcto con la boleta real · `06-*.png`. Dictado real: QA guiado del 30-nov |
| `tablero-logos-de-suscripcion-en-pagos-planificad-9nn7` | qa | Visto bueno de diseño de Jürgen (sin cambios desde el primer barrido) |
| `tablero-nuevo-registro-sugerencias-de-descripcio-y6du` | qa | Visto bueno de diseño de Jürgen |
| `tablero-yala-ia-detectar-medio-de-pago-yape-plin-v466` | qa | Visto bueno de diseño de Jürgen |
| `tablero-gateway-en-produccion-d1-db-is-overloade-o1yy` | qa | Despliegue de Dan y Sentry; no es prueba de la app |
| `tablero-los-goldens-del-gateway-hacen-en-serie-l-j93f` | qa | Credenciales de staging; no es prueba de la app |
| `tablero-no-se-guarda-cuantos-tokens-gasta-cada-f-3z6j` | qa | Despliegue y una semana de datos |
| `tablero-endurecer-el-conector-mcp-en-produccion-pv2l` | qa | Sin prueba posible |
| `tablero-telemetria-propia-en-cloudflare-y-dashbo-dyhx` | qa | Sin prueba posible |
| `tablero-mezcla-con-voz-de-los-reels-ig-semana-3-vfsf` | qa | Sin prueba posible (marketing) |
| `tablero-yala-web-probar-a-entrar-en-produccion-c-yzxs` | qa | Sin prueba posible; es de 2.4 |

Las cards de los dos arreglos ya estaban en done (las cerró su sesión): esta pasada las confirma en el iPhone 14.

Los ficheros de `tickets/qa/` no cambiaron desde el primer barrido y quedan fuera del `toca:`: los retiene lo mismo
(tabla de `docs/qa/barrido-2-3-iphone-14-antes-build-15/lista.md`).

## Evidencia

`~/Claude/entregas/2026-12-01-barrido-qa-2-3-tras-arreglos-antes-build-15/evidencia/` (capturas del iPhone 14 a
1170×2532). Antes y después de los dos arreglos: `antes-1.png` / `despues-1.png` (reparto de la boleta) y
`antes-2.png` / `despues-2.png` (Grupos con Google). H7: `antes-3-pizza-en-bandeja-tras-volver-a-entrar.png` frente a `despues-3a-tras-activar-panel.png`, `despues-3b-tras-activar-bandeja.png` y `despues-3c-tras-volver-a-entrar-bandeja.png` (con el arreglo, lo mismo al activar y al volver a entrar).
