Yala
# Gateway: el permiso de cierre de la tarjeta del correo acepta solo la sesión

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-643
release: no
toca: gateway/src/mail/liveactivityCorreo/rutas.ts, gateway/test/liveactivity-correo-solo-sesion/, tickets/done/liveactivity-gateway-permiso-cierre-solo-sesion.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **decisión 6C, primera parte (A), servidor**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

Hallazgo principal de la auditoría: en producción 0 de 12 tarjetas del correo tenían su permiso de cierre. Causa probable: con el iPhone bloqueado Yala no puede leer su llave de App Attest y producción lo exige (`requireUserAndAttest`). La decisión 6C aprobada empieza por aceptar solo la sesión de la cuenta, con límite por cuenta. P5 ya hace que la app guarde y reintente el permiso que no pudo mandar.

## Qué se pide

1. En `POST /mail/liveactivity/actividad-token` (`handleActividadToken`), autentica solo con la sesión de la cuenta (el JWT de usuario, como hace `requireUser` en `gateway/src/sync/account.ts`), sin exigir el sello de App Attest, y aplica un límite por cuenta (el cubo de cuenta `accountQuotaBucket(sub)` que ya usa `requireUser`).
2. El `user_id` sigue saliendo del JWT: un `draftId` de otra cuenta no encuentra nada. Sin JWT válido sigue siendo 401.
3. Si llega el sello de App Attest, se acepta igual; no cambies cómo se verifica.
4. Pasado el límite por cuenta, responde 429 como las demás rutas.
5. Deja escrito en el comentario de la ruta el riesgo aceptado por Jürgen: alguien con la sesión robada podría cerrar las tarjetas de esa cuenta.
6. Tests del gateway en la carpeta propia `gateway/test/liveactivity-correo-solo-sesion/`: con sesión y sin attest se registra el token; sin sesión, 401; token de otra cuenta, nada; límite por cuenta superado, 429.
7. Nota de cierre en `tickets/done/liveactivity-gateway-permiso-cierre-solo-sesion.md`, que diga que el despliegue a producción queda aparte, después del merge.

## Qué NO hay que tocar

- Las rutas `inicio-token`, `usada` y `applepay-pendiente` (van en otra pieza) y cualquier otra ruta con App Attest.
- `ENFORCE` y la verificación de App Attest.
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

- Con `ENFORCE = enforce`, `actividad-token` acepta una petición con sesión válida y sin sello de App Attest, y registra el permiso de cierre.
- Sin sesión válida responde 401; pasado el límite por cuenta, 429.
- Las demás rutas siguen exigiendo lo mismo que hoy. Tests del gateway en verde. Nada desplegado.
