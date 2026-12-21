Yala
# Servidor: dos compras reales iguales por correo en 10 minutos avisan las dos

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-653
release: no
toca: gateway/src/mail/notify.ts, gateway/src/mail/email.ts, gateway/test/liveactivity-compras-iguales/, tickets/done/liveactivity-gateway-dos-compras-iguales-por-correo.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **caso borde H11**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

Caso borde recomendado para revisar: `hasRecentTwinDraft` calla el segundo correo con la misma huella en 10 minutos, pensando en el banco que manda dos correos del mismo pago. El precio aceptado era que dos compras idénticas en el mismo comercio en 10 minutos avisan una sola vez, aunque las dos llegan a la Bandeja.

## Qué se pide

1. Distingue el correo repetido del mismo pago (el mismo Message-ID, o el mismo contenido exacto del correo) de dos compras reales distintas (dos correos distintos del mismo importe y comercio).
2. El repetido sigue sin avisar. La segunda compra real sí avisa (o abre su tarjeta, como cualquier gasto del correo).
3. Si no se puede distinguir con seguridad, mantén lo de hoy y déjalo explicado en la nota de cierre.
4. No guardes el texto del correo: usa huellas, como hoy.
5. Tests en `gateway/test/liveactivity-compras-iguales/`. Nota de cierre en `tickets/done/liveactivity-gateway-dos-compras-iguales-por-correo.md`, que diga que el despliegue a producción queda aparte, después del merge.

## Qué NO hay que tocar

- La app. `wrangler.toml`. Sin migraciones D1 salvo que sea imprescindible; si lo es, no la apliques y déjalo anotado.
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

- El mismo correo dos veces, o el segundo correo del mismo movimiento, sigue sin avisar dos veces.
- Dos compras reales iguales en 10 minutos avisan las dos.
- Tests del gateway en verde. Nada desplegado.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **¿Qué es «el mismo correo»?** El mismo Message-ID ya lo frena el «visto» antes de leer (no crea borrador). Lo que
   faltaba es el reenvío con otro Message-ID: se reconoce por una **huella SHA-256 de remitente + asunto + cuerpo**
   (`contentHash`), la misma base que ya usaba `messageHash` sin Message-ID. Dos compras reales dan otra huella porque el
   banco escribe en cada aviso la hora o el número de operación.
2. **¿Dónde se guarda la huella sin migración ni tocar `store.ts`?** En el JSON del borrador, campo `content_hash`. La app
   decodifica con `CodingKeys` explícitas (`BankEmailDraftDTO`) e ignora el campo; no viaja texto del correo.
3. **Lo encolado antes del cambio** (sin huella) sigue contando como gemelo: conservador, solo vive 10 min tras el deploy.
4. **`apns-collapse-id`**: con huella, entra en el id; si no, la segunda compra pisaría a la primera en el centro de
   notificaciones. Sin huella, el de siempre.
5. **Precio que cambia (asumido, el encargo lo define así):** si un banco manda dos correos de redacción DISTINTA por el
   mismo pago, ahora avisan los dos (antes, uno). No está medido que algún banco lo haga; los dos siguen llegando a la
   Bandeja, que los une. Queda escrito en la nota de cierre.
6. Sin migración D1, sin tocar la app ni `wrangler.toml`, sin despliegue.
