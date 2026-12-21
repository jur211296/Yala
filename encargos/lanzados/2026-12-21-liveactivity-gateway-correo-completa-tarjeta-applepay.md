Yala
# Servidor: el correo completa la tarjeta de Apple Pay en vez de abrir otra

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-647
release: no
toca: gateway/src/mail/email.ts, gateway/src/mail/liveactivity.ts, gateway/src/mail/applepay-pendiente.ts, gateway/test/liveactivity-correo-completa-applepay/, tickets/done/liveactivity-gateway-correo-completa-tarjeta-applepay.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **pieza de unión en el servidor (decisiones 1B, 2A y 5A)**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

Cuando llega el correo y el servidor encuentra el pago de Apple Pay registrado, hoy calla el aviso y, con `LIVEACTIVITY_PUSH` encendido, termina la tarjeta de Apple Pay con «el banco lo confirmó» (`cerrarTarjetaConfirmada`). Con `LIVEACTIVITY_PUSH` apagado (como está en producción) la tarjeta de Apple Pay no cambia. `LIVEACTIVITY_PUSH` sigue apagado: esta pieza no lo enciende.

## Qué se pide

1. Si el correo casa con un pago de Apple Pay registrado y la tarjeta de Apple Pay sigue dentro de sus 5 minutos desde el pago (decisión 2A), el servidor la actualiza (evento `update`, sin terminarla) con los datos del correo: nombre limpio, cuenta, categoría y la marca de Apple Pay + correo, y como único botón «Aprobar en Yala» (decisión 1B). La tarjeta se va a los 5 minutos del pago, como hoy.
2. Si el correo llega cuando la tarjeta de Apple Pay ya se fue (más de 5 minutos desde el pago), no abre ninguna tarjeta ni manda aviso: el borrador queda en la cola y la Bandeja lo une en silencio (decisión 5A).
3. No abras una tarjeta del correo para ese pago en ninguno de los dos casos.
4. Hazlo sin depender de `LIVEACTIVITY_PUSH` si el token de la tarjeta de Apple Pay está guardado; si no hay token, no mandes nada y deja todo como hoy. Cualquier error: como hoy.
5. Textos: el servidor no traduce; usa los de la plantilla que ya guarda cada teléfono, y si falta alguno, no cambies el texto.
6. Tests en `gateway/test/liveactivity-correo-completa-applepay/`. Nota de cierre en `tickets/done/liveactivity-gateway-correo-completa-tarjeta-applepay.md`, que diga que el despliegue a producción queda aparte, después del merge.

## Qué NO hay que tocar

- `gateway/wrangler.toml` y las banderas: `LIVEACTIVITY_PUSH` sigue `off`.
- La app y la extensión.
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

- Con un pago de Apple Pay registrado y su tarjeta viva, el correo del mismo pago manda una actualización a esa tarjeta con los datos del correo y solo «Aprobar en Yala», y no abre otra tarjeta.
- Con el correo más de 5 minutos después del pago, no se abre tarjeta ni sale aviso.
- Tests del gateway en verde. Nada desplegado.

## Paso 0 — decisiones (resueltas en semi por la sesión; discutibles en el PR)

Ficheros: `gateway/src/mail/liveactivity.ts` (builder puro del estado completado, `actualizarTarjetaApplePay`, `stale-date` en el `update`), `gateway/src/mail/email.ts` (cableado + datos del correo con la plantilla), `gateway/src/mail/applepay-pendiente.ts` (solo la cabecera), tests nuevos y nota en `tickets/done/`.

1. **Base del estado**: el `estado_confirmado` que la app ya tradujo (cabecera, icono, título «el banco lo confirmó»). Se cambian cifra, detalle, píldoras, botones, compacto, enlace y resumen. Sin ese estado legible → no se manda nada.
2. **Textos**: los de la plantilla del teléfono guardada con el token de inicio (KV). Con varios teléfonos, la primera de la lista. Sin plantilla → no se manda nada («no cambies el texto»); con la bandera encendida sigue el `end` de siempre.
3. **«La marca de Apple Pay + correo»**: la plantilla de hoy no trae ese texto y el servidor no traduce → la píldora NO se añade. Queda en «Encontrado»: hace falta que la app mande ese texto en la plantilla.
4. **Ventana**: viva si `now < paid_at + 5 min` y la fila tiene token y no está cerrada. Fuera → nada (5A, ya era el comportamiento).
5. **Bandera**: el `update` no mira `LIVEACTIVITY_PUSH`, solo la llave de APNs y el token. Si sale, no va el `end` de «confirmado»; si no sale por lo que sea, se llama a `cerrarTarjetaConfirmada` como hoy.
6. **El `update` no reclama `cerrado_en`**: el cierre de los 5 minutos sigue siendo el de la app o el cron. Lleva `stale-date` al fin de vida y caduca en APNs con ella.
7. **Sin migraciones D1.** El hosting: la lógica con D1/APNs en `liveactivity.ts` y la glosa de plantilla en `email.ts`, para no crear un import circular (`notify` ya importa `liveactivity`).
