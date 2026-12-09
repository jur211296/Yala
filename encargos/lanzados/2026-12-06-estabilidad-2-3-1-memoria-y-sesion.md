Yala
# Estabilidad 2.3.1: cierre por memoria en el Panel, sesión cerrada tras cierre forzado y pago de lunes y jueves mal marcado
---
toca: Yala/App/Views/Panel/, Yala/App/ViewModels/PanelViewModel.swift, Yala/Services/CloudSync/CloudAuthService.swift, Yala/Services/CloudSync/Groups/GroupsSyncClient.swift, Yala/Services/CloudSync/CloudMigrationController.swift, Yala/App/Services/ScheduledPaymentDraftService.swift, YalaTests/Estabilidad231/, docs/qa/estabilidad-2-3-1/, tickets/backlog/2026-12-05-sesion-cerrada-tras-cerrar-a-la-fuerza.md, tickets/done/2026-12-05-sesion-cerrada-tras-cerrar-a-la-fuerza.md, tickets/backlog/2026-12-05-pago-de-varios-dias-ventana-del-arranque-toma-el-registro-de-otro-dia.md, tickets/done/2026-12-05-pago-de-varios-dias-ventana-del-arranque-toma-el-registro-de-otro-dia.md, tickets/backlog/2026-12-06-cierre-por-memoria-panel-build-2.md, tickets/done/2026-12-06-cierre-por-memoria-panel-build-2.md
esfuerzo: high
cierre: cierra-sola
card: tablero-yala-se-cierra-por-exceso-de-memoria
---

OK de Jürgen (6-dic 08:29 Lima): lote de estabilidad, solo en la Max. Tres arreglos en un PR. Cards: «Yala se cierra por exceso de memoria (WatchdogTermination) · YALA-IOS-B», «Investigar: tras cerrar la app a la fuerza volvió con la sesión cerrada (una vez)» y «Un pago de varios días (lunes y jueves) sale como pagado si el del lunes se registró otro día». Muévelas tú al cerrar.

## 1. Cierre por memoria en el Panel (Sentry YALA-IOS-B y YALA-IOS-1G)
A las 2:29 Lima del 6-dic, con TestFlight 2.3.1 (2), iOS cerró Yala en el Panel del iPhone 14 durante la verificación de los tirones (Instruments abierto, «todos los procesos»). Siete minutos antes Sentry registró por primera vez un aviso de memoria baja en esa pantalla. Yala usaba poco, pero al teléfono casi no le quedaba memoria libre. Primero confirma la causa con Sentry ( o el conector), el cierre de la verificación () y una medición propia sin Instruments en todos los procesos. Si es de Yala, arréglalo y prueba que el pico baja. Si es la carga de la medición, déjalo documentado con evidencia y no cambies código.

## 2. Sesión cerrada tras cerrar la app a la fuerza
Ticket `tickets/backlog/2026-12-05-sesion-cerrada-tras-cerrar-a-la-fuerza.md`, con lo leído del código y las hipótesis. La más probable es que dos renovaciones a la vez manden el mismo token y el servidor rechace el segundo, lo que borra la sesión. Pon una sola renovación en vuelo a la vez (las demás esperan su resultado) y que el rastro de cierre diga quién lo pidió. Pruébalo con tests del contrato de renovación.

## 3. Pago de lunes y jueves marcado como pagado sin estarlo
Ticket `tickets/backlog/2026-12-05-pago-de-varios-dias-ventana-del-arranque-toma-el-registro-de-otro-dia.md` (`ScheduledPaymentDraftService.processDuePayments`, `handleDraftApproved`). Si el pago del lunes se registró un miércoles o un viernes, el arranque del jueves lo da por pagado. Arréglalo con las dos pruebas que pide el ticket.

## Reglas de siempre
- Pruebas: primero simulador y Yala Dev. Tienes permiso para un segundo simulador (tope 2 en la Max) o el iPhone 14 de QA por DeviceMCP. En el iPhone 14 está la cuenta real de Google de Jürgen con TestFlight: no modifiques datos existentes; si creas algo, que se llame `PRUEBA-…`, bórralo al final y lístalo en el cierre. Nunca crees nada en Compartido ni en grupos, nunca cierres sesión, no fuerces restauraciones ni desinstales o reinstales TestFlight. El teléfono personal de Jürgen no se usa.
- Commits y PR sin firma de IA. Si encuentras un ticket nuevo, créale o enlázale su card.
- No te saltes pasos ni inventes accesos, credenciales ni decisiones de seguridad: si falta algo así, `BLOQUEANTE:`. Lo menor y reversible lo decides tú y lo anotas.
- Si el cambio se ve, guarda `capturas/antes.png` y `capturas/despues.png` en el worktree y lístalas en el cierre.
- Al terminar: PR a `2.3.1` en auto-merge y cierra apenas el CI esté en marcha, sin esperar el verde. Si queda rojo, lo recoge el destrabe nocturno.
- Entrega: artifact visual de Claude (no Markdown ni PDF) con lo arreglado y lo medido, en lenguaje de usuario.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0 — decisiones

> Resueltas en autónomo (modo semi, ninguna es de producto ni de acceso): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Pago de varios días: ¿marca en el registro o descarte en la ventana?** → Descarte en la ventana, sin campo nuevo.
Por qué: apuntar la ocurrencia en `TransactionItem` es un campo nuevo del modelo (migración SwiftData y sincronización) fuera del `toca:`. Se deduce: si la ocurrencia anterior quedó pagada (fecha de pago ≥ ella y no saltada), su registro es el primero enlazado desde su víspera, y ese no cuenta para la siguiente. Alternativa descartada: «el más cercano» (el propio ticket la descarta).

**D2 · ¿A qué pagos se aplica?** → Solo semanales de varios días.
Por qué: es donde las ventanas de ±1 día de dos ocurrencias se cruzan de forma habitual; tocar diario, mensual o semanal de un día cambiaría casos que hoy no fallan. Alternativa descartada: regla general para todos los tipos.

**D3 · ¿El camino de aprobar también?** → Sí, sale gratis: `recordPaidOccurrence` usa la misma `hasLinkedTransaction`. Asociar («Ya lo pagué») mira el mismo día, no la ventana, y no cambia.

**D4 · Renovación de sesión: ¿cola única dónde?** → En `CloudAuthService.forceRefreshAccessToken()`: una tarea compartida; quien llega con una renovación en vuelo espera su resultado. No se toca `accessToken()` (lo auto-refresca el SDK).
Por qué: es el único sitio que canjea el refresh token a mano y lo llaman Grupos y la migración. Alternativa descartada: cola en cada llamador.

**D5 · Rastro de cierre: ¿cómo dice quién lo pidió?** → `signOut` recibe un motivo con valor por defecto `"user"`; el chequeo de la credencial de Apple, el aviso de revocación y la migración pasan el suyo. Los llamadores fuera del `toca:` quedan en `"user"`.
Por qué: arregla el rastro sin tocar ficheros ajenos al lote. Y `forceRefreshAccessToken` deja rastro del fallo con el tipo de error y si la sesión sigue renovable.

**D6 · Cierre por memoria: ¿se cambia código?** → Solo si la medición propia (sin Instruments) muestra un pico de Yala en el Panel. Si el cierre es la carga de Instruments, se documenta con evidencia y no se toca código (lo dice el encargo).
