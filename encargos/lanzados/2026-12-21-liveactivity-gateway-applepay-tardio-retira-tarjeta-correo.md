Yala
# Servidor: si el registro de Apple Pay llega después, retira su tarjeta repetida

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-648
release: no
toca: gateway/src/mail/applepay-pendiente.ts, gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/test/liveactivity-applepay-tardio/, tickets/done/liveactivity-gateway-applepay-tardio-retira-tarjeta-correo.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **pieza de unión en el servidor, registro de Apple Pay que llega después**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

La auditoría propone que, cuando el registro de Apple Pay llega al servidor después que el correo, el servidor busque la tarjeta del correo de ese pago y la actualice o la cierre. En ese orden el teléfono ya unió las tarjetas o abrió la de Apple Pay (pieza de la app aparte). Otra pieza del servidor hace que el correo complete la tarjeta de Apple Pay cuando llega después; no la esperes.

## Qué se pide

1. Al registrar un pago en `POST /mail/applepay-pendiente`, busca una tarjeta del correo viva (sin usar, dentro de sus 5 minutos) de la misma cuenta que case con ese pago con la regla fuerte de siempre, uno a uno.
2. Si la hay y el teléfono ya abrió la tarjeta de Apple Pay de ese pago, retira la de Apple Pay repetida si el servidor tiene su token, y deja la del correo, que ya trae los datos completos; si no hay tarjeta de Apple Pay, no hagas nada.
3. Si hay duda sobre la pareja, no toques ninguna.
4. No reinicies los 5 minutos.
5. Tests en `gateway/test/liveactivity-applepay-tardio/`. Nota de cierre en `tickets/done/liveactivity-gateway-applepay-tardio-retira-tarjeta-correo.md`, que diga que el despliegue a producción queda aparte, después del merge.

## Qué NO hay que tocar

- `email.ts` si otra pieza lo está cambiando: evítalo.
- La app, `wrangler.toml` y las banderas. Sin migraciones D1.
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

- Si el correo abrió su tarjeta y después llega el registro de Apple Pay del mismo pago con la tarjeta de Apple Pay abierta, queda una sola tarjeta, la del correo, con su hora de salida original.
- Con duda, no cambia nada. Tests del gateway en verde. Nada desplegado.

## Paso 0 — decisiones (resueltas en autónomo, modo semi; ninguna es vital)

1. **Dónde vive la lógica**: `retirarApplePayRepetida` en `liveactivityCorreo/tarjeta.ts` (lee las tarjetas del correo); la
   ruta de `applepay-pendiente.ts` solo la llama. `liveactivity.ts` y `guardado.ts` no están en `toca:`, así que las
   consultas van en `tarjeta.ts`.
2. **Cuándo se mira**: solo si el cuerpo trae el token de la tarjeta de Apple Pay y el pago quedó registrado. Sin token,
   «no hagas nada» (y el registro 2a sigue sin pagar lecturas). Va antes de `cierrePorPushListo`.
3. **Qué es «sin duda»**: exactamente una tarjeta del correo viva (sin usar, sin cerrar, sin aviso, dentro de sus 5 min)
   casa con el pago por `esMismoPago`, y ningún otro pago vivo de la cuenta —confirmado o no— casa con ese correo. Lo
   demás, `duda`/`sin_pareja`: nada.
4. **Tarjeta de Apple Pay viva**: token guardado, `cerrado_en` y `confirmado_en` vacíos y dentro de 5 min desde el pago.
5. **Uno a uno**: reclamo atómico de `cerrado_en` (no `confirmado_en`: con él, la notificación única del PR 1628 sumaría otro aviso) antes del push; si no sale por algo pasajero, se
   desmarca («todo como antes»); token muerto, se olvida.
6. **Cómo se retira**: `end` sin contenido y retiro inmediato (mismo molde que el cierre de la tarjeta del correo).
7. **Bandera**: depende de `LIVEACTIVITY_CORREO` + llave de APNs (sin ella no hay tarjetas del correo); apagada, ni D1.
8. **La del correo no se toca**: ni `vence_en`, ni aviso, ni cierre. No se reinician los 5 minutos.
9. **Revisor con checklist**: el selector de la base dice que no aplica (exit 3); se respeta.
