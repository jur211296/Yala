# Barrido de la 2.3 en el iPhone 14 antes de la build 15 — 1-dic-2026

Mini, sesión semi (12:52–13:45 de Lima). iPhone 14 de pruebas (iOS 27.2.1) por Device MCP con **Yala Dev compilada de
`origin/2.3`** (merge del pulido de pruebas en tanda, 1-dic 12:37) contra staging. Simulador iPhone 17 Pro solo para la
suite unitaria.

**Sobre qué código.** La build 14 salió del commit de su subida (1-dic 04:38). Desde entonces entraron 8 PR; con código
de la app, tres: activar la parte personal desde solo Grupos con la conversación de la bienvenida, los gastos de ejemplo
de la IA en el idioma de la app y el pt-PT sin giros de Brasil. Seguían abiertos, y no se esperaron: el arreglo del
cierre al borrar la cuenta en la nube, los rojos de UI de la nocturna del 1-dic, el pulido del 1-dic y la retirada del
onboarding de pasos viejo (2.4).

## Resultado

| Qué | Dónde | Resultado |
|---|---|---|
| Sugerencias de descripción en Nuevo registro («de» → Despensa · Delivery comida · Delivery app; el toque deja el texto exacto y propone categoría y cuenta) | iPhone 14, claro y oscuro | Pasa · queda en qa por visto bueno de diseño |
| Logos de suscripción (Netflix automático; logos en lista, línea de tiempo y calendario) | iPhone 14, claro y oscuro | Pasa · queda en qa por visto bueno de diseño |
| Logo propio: pellizco en «Ajustar foto» (0 → 0,33 → 0,13 → acercar; vista previa sin saltos; «Usar» guarda el recorte) | iPhone 14 | **Pasa** → done |
| Dividir una boleta sin Pro: entrada en Compartido sin grupos, «Personalizado», frase, propina en % e importe | iPhone 14, boleta real, staging | Pasa |
| «el ceviche para el negro» / «Negro paga el ceviche» → ceviche a Nero | iPhone 14, staging | **Pasa** → done |
| «propina a partes iguales» en la frase → «A partes iguales» | iPhone 14, staging | **Pasa** → done |
| Tocar fuera cierra el teclado (nombres, frase, hoja de propina) | iPhone 14 | **Pasa** → done (total y resultado: XCUITest en verde) |
| **Reparto de las líneas «Entre todos»** | iPhone 14, staging | **FALLA** (hallazgo H2): todo a quien nombra la frase |
| Compartido gratis: Nuevo gasto, Voz, Foto, Yala IA y Dividir sin candado | iPhone 14 | Pasa |
| Yala IA: «25 almuerzo yape» → Yape; «cafe 8 con yape y taxi 15 en efectivo» → dos borradores, cada uno con su medio | iPhone 14, staging, claro y oscuro | Pasa · queda en qa por visto bueno de diseño |
| Usuario que vuelve: cerrar sesión de iCloud privado → Google a una cuenta de la nube existente → Panel sin Primeros pasos | iPhone 14 | Pasa |
| Eliminar cuenta en la nube: Ajustes › Tu cuenta de Yala › Eliminar → confirmaciones → «Tu cuenta se ha eliminado» → al volver, «Vamos a crear tu cuenta» | iPhone 14, staging, dos veces | **Pasa** → done (sin cierre de la app) |
| Usuario nuevo: cuenta en la nube → tres preguntas → Panel con Primeros pasos «1 de 7» → paso 1 | iPhone 14 | Pasa |
| Primeros pasos al volver a entrar: «2 de 7» → cerrar sesión → entrar → Panel **sin** el mazo | iPhone 14 | **Pasa** → done |
| Grupos › «Solo crear mi cuenta» con Google | iPhone 14, staging | **FALLA** (hallazgo H5): gira sin fin, 2 de 2 |
| Activar la parte personal desde solo Grupos (nube) | iPhone 14 | **No se pudo**: H5 impide llegar a solo Grupos |
| Activar la parte personal desde solo Grupos (conversación, iCloud) | Simulador, `ActivarParteConversacionUITests` | 2/2 verde (55 s) |
| Temas: elegir «Sistema» con Ajustes abierta y el iPhone en claro | iPhone 14 | **FALLA** (hallazgo H1) |
| Unitaria entera (`YalaTests`) | Simulador, iPhone 17 Pro | **17.261 pruebas en 2.138 suites, 0 en rojo** (12,5 min) |
| Interfaz entera | Nocturna del 1-dic en CI | Rojos explicados en el PR abierto de la nocturna: todos de las pruebas, ninguno de la app |

Lo que no se repitió a mano porque ya lo cubre una prueba en verde o el barrido de anoche (y no cambió desde la build 14):
registrar a mano, voz y foto, presupuestos, Panel y Estadísticas, correo automático (28/28 de flujos críticos en el
simulador y el iPhone 14 el 1-dic de madrugada).

Tiempo en el iPhone 14: ~35 min. Interfaz en el simulador: 1 min (una clase).

## Hallazgos (cards de 2.3, cierre autónomo)

| # | Qué | Prioridad | Contra la 2.2 publicada |
|---|---|---|---|
| H2 | **Dividir una boleta: las líneas «Entre todos» se cargan solo a quien la frase nombra**, aun diciendo «el resto entre todos». Nero paga S/ 192.50 de S/ 192.50; Yo y Ana S/ 0. Causa medida en el código: `ReceiptSplitLogic.diners`. Elegir «Entre todos» a mano no lo arregla. | alta | Nuevo de 2.3. El bot encoló su arreglo; la build 15 depende de él |
| H5 | **Grupos › «Solo crear mi cuenta» con Google se queda en «Conecta tu cuenta» girando sin fin** (2 de 2, más de 2 min). Por la puerta principal, la misma cuenta entra en segundos. | alta | Sin medir (sería producción). El bot encoló su arreglo; la build 15 depende de él |
| H1 | Temas: al elegir «Sistema» con el iPhone en claro, Ajustes queda con el texto en blanco hasta cerrarla. Lo deja pasar el arreglo del 19-nov. | media | La 2.2 tenía el fallo general de repintado |
| H3 | Dividir una boleta: la propina que pide la persona dispara «el recibo dice S/ 175 y las líneas suman S/ 192.50». | baja | Nuevo de 2.3 |

## Encontrado sin card

- **Yala IA «no está disponible» con el primer mensaje** tras la presentación y el consentimiento; «Reintentar» lo
  arregló y no volvió a pasar. Una sola vez: `evidencia/H4-yala-ia-no-disponible.png`.
- **Una cuenta de la nube de staging sin categorías** («Crear categorías: aún no tienes ninguna») al volver a entrar.
  Era una cuenta vieja de QA; la cuenta creada hoy sí las trae.
- **Avisos del iPhone de Jürgen** (calendario, Grok Bot, Slack) se ponen encima de la franja superior y se llevan el
  toque: dos veces abrió otra app. No se escribió nada en ellas.

## Destino de las cards de 2.3 en «in qa»

| Card | Destino | Motivo y evidencia |
|---|---|---|
| `tablero-bug-en-ajustes-tu-cuenta-no-aparece-elim-ev4e` | **done** | Flujo completo en el iPhone 14, dos veces · `10-*.png` |
| `tablero-primeros-pasos-vuelve-a-empezar-al-volve-ipcg` | **done** | Reentrada sin mazo · `11-*.png` |
| `tablero-logo-propio-probar-el-pellizco-con-dos-d-9jvl` | **done** | Pellizco real de Device MCP · `03-*.png` |
| `tablero-dividir-una-boleta-si-el-dictado-transcr-5g9n` | **done** | «Negro» → Nero, dos frases · `05-negro-asignado-a-nero-oscuro.png` |
| `tablero-dividir-una-boleta-propina-a-partes-igua-4gij` | **done** | Contra staging · `05-propina-*.png`, `06-*.png` |
| `tablero-dividir-una-boleta-tocar-fuera-del-campo-mmi6` | **done** | iPhone 14 + `DividirBoletaQAGuiado23UITests` · `04-*.png` |
| `tablero-dividir-una-boleta-mas-clara-personaliza-qda1` | qa | Falla el reparto (H2), espera su arreglo |
| `tablero-logos-de-suscripcion-en-pagos-planificad-9nn7` | qa | Visto bueno de diseño de Jürgen (orden del bot) · `02-*.png` |
| `tablero-nuevo-registro-sugerencias-de-descripcio-y6du` | qa | Visto bueno de diseño de Jürgen (orden del bot) · `01-*.png` |
| `tablero-yala-ia-detectar-medio-de-pago-yape-plin-v466` | qa | Visto bueno de diseño de Jürgen (orden del bot) · `08-*.png` |
| `tablero-gateway-en-produccion-d1-db-is-overloade-o1yy` | qa | Despliegue de Dan y Sentry; no es prueba de la app |
| `tablero-los-goldens-del-gateway-hacen-en-serie-l-j93f` | qa | Credenciales de staging; no es prueba de la app |
| `tablero-no-se-guarda-cuantos-tokens-gasta-cada-f-3z6j` | qa | Despliegue y una semana de datos |
| `tablero-endurecer-el-conector-mcp-en-produccion-pv2l` | qa | Sin prueba posible (no se toca, por encargo) |
| `tablero-telemetria-propia-en-cloudflare-y-dashbo-dyhx` | qa | Sin prueba posible (no se toca, por encargo) |
| `tablero-mezcla-con-voz-de-los-reels-ig-semana-3-vfsf` | qa | Sin prueba posible (no se toca, por encargo) |
| `tablero-yala-web-probar-a-entrar-en-produccion-c-yzxs` | qa | Sin prueba posible (no se toca, por encargo) |

Los ficheros de `tickets/qa/` quedan fuera del `toca:` de este encargo: no se movieron. Qué retiene a cada uno:

| Ticket | Qué lo retiene |
|---|---|
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada` | Despliegue de producción de Dan |
| `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Dos equipos y despliegue del gateway |
| `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover` | Medición en la flota; no se mide en un teléfono |
| `insights-small-recurring-spending-card` | Visto bueno de Jürgen (gastos hormiga) |
| `new-record-suggests-previous-descriptions` | Visto bueno de Jürgen (misma card de sugerencias, probada hoy) |
| `onboarding-sigue-los-estilos-del-resto-de-la-app` | Cuatro decisiones de Jürgen |
| `own-telemetry-panel-by-sections` | Decisión de Jürgen sobre la telemetría |
| `scheduled-payments-show-subscription-logos` | Visto bueno de Jürgen (misma card de logos, probada hoy) |
| `siri-free-users-on-device-model-awaits-decision` | Decisión de Jürgen sobre el modelo del dispositivo |

## Evidencia

`~/Claude/entregas/2026-12-01-barrido-qa-2-3-iphone-14-antes-build-15/evidencia/` (capturas del iPhone 14 a 1170×2532).
