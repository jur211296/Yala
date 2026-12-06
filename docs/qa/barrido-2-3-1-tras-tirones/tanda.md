# Para probar tú antes de la subida final de 2.3.1

<!-- guion-check:inicio -->
> ✅ **Nada fuera:** los 19 de `tickets/qa/` y las cards «in qa» del tablero salen en el guion · comprobado el 2026-12-05 con `qa/scripts/guion-tanda-check.py`.
<!-- guion-check:fin -->

**Nada en el iPhone.** Los arreglos de los tirones pasaron en el simulador y en el iPhone 14 (`lista.md`). Ningún punto
pendiente es a la vez grave y algo que solo tú puedas probar.

**La subida final puede seguir: sí, en cuanto despliegues lo de Compartido** (tabla de abajo). Ningún tirón rompió un
flujo. El único hallazgo nuevo es intermitente, tiene salida y no frena la subida.

Resumen:

- 11 cards «in qa» revisadas y 5 pasadas a done;
- 13 tickets de `tickets/qa/` revisados, ninguno pasa a done (quedan fuera del `toca:`);
- 14 pasos probados en el simulador, más 25 XCUITest en verde;
- 5 pruebas en el iPhone 14;
- 1 hallazgo nuevo de gravedad media;
- ninguna pregunta de visto bueno nueva y nada para el teléfono.

Tiempo total: ~1 h 30 min.

## Bloqueantes de la subida final

| Qué | De quién | Por qué bloquea |
|---|---|---|
| Desplegar el campo `CD_InboxDraft.CD_chosenGroupID` en iCloud Production (contenedores `yala` y `yala.dev`) | Jürgen | `scripts/asc-preflight.sh` frena la subida mientras `PersonalCloudKitSchemaParityTests.pendingProductionDeploy` tenga algo. Medido el 5-dic a las 22:23: el campo no está |
| `g40_01` en Supabase y el Worker v13 en los dos gateways | Jürgen | No frena el preflight, pero sin ellos el grupo de un borrador «Dejar para después» no viaja a la nube. Medido: `g40_01` no está en ninguno de los dos entornos, y los dos gateways siguen en v12 |

## Tus pasos para el despliegue (sin teléfono, ~15 min)

Los mismos de la card 8ump:

1. CloudKit Dashboard, contenedores `yala` y `yala.dev`: «Deploy Schema Changes» a Production. Solo debe aparecer
   `CD_InboxDraft.CD_chosenGroupID` (STRING).
2. En la Mac: `bash qa/cloud/g40_01-remote.sh staging apply` y después `production apply`.
3. `cd gateway && npm ci && npm run deploy:staging` y después `npm run deploy:production`.
4. `cktool export-schema` de los `.ckdb` y vaciar `pendingProductionDeploy`. Eso lo hace una sesión mía si me lo pides.

## Preguntas de visto bueno

Ninguna nueva. Siguen las de los barridos anteriores: `2026-12-02-fluidez-panel-y-scroll`,
`scheduled-payments-show-subscription-logos`, `new-record-suggests-previous-descriptions` e
`insights-small-recurring-spending-card`.

## Lo que pasó a done

| Card o ticket | Motivo | Evidencia |
|---|---|---|
| Tirones al navegar (`0a96`) | La serie de PR (#1334, #1339, #1341, #1345 y #1347) no rompió ningún flujo. Lo que la sostenía era una prueba de función, y pasó | `lista.md`, recorrido del simulador; tanda de flujos críticos 25 de 25 |
| Tirones · 1, cascada de recálculos (`qqe3`) | Las páginas ocultas se ponen al día al volver, y las cifras cuadran en todas las pantallas tras alta, edición, borrado, pago y aprobación | `capturas/sim-01` a `sim-14` |
| Tirones · 4, desplazar a 60 cps (`ru43`) | Los controles del contenido con relleno sólido (tono A, el que elegiste) funcionan en el Panel, Registros y Presupuestos | `capturas/sim-02`, `sim-04`, `sim-10` |
| «Crear mi primer grupo» sin relanzar (`raqp`) | Probado en el iPhone 14: «Nuevo grupo» se abre tras «Empezar» y no vuelve al relanzar | `capturas/i03-raqp-nuevo-grupo-sin-reabrir.jpg` |
| Yala IA con «Solo gastos» (`b8ca`) | §2 caso 4: los tests fijan los textos y la cifra de lo gastado. La redacción exacta del modelo no es un flujo grave | `YalaIAPresentacionSoloGastosTests`, `SoloGastosYalaIAContextTests` |

La fluidez con tu cuenta real en TestFlight la mide su propia sesión (`tirones-2-3-1-verificar-en-testflight`); este
barrido comprobó que nada se rompió.

## Lo que se queda y por qué

| Card o ticket | Qué la retiene |
|---|---|
| Bandeja «Dejar para después» con un grupo (`8ump`) | El despliegue de iCloud, Supabase y el Worker, que es tuyo (tabla de bloqueantes) |
| «Crear mi primer grupo» puede quedarse girando (`139i`) | Hallazgo nuevo de este barrido (H1): va al backlog de 2.3.1 para que lo arregle una sesión |
| `2026-12-04-tirones-registros-y-panel-2-3-1` | Lo cubre la sesión de verificación en TestFlight. El ticket queda fuera del `toca:` de este encargo; su card (`0a96`) ya está en done |
| `2026-12-02-fluidez-panel-y-scroll` | Visto bueno de tu percepción con tus datos (§2.6), como en el barrido del 4-dic |
| `2026-12-03-legal-y-privacidad-2-3-1` | Pide un pago real con Apple Pay: no se hace en el iPhone de pruebas |
| `2026-12-03-solo-gastos-lote-d-fuera-de-pantalla` | Ya se cerró en el barrido del 4-dic. Sigue en `tickets/qa/` porque ese movimiento quedó fuera del `toca:`. Lo mueve a `done/` la siguiente sesión que toque `tickets/` |
| `scheduled-payments-show-subscription-logos`, `new-record-suggests-previous-descriptions`, `insights-small-recurring-spending-card` | Visto bueno de diseño (§2.6) |
| `onboarding-sigue-los-estilos-del-resto-de-la-app`, `siri-free-users-on-device-model-awaits-decision`, `own-telemetry-panel-by-sections` | Decisiones tuyas que cada ticket lista |
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada`, `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Despliegue de producción de Dan; el segundo pide además dos equipos |
| `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover`, tokens de IA por función (`3z6j`) | Medición con datos de producción; no es una prueba de la app |
| Goldens del gateway (`j93f`), conector MCP en producción (`pv2l`) | Despliegue o credenciales de Dan, en la 2.4 |
| Mezcla de los reels (`vfsf`), Yala web en producción (`yzxs`) | Marketing y web de la 2.4; no se prueban en la app |
