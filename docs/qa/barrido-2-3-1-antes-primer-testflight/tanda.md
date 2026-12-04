# Para probar tú antes del primer TestFlight de 2.3.1

**Nada en el iPhone.** Lo nuevo de 2.3.1 y el recorrido de los flujos críticos pasaron en el iPhone 14
(`lista.md`). Ningún punto pendiente es a la vez grave y algo que solo tú puedas probar.

Resumen: 18 puntos revisados, 1 card a done, 10 pruebas en el iPhone 14 (más 7 flujos críticos), 2 hallazgos nuevos
de gravedad baja, 1 pregunta de visto bueno y nada para el teléfono. Tiempo en el iPhone: ~35 min.

## Bloqueantes del primer TestFlight

| Qué | De quién | Por qué bloquea |
|---|---|---|
| Desplegar en iCloud Production el campo de Compartido; después `qa/cloud/g39_01-remote.sh` y el Worker v12 (`zulr`) | Jürgen | `scripts/asc-preflight.sh` frena la subida mientras `PersonalCloudKitSchemaParityTests.pendingProductionDeploy` no esté vacío |
| Pasar `MARKETING_VERSION` de 2.3 a 2.3.1 | El encargo de subida | Hoy la build dice «Versión 2.3 (Build 16)», que ya es la publicada |

## Tus pasos para el despliegue de Compartido (sin teléfono, ~15 min)

1. iCloud Console › contenedor de Yala › Production: importa `yala-development.ckdb` y pulsa «Deploy Schema Changes».
   Solo debe aparecer «Add field CD_subcategoryFromGroupID». Repite en el contenedor `.dev`.
2. En la Mac: `bash qa/cloud/g39_01-remote.sh staging apply` y después `production apply`.
3. En `gateway/`: `npm run deploy:staging` y `npm run deploy:production`.

Guía completa en el cuerpo del PR #1311.

## Pregunta de visto bueno (por Frank, sin teléfono)

| Card o ticket | Qué se pregunta |
|---|---|
| `2026-12-02-fluidez-panel-y-scroll` y la card del esqueleto (`vdjy`) | Con tus datos, ¿el Panel sale del esqueleto rápido y ya no notas el «saltito» al desplazarte por el Panel, Registros y Resumen? Con una cuenta chica: Panel en ~1,5 s y Resumen sin congelarse. El scroll no se puede juzgar con 4 registros |

Las preguntas de visto bueno de los barridos de 2.3 siguen igual y no cambiaron:
`scheduled-payments-show-subscription-logos`, `new-record-suggests-previous-descriptions`,
`insights-small-recurring-spending-card`.

## Lo que pasó a done

| Card o ticket | Motivo | Evidencia |
|---|---|---|
| Solo gastos · Lote D (`y3k8`) y `2026-12-03-solo-gastos-lote-d-fuera-de-pantalla` | Widget Saldo, Exportar y Yala IA probados en el iPhone 14. Lo que no cumple pasó a la card nueva `b8ca` | `capturas/03-*`, `04-*`, `06-*`, `07-*` |

El fichero `tickets/qa/2026-12-03-solo-gastos-lote-d-fuera-de-pantalla.md` queda fuera del `toca:` de este encargo. Lo
mueve a `done/` la sesión siguiente que toque `tickets/`, con la línea «Cerrado en el barrido de QA 2026-12-04: probado
en el iPhone 14 (widget, Exportar, Yala IA); lo pendiente pasó a la card «Yala IA con Solo gastos»».

## Lo que se queda y por qué

| Card o ticket | Qué la retiene |
|---|---|
| Compartido (`zulr`) | El despliegue del esquema, la migración y el Worker, que son tuyos. La app ya pasó en el iPhone 14 |
| Lote L17 Legal (`iv7h`) | El PR #1300 sigue abierto; su prueba de Apple Pay va en ese PR |
| `2026-12-02-fluidez-panel-y-scroll` | Visto bueno de tu percepción con tus datos (§2.6): los pasos 1, 3 y 4 pasaron en el iPhone 14 |
| `scheduled-payments-show-subscription-logos`, `new-record-suggests-previous-descriptions`, `insights-small-recurring-spending-card` | Visto bueno de diseño (§2.6), igual que en la build 16 |
| `onboarding-sigue-los-estilos-del-resto-de-la-app`, `siri-free-users-on-device-model-awaits-decision`, `own-telemetry-panel-by-sections` | Decisiones tuyas que cada ticket lista |
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada`, `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Despliegue de producción de Dan; el segundo pide además dos equipos |
| `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover`, tokens de IA por función (`3z6j`) | Medición con datos de producción; no es una prueba de la app |
| Goldens del gateway (`j93f`), conector MCP en producción (`pv2l`) | Despliegue o credenciales de Dan |
| Mezcla de los reels (`vfsf`), Yala web en producción (`yzxs`) | Marketing y web de la 2.4; no se prueban en la app |
