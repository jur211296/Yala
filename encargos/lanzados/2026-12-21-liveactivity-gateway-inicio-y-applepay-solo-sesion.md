Yala
# Gateway: permiso de inicio y registro de Apple Pay aceptan solo la sesión

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-644
release: no
toca: gateway/src/mail/liveactivityCorreo/rutas.ts, gateway/src/mail/applepay-pendiente.ts, gateway/test/liveactivity-inicio-applepay-solo-sesion/, tickets/done/liveactivity-gateway-inicio-y-applepay-solo-sesion.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **decisión 6C, primera parte (A), servidor**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

La decisión 6C aprobada, primera parte: «las dos rutas de permisos de tarjeta y el registro de Apple Pay aceptan solo tu sesión, con límite por cuenta». Con el iPhone bloqueado el registro de Apple Pay tampoco llega al servidor, y por eso el correo abre otra tarjeta. Otra pieza hace lo mismo con `actividad-token`; si todavía no está en 2.4 cuando abras tu PR, no la esperes.

## Qué se pide

1. En `POST /mail/liveactivity/inicio-token` (`handleInicioToken`) y en `POST /mail/applepay-pendiente` (`handleApplePayPendiente`), autentica solo con la sesión de la cuenta (el JWT de usuario, como `requireUser` en `gateway/src/sync/account.ts`), sin exigir el sello de App Attest, con límite por cuenta (`accountQuotaBucket(sub)`).
2. El `user_id` sigue saliendo del JWT. Sin JWT válido, 401. Si llega el sello, se acepta igual.
3. `POST /mail/liveactivity/usada` sigue como hoy: se llama con Yala abierta.
4. Deja escrito en los comentarios el riesgo aceptado por Jürgen: alguien con la sesión robada podría registrar pagos falsos para callar avisos.
5. Tests del gateway en `gateway/test/liveactivity-inicio-applepay-solo-sesion/`: cada ruta con sesión y sin attest funciona; sin sesión, 401; límite por cuenta, 429; `usada` no cambia.
6. Nota de cierre en `tickets/done/liveactivity-gateway-inicio-y-applepay-solo-sesion.md`, que diga que el despliegue a producción queda aparte, después del merge.

## Qué NO hay que tocar

- `actividad-token` (otra pieza), `usada` y cualquier otra ruta con App Attest.
- `ENFORCE`, la verificación de App Attest y la lógica de emparejar pagos.
- Sin migraciones D1. La app.
- Solo se escriben los archivos de `toca:` (y los índices generados que el cierre exige).
- **No desplegar** el Gateway ni tocar Cloudflare, Supabase, APNs o CloudKit Producción, ni aplicar migraciones en producción.

## Reglas de trabajo

- Commits y PR **sin firma de IA** (nada de «Generated with…» ni coautorías de herramientas).
- Arranca sobre la rama base `2.4`. Deja el PR en **auto-merge apenas queda abierto, con el CI en marcha**, sin esperar al CI ni al merge de otro PR; si hace falta ponerte al día, **haz un único rebase sobre origin/2.4** antes de abrir el PR. Otras piezas de esta auditoría están encoladas y pueden tocar archivos cercanos: no esperes su PR; rebasa una vez sobre origin/2.4 antes de abrir el tuyo.
- Tienes permiso explícito para usar un **segundo simulador** o el **iPhone 14 de QA** por DeviceMCP si hace falta validar (tope: 2 simuladores en la Max, 1 en la Mini).
- Con pruebas de la app: compila una vez con `xcodebuild build-for-testing` y corre las pruebas filtradas con `test-without-building`; la suite completa, una sola vez antes del PR.
- **Prohibido desplegar** a producción desde la sesión. Esta pieza toca `gateway/`: el despliegue del Gateway a producción queda aparte, después del merge, y no lo hace esta sesión.
- Cierra con `/cerrar-total`.

## Cómo se sabe que está bien

- Con `ENFORCE = enforce`, `inicio-token` y `applepay-pendiente` aceptan sesión válida sin sello de App Attest.
- Sin sesión válida, 401; pasado el límite por cuenta, 429. `usada` sigue igual.
- Tests del gateway en verde. Nada desplegado.

## Paso 0 — decisiones (resueltas en semi, sin consultar: menores y reversibles)

1. **Guard**: `requireUser` (el de `sync/account.ts`), igual que hizo la pieza de `actividad-token` (YAL-643). Ya trae JWT, 401 con los códigos de siempre y el cubo `accountQuotaBucket(sub)`. No se escribe otra guard.
2. **Riesgo aceptado**: en la cabecera de cada fichero, con el caso concreto (sesión robada → pagos falsos que callan avisos; en `inicio-token`, cambiar con qué teléfono y plantilla se abren las tarjetas).
3. **Tests viejos fuera del `toca:` que el cambio rompe**: se adaptan en lo mínimo, solo lo que rompe. `applepay-pendiente.test.ts` y `liveactivity-push.test.ts` fingían solo `requireUserAndAttest`: se les añade el mismo fingido para `requireUser`. `liveactivity-correo-solo-sesion/actividad-token.test.ts` afirmaba que `inicio-token` exige App Attest: se queda solo con `usada`.
4. **Regla `.claude/rules/gateway-attest.md`**: la fila de guards pasa `inicio-token` y `applepay-pendiente` a `requireUser`. Fuera del `toca:`, pero dejarla vieja sería una incoherencia visible en la regla que lee la próxima sesión.
5. **Gate**: diff solo de `gateway/` → corre la suite de vitest del gateway y `tsc`; nada de la app ni simulador.
