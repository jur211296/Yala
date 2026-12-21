Yala
# Servidor: usar la tarjeta del correo en un aparato la cierra en los demás

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-651
release: no
toca: gateway/src/mail/liveactivityCorreo/guardado.ts, gateway/src/mail/liveactivityCorreo/rutas.ts, gateway/test/liveactivity-otros-dispositivos/, tickets/done/liveactivity-gateway-cerrar-tarjeta-otros-dispositivos.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **caso borde H13**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

Caso borde recomendado: el servidor abre la tarjeta del correo en todos los aparatos de la cuenta (hasta 10). Cuando se guarda o se edita en uno, `marcarUsada` borra los tokens de las tarjetas pero no manda el cierre a los otros aparatos, así que su tarjeta sigue en pantalla.

## Qué se pide

1. Cuando una tarjeta del correo se marca usada (`POST /mail/liveactivity/usada`, o el aviso de uso desde la Bandeja), manda el `end` con retiro inmediato a todas las tarjetas guardadas de ese gasto, también las de los otros aparatos, antes de olvidar sus tokens.
2. Lo pasajero se reintenta como los demás cierres, sin repetir el aviso.
3. No mandes el cierre al aparato que la usó si ya la cerró él mismo, salvo que sea inocuo.
4. Tests en `gateway/test/liveactivity-otros-dispositivos/`: dos tokens del mismo gasto, se usa en uno, sale el cierre al otro.
5. Nota de cierre en `tickets/done/liveactivity-gateway-cerrar-tarjeta-otros-dispositivos.md`, que diga que el despliegue a producción queda aparte, después del merge.

## Qué NO hay que tocar

- La app. `wrangler.toml`. Sin migraciones D1.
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

- Con la misma cuenta en dos aparatos, guardar o editar la tarjeta del correo en uno la retira también del otro.
- Tests del gateway en verde. Nada desplegado.

## Paso 0

- **Dónde va el cierre:** en la ruta `usada` (`usarTarjeta` en `rutas.ts`), después de `marcarUsada`; `marcarUsada` deja
  de borrar los tokens. El aviso desde la Bandeja llama a la misma ruta, así que no hay otro camino que cubrir.
- **Reintento:** sin tocar `tarjeta.ts` ni migrar. El cron ya recorre `filasVencidas` y `reclamar` (de `guardado.ts`):
  devuelven también las tarjetas usadas con tokens pendientes y dejan reclamar su cierre, no su aviso.
- **El aparato que la usó (asumido):** se le manda el `end` igual. La ruta no trae su token y un `end` a una tarjeta ya
  cerrada es inocuo (APNs responde 410 o la ignora).
- **Fuera del `toca` (asumido):** la prueba vieja `liveactivity-correo.test.ts` › «usada: ni cierre ni aviso» fijaba el
  comportamiento que este encargo cambia; se ajusta su aserción, nada más.
