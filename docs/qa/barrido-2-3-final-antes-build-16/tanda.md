# Para probar tú en la build 16

**Nada en el iPhone.** Los cuatro arreglos de la build 16 y la regresión de los flujos críticos pasaron en el iPhone 14
(`lista.md`). Ningún punto pendiente cumple a la vez «grave» y «no se puede probar sin ti».

## Lo que podrías decidir antes de subir la build 16 (sin teléfono)

H2: sin ninguna cuenta, ni Nuevo registro ni un gasto de grupo se guardan, y la hoja «Cuenta» no ofrece crear una. La
salida es Panel › «Crea tu primera cuenta», que Primeros pasos ya pone primero. Recomendación: que siga en 2.4 con H6,
como se decidió en el barrido anterior. Si prefieres que entre en la 16, es un arreglo corto fuera de este encargo
(el selector de cuenta de los dos formularios).

## Visto bueno de diseño (sin teléfono, por Frank, una pregunta por mensaje)

Las mismas de los barridos anteriores; no cambiaron. Capturas en
`~/Claude/entregas/2026-12-01-barrido-qa-2-3-iphone-14-antes-build-15/evidencia/`.

| Ticket | Qué se pregunta |
|---|---|
| `scheduled-payments-show-subscription-logos` | ¿Se ven bien los logos en la lista, la línea de tiempo y el calendario? |
| `new-record-suggests-previous-descriptions` | ¿Las sugerencias son las que esperabas, y está bien que al tocar una ponga también la categoría y la cuenta? |
| `insights-small-recurring-spending-card` | ¿Te gusta la tarjeta de gastos hormiga? |

## Lo que pasó a done

| Card o ticket | Motivo | Evidencia |
|---|---|---|
| «Dividir una boleta» más clara (`tablero-dividir-una-boleta-mas-clara-personaliza-qda1`) | Su arreglo (PR 1272) ya está en 2.3 y el reparto, la propina y «Registrar mi parte» pasan en el iPhone 14; el dictado real lo validó Jürgen el 30-nov | `despues-2-propina-pedida-sin-aviso.png`, `H1-con-coma-ceviche-a-nero.png` |

## Lo que se queda y por qué

| Card o ticket | Qué la retiene |
|---|---|
| `scheduled-payments-show-subscription-logos`, `new-record-suggests-previous-descriptions`, `insights-small-recurring-spending-card` | Visto bueno de diseño de Jürgen (§2.6) |
| `onboarding-sigue-los-estilos-del-resto-de-la-app`, `siri-free-users-on-device-model-awaits-decision`, `own-telemetry-panel-by-sections` | Decisiones de Jürgen que cada ticket lista |
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada`, `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Despliegue de producción de Dan (gateway y conector); el segundo pide además dos equipos |
| `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover`, tokens de IA por función (`tablero-no-se-guarda-cuantos-tokens-gasta-cada-f-3z6j`) | Medición con datos de producción; no es una prueba de la app |
| Goldens del gateway (`tablero-los-goldens-del-gateway-hacen-en-serie-l-j93f`), conector MCP en producción (`tablero-endurecer-el-conector-mcp-en-produccion-pv2l`) | Despliegue o credenciales de Dan |
| Mezcla de los reels (`tablero-mezcla-con-voz-de-los-reels-ig-semana-3-vfsf`), Yala web en producción (`tablero-yala-web-probar-a-entrar-en-produccion-c-yzxs`) | Marketing y web de la 2.4; sin prueba posible en la app |
