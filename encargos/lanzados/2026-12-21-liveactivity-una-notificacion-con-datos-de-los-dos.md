Yala
# Una sola notificación por gasto, con los datos de Apple Pay y del correo

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-649
release: no
toca: gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/src/mail/notify.ts, Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift, YalaTests/LiveActivityNotificacionUnica/, gateway/test/liveactivity-notificacion-unica/, tickets/done/liveactivity-una-notificacion-con-datos-de-los-dos.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **decisión 3B**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

Decisión 3B aprobada: cuando hubo Apple Pay y correo, sale una sola notificación, con la cuenta, la categoría y el nombre limpio del correo. Sale desde un solo lugar (el servidor, si hubo correo) y la del teléfono se cancela. La auditoría pide medir en el iPhone 14 que la de reemplazo no suene dos veces.

## Qué se pide

1. Si el gasto tuvo Apple Pay y correo, a los 5 minutos del primer aviso (decisión 2A) la notificación la manda el servidor, con los datos del correo, y solo si el gasto no se guardó.
2. La notificación de respaldo que programa el teléfono para la tarjeta de Apple Pay se cancela cuando ese pago también llegó por correo, para que no salgan dos.
3. Usa el mismo identificador o `collapse-id` cuando se pueda, para que un reemplazo no deje dos avisos.
4. Si solo hubo Apple Pay, o solo correo, todo sigue como hoy.
5. Tests del gateway en `gateway/test/liveactivity-notificacion-unica/` y de la app en `YalaTests/LiveActivityNotificacionUnica/`.
6. Nota de cierre en `tickets/done/liveactivity-una-notificacion-con-datos-de-los-dos.md`, que diga que el despliegue del Gateway a producción queda aparte y que la comprobación de que no suena dos veces se hace en el iPhone 14.

## Qué NO hay que tocar

- `wrangler.toml` y las banderas. La extensión de widgets.
- Sin migraciones D1 salvo que sea imprescindible; si lo es, no la apliques y déjalo anotado.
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

- Un gasto con Apple Pay y correo sin guardar deja a los 5 minutos una sola notificación, con los datos del correo.
- Si se guardó, no sale ninguna. Con una sola fuente, igual que hoy.
- Tests nuevos en verde. Nada desplegado.

## Paso 0 (decidido por la sesión, 2026-12-21)

1. **Quién manda la única: el cron de `tarjeta.ts`, no `email.ts`.** `email.ts` era de la sesión viva de la Max (YAL-647).
   El cron detecta cada minuto los pagos de Apple Pay que un correo confirmó dentro de los 5 minutos y guarda la fila en
   `correo_tarjeta` con el uuid del pago. Sin migración.
2. **Cuándo: un minuto antes de que venza la tarjeta.** Así llega antes que la del teléfono y es la que suena; si llegara
   después, solo podría reemplazarla en silencio.
3. **Cómo se evita el doble sonido: la extensión de notificaciones** cancela la de respaldo si sigue programada, o
   reemplaza en silencio la que ya salió (mismo identificador, `apns-collapse-id`). Amplía el toca a
   `YalaNotificacionSinDuplicar/NotificationService.swift` (aprobado por el bot, opción A, 08:45).
4. **4A: tocar «Aprobar en Yala» avisa a `/usada` con el uuid del pago**, desde una línea de `LiveActivities24Puente.swift`
   (misma aprobación). Para la tarjeta completada por el correo, que abre la Bandeja sin pasar por ahí, el servidor mira
   antes de mandar si el borrador sigue en la cola.
5. **Contenido**: monto y nombre limpio del correo; «Cuenta · Categoría» como subtítulo solo si son de fiar; sin `match` ni
   categoría de aprobar al mantener pulsada (decisión 1B).
