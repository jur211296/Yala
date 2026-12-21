Yala
# Servidor: dos pagos iguales con sus correos se unen uno a uno

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-652
release: no
toca: gateway/src/mail/applepay-pendiente.ts, gateway/src/mail/email.ts, gateway/test/liveactivity-dos-pagos-iguales/, tickets/done/liveactivity-gateway-dos-pagos-iguales-con-correos.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **caso borde H10**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

Caso borde recomendado: con dos pagos iguales, cada uno con su correo, el servidor une uno a uno, el más cercano en tiempo. Si falta un registro de Apple Pay, un correo queda suelto y abre su tarjeta. Lo esperado: uno a uno; si hay duda, no se une y se ve en la Bandeja.

## Qué se pide

1. Revisa `confirmarPagoApplePay`: cada pago registrado se confirma con un solo correo, y cada correo con un solo pago.
2. Si un correo podría casar con dos pagos igual de cercanos, o hay más correos que pagos registrados, no unas ese correo con ninguno: que siga su camino normal y se vea en la Bandeja.
3. Tests en `gateway/test/liveactivity-dos-pagos-iguales/`: dos pagos iguales con dos correos → cada uno con el suyo; dos pagos y un solo registro → el segundo correo no se une al pago ya confirmado.
4. Nota de cierre en `tickets/done/liveactivity-gateway-dos-pagos-iguales-con-correos.md`, que diga que el despliegue a producción queda aparte, después del merge.

## Qué NO hay que tocar

- La regla fuerte de emparejar en sí, salvo lo necesario para la duda.
- La app. Sin migraciones D1.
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

- Dos pagos iguales con sus dos correos quedan unidos uno a uno.
- Con duda, el correo no se une y queda en la Bandeja.
- Tests del gateway en verde. Nada desplegado.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **¿Ya era uno a uno?** Medido: sí a medias. `confirmarPagoApplePay` solo marca pagos con `confirmado_en IS NULL` (un pago, un correo) y cada correo se queda con un pago. Faltaba la duda: entre dos pagos igual de cercanos elegía uno por la hora de llegada aunque la diferencia fuera de segundos. → Se añade la regla de empate; lo demás no se toca.
2. **¿Qué es «igual de cercanos»?** Los dos mejores candidatos difieren en menos de 60 s tanto en la distancia del emparejador como en la de llegada del correo (`APPLEPAY_EMPATE_LLEGADA_MS`). Con fecha en el correo la distancia va por días, así que decide la llegada; sin fecha, las dos son la misma. Asumido: 60 s, porque el banco tarda de segundos a minutos y menos de un minuto no dice de qué pago es.
3. **Con empate, ¿qué hace el correo?** Devuelve `null`: sigue el camino normal (gemelo, tarjeta del correo o aviso) y su borrador queda en la Bandeja. Ningún pago se marca.
4. **«Más correos que pagos registrados».** Lo cubre el uno a uno: el correo de más no encuentra pago sin confirmar. No se intenta adivinar en el primer correo que vendrá otro (no se puede saber). → Solo test.
5. **`email.ts`.** No hace falta tocarlo: el `null` ya lleva al camino normal. Queda en `toca:` sin cambios.
6. **Gemelo.** Con dos pagos y un solo registro, el segundo correo podía caer en la regla de gemelo. Medido tras el fetch: la pieza hermana YAL-653, ya en 2.4, lo resuelve por la huella del contenido. No se toca.
