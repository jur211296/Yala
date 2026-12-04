# Barrido profundo de la 2.3 antes de la build 14 — 1-dic-2026

Último barrido antes de producción. Mini, sesión nocturna (00:20–02:00 de Lima). Simulador iPhone 17 Pro con iOS 27.2 y
el iPhone 14 de pruebas (iOS 27.2.1) por Device MCP.

**Sobre qué código.** La build 13 se archivó en el commit de su subida (30-nov 14:46). Después entraron en `2.3` el
pulido (texto grande, contraste, aviso con otra moneda), las pruebas estables y rápidas, el QA guiado de la build 13 y la
ficha de la App Store (solo textos). Los cuatro lotes de la noche seguían abiertos en auto-merge: Primeros pasos, Dividir
una boleta, activar la parte personal y el cursor del monto con el logo propio. Se probó sobre una **integración local de
`origin/2.3` con esos cuatro PR**, que se mezclan sin conflicto: es lo que lleva la build 14 si entran.

## Resultado

| Qué | Dónde | Resultado |
|---|---|---|
| **Lo nuevo de la noche**: 10 clases de interfaz (activación con la bienvenida, cursor del monto, Dividir una boleta sin grupos y teclado, selector de la activación, logo propio, aviso con notificaciones negadas, recibo de ejemplo y franjas de cortesía, pulido con texto al máximo y tema claro, entradas desde Estadísticas, modo de uso) | Simulador, integración | **29/29 verde** (15 min) |
| **Flujos críticos**: alta por iCloud con las tres preguntas, cuenta nueva con consentimiento, paso 7 con «Tu correo», oferta final sin Pro, registrar a mano, voz, foto, presupuestos, pagos planificados, Panel, Estadísticas, Compartido y Dividir una boleta gratis, correo del banco sin Pro, cerrar sesión | Simulador, integración | **28/28 verde** (17 min) |
| **Usuario que vuelve, de punta a punta**: Yala Dev limpia → iCloud privado → «Traer mis datos» (iCloud real) → conversación → Panel | iPhone 14 | Pasa. Hallazgo menor: el saludo dice el nombre y la conversación lo vuelve a pedir (card) |
| Registrar a mano con el teclado real: 1·0·4·9·5·0·0 → «1,049,500»; borrar y decimales → «1,049.5» | iPhone 14 | Pasa. Hallazgo menor: el botón dice «Guardar S/ 1049.50», sin coma (card) |
| Primeros pasos: franja «Prueba de cortesía» de la voz entera (el bug era del iPhone 14) | iPhone 14 | **Arreglado** |
| Primeros pasos: «Usar el recibo de ejemplo» con el consentimiento ya dado, y la foto leída y guardada | iPhone 14 | **Arreglado** (S/ 251.81, Restaurantes) |
| Borrar los registros de práctica | iPhone 14 | Pasa: el saldo vuelve a 0 |
| Primer presupuesto; notificaciones negadas en el sistema y pedir el aviso otra vez → «Activa las notificaciones» con «Ir a Configuración», y al cancelar sigue | iPhone 14 | **Arreglado** |
| Compartido sin grupos en una cuenta gratis → la entrada de Dividir abre sin Pro | iPhone 14 | **Arreglado** (en español de España dice «Dividir un ticket», a propósito) |
| Cerrar sesión (iCloud privado) → reabrir → entrar → «Traer mis datos» con el presupuesto creado antes | iPhone 14 | Pasa: el presupuesto subió a iCloud y volvió; entra directo al Panel **sin** Primeros pasos |
| Por código: ningún candado Pro en Compartido, grupos ni Dividir una boleta (solo el cupo diario de recibos) | código | Cumple |
| Gateway de producción | `/config` | Ya habla Grupos v4, como staging: crear e invitar personas funciona en TestFlight |
| Unitaria entera (`YalaTests`) sobre la integración | Simulador | Ver el ticket: los rojos son de rutas del entorno, no de la app |
| Interfaz entera (373 clases) | CI sobre `2.3` tras el pulido | Ver el ticket |

Tiempo de interfaz: 32 min de XCUITest + ~25 min en el iPhone 14.

## Hallazgos (cards de 2.3, prioridad baja, cierre autónomo)

1. **Nuevo registro: «Guardar S/ 1049.50» sin coma de miles** mientras el campo dice 1,049.50. El campo agrupa siempre; el
   botón usa el formato del español, que no agrupa 4 cifras. Entró en 2.3 (no publicado).
2. **Selector de categoría: «Supermerca-dos y tiendas»** se parte con guion a tamaño normal en el iPhone 14.
3. **Traer mis datos con el perfil a medias:** «¡Hola Smoke!» y luego «¿Cómo te llamo?». Pocos usuarios.

## Encontrado sin card

- **Los PR de Primeros pasos, Dividir una boleta y activar la parte personal tienen la unitaria en rojo en CI** por dos
  pruebas que dependen del día (`currentMonth_hasProgress` y `porTramos_daLasMismasCifrasQueDeUnaVez`): el 1 de diciembre
  caen en cualquier rama. Las arregla el PR del cursor del monto. Tras mergearlo, los otros tres necesitan actualizar su
  rama para que el CI recoja el arreglo (un «volver a correr» reutiliza el merge viejo).
- La hoja de cerrar sesión dice «tus grupos siguen en tu cuenta» sin grupos ni cuenta: ya tiene card (2.5).

## Destino de las cards de 2.3 en «in qa»

| Card | Destino | Motivo y evidencia |
|---|---|---|
| Correo automático (bienvenida) | **done** | Jürgen lo confirmó en TestFlight (producción) el 30-nov; el paso 7 con «Tu correo» pasa en `Bienvenida23FinalUITests` |
| Repartir un recibo con IA (foto o voz) | **done** | Voz y foto reales hechas por Jürgen el 30-nov; revisión del recibo de grupo y Dividir una boleta en verde |
| Dividir una boleta: tocar fuera cierra el teclado | qa → done al entrar su PR | `DividirBoletaQAGuiado23UITests` verde en la integración (su criterio) |
| Primeros pasos al volver a entrar a una cuenta de la nube | qa | Mismo mecanismo verificado en el iPhone con iCloud privado; la entrada con Apple a la nube pide el login real de Jürgen |
| Dividir una boleta más clara / «Negro» por «Nero» | qa | Dictado real con la build 14 (una sola prueba para las dos) |
| Propina a partes iguales | qa | Espera el despliegue del gateway (Dan) |
| Eliminar cuenta en la nube | qa | Borra una cuenta real: con una cuenta de prueba de Jürgen |
| Logo propio: pellizco con dos dedos | qa | 30 s en el iPhone; no grave (hay deslizador) |
| Logos de suscripción, sugerencias de descripción, medio de pago en Yala IA | qa | Visto bueno de Jürgen |
| Telemetría propia | qa | Decisión de Jürgen |
| Gateway «D1 overloaded», MCP en producción, tokens de IA, goldens del gateway | qa | Despliegue o credenciales de Dan |

## Informe visual

https://claude.ai/artifact/EwbfRkug85Dr3Rmr69njuu (público)

## Evidencia

`~/Claude/entregas/2026-12-01-barrido-qa-profundo-2-3-antes-build-14/evidencia/` (iPhone 14, `iphone14-*.png`) y
`…/evidencia/simulador/` (capturas de las pruebas).

## Todo lo que espera prueba, por identificador

Para el comprobador de tandas (`qa/scripts/guion-tanda-check.py`). Cards del tablero en «in qa»:

| Card | Destino |
|---|---|
| `tablero-dividir-una-boleta-tocar-fuera-del-campo-mmi6` | Verificada (criterio cumplido); pasa a done al entrar su PR |
| `tablero-primeros-pasos-vuelve-a-empezar-al-volve-ipcg` | Tanda de mañana, prueba 2 |
| `tablero-dividir-una-boleta-mas-clara-personaliza-qda1` | Tanda de mañana, prueba 1 |
| `tablero-dividir-una-boleta-si-el-dictado-transcr-5g9n` | Tanda de mañana, prueba 1 |
| `tablero-bug-en-ajustes-tu-cuenta-no-aparece-elim-ev4e` | Tanda de mañana, prueba 3 |
| `tablero-logo-propio-probar-el-pellizco-con-dos-d-9jvl` | Tanda de mañana, prueba 4 (opcional) |
| `tablero-dividir-una-boleta-propina-a-partes-igua-4gij` | Tras el despliegue del gateway (Dan) |
| `tablero-logos-de-suscripcion-en-pagos-planificad-9nn7` | Visto bueno de Jürgen |
| `tablero-nuevo-registro-sugerencias-de-descripcio-y6du` | Visto bueno de Jürgen |
| `tablero-yala-ia-detectar-medio-de-pago-yape-plin-v466` | Visto bueno de Jürgen |
| `tablero-telemetria-propia-en-cloudflare-y-dashbo-dyhx` | Decisión de Jürgen |
| `tablero-gateway-en-produccion-d1-db-is-overloade-o1yy` | Despliegue y Sentry (Dan) |
| `tablero-endurecer-el-conector-mcp-en-produccion-pv2l` | Despliegue (Dan) |
| `tablero-no-se-guarda-cuantos-tokens-gasta-cada-f-3z6j` | Despliegue (Dan) y una semana de datos |
| `tablero-los-goldens-del-gateway-hacen-en-serie-l-j93f` | Credenciales de staging (Dan) |
| `tablero-yala-web-probar-a-entrar-en-produccion-c-yzxs` | Versión 2.4, web: no es de este barrido |
| `tablero-mezcla-con-voz-de-los-reels-ig-semana-3-vfsf` | Marketing (Lola): no es de este barrido |

Tickets de `tickets/qa/` (fuera del `toca:` de este encargo: no se movieron). Pasaron y se pueden cerrar:
`2026-11-20-primeros-pasos-paso-7-implementacion`, `2026-11-22-conecta-tu-ia-diseno`,
`2026-11-28-notificacion-sin-duplicar-entre-fuentes`, `2026-11-29-notificaciones-que-se-limpian-solas`,
`ai-connector-drafts-in-the-inbox`, `claude-mcp-consent-with-apple-and-google`,
`onboarding-2-3-getting-started-complete-and-pro-trial`, `onboarding-2-3-single-provider-access`,
`reverse-on-the-iphone-left-the-local-store-empty` (los nueve, en el QA guiado de la build 13),
`onboarding-2-3-bank-email-step` (card del correo automático, cerrada hoy) y `group-expense-from-a-receipt-with-ai`
(card de repartir un recibo, cerrada hoy).

Siguen, con su card o su motivo: `new-record-suggests-previous-descriptions` y `scheduled-payments-show-subscription-logos`
(visto bueno), `own-telemetry-panel-by-sections` y `siri-free-users-on-device-model-awaits-decision` (decisión),
`insights-small-recurring-spending-card` (gastos hormiga, visto bueno), `onboarding-sigue-los-estilos-del-resto-de-la-app`
(cuatro decisiones de Jürgen), `2026-11-21-ia-ampliada-produccion-navegadores-publicada` (despliegue de Dan),
`2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` (dos equipos y despliegue del gateway) y
`cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover` (medición en la flota).
