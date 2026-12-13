---
id: 2026-12-12-apple-pay-banco-sin-doble-aviso
status: done
priority: very-high
area: "bank-email-forwarding, apple-pay-automation, gateway"
created: 2026-12-12
updated: 2026-12-12
source: "Jürgen, 12-dic 08:10 y 08:24 (pago de S/ 954.00 en El PV Miraflores) · encargo 2026-12-12-apple-pay-banco-sin-doble-aviso-servidor · card YAL-406"
---

# Apple Pay y banco: el servidor ya no avisa dos veces el mismo gasto

**Qué le pasaba a quien usa la app.** Jürgen pagó S/ 954.00 con Apple Pay en «El Pv Miraflores». Con la tarjeta de Apple
Pay todavía en pantalla llegó el correo del BCP de ese mismo pago y saltaron **dos** notificaciones «Nuevo movimiento del
banco: S/ 954.00 en El PV», y después la de Apple Pay. El mismo gasto se veía dos o tres veces.

**Por qué.** El correo del banco llega al gateway, se lee y se avisa al iPhone al instante (`gateway/src/mail/email.ts` →
`notify.ts`). En ese momento el gateway no sabía nada del pago de Apple Pay, que solo vivía en el teléfono hasta abrir la
app. Decisión de Jürgen (12-dic, 08:24): el doble aviso se resuelve en el servidor, no en el teléfono.

## Qué cambia

- **La app registra el pago en el gateway.** El intent de Apple Pay (`ApplePayTransactionIntent`), justo después de
  encolar el pago, lo manda a `POST /mail/applepay-pendiente` (`BankEmailClient.registerApplePayPending`): importe con
  signo, moneda (null si el símbolo era ambiguo), comercio recortado a 40, últimos 4 de la tarjeta, hora y huso. Corre a la
  vez que la tarjeta y el aviso de Apple Pay, que no lo esperan; el intent lo espera como mucho 2,5 s al final. Solo con
  el correo del banco configurado, la nube y una sesión.
- **El gateway calla el aviso del banco del mismo pago.** Al llegar el correo, el borrador entra en la cola como siempre (la
  Bandeja lo une al de Apple Pay al abrir) y después se busca un pago de Apple Pay de la cuenta que case con la regla
  FUERTE (`gateway/src/mail/match.ts`, espejo de `InboxMatchLogic`): gasto con gasto, misma moneda dicha en los dos y
  ±0,01, el día del pago o el siguiente (en el calendario del teléfono), comercio parecido, últimos 4 sin contradecirse y
  uno a uno. Si casa, el pago se marca `confirmado_en` y la notificación no sale. Lo dudoso, un error o la migración sin
  aplicar: avisa como hoy.
- **Dos correos del mismo movimiento avisan una vez.** Si en los últimos 10 min ya entró otro borrador de la cuenta con
  el mismo tipo, importe, moneda, comercio normalizado y día, el segundo no avisa (tanto si el primero avisó como si se
  calló por Apple Pay). Precio aceptado: dos compras idénticas en el mismo sitio en 10 min avisan una vez (las dos llegan
  a la Bandeja).
- **`apns-collapse-id`.** El aviso del banco lleva `bm-` + 32 hex del SHA-256 del movimiento: si dos avisos iguales llegan
  a un mismo teléfono, iOS enseña uno. Los tokens se desduplican además por valor al mandar.
- **La pieza 2b queda desbloqueada.** La tabla `applepay_pendiente` (migración `0009`) ya trae, sin usarlas, las columnas
  de la Live Activity por push (`activity_push_token`, `estado_confirmado`, `estado_vencido`, `vence_en`, `cerrado_en`); la
  ruta las acepta y las guarda tal cual. `confirmado_en` ya lo escribe esta pieza.

## Por qué llegaron dos avisos (causa, inferida, no medida)

Solo el gateway emite «Nuevo movimiento del banco» (la app y la extensión `YalaNotificacionSinDuplicar` no crean otro), así
que fueron dos envíos del servidor. Hay dos causas posibles y sin los registros de producción no se puede saber cuál fue:

1. **Dos tokens del mismo teléfono en el KV** (`pushtok:<cuenta>:<token>`, hasta 10). La clave es el token en minúsculas,
   así que el mismo token no puede estar dos veces; sí pueden estar dos tokens distintos del mismo iPhone: uno viejo que
   APNs aún acepta (tras reinstalar o restaurar) o uno `ios-sandbox` de un build de Xcode del scheme `Yala` (que habla con
   producción) junto al `ios-prod` de TestFlight. APNs entrega a los dos y el iPhone enseña dos.
2. **Dos correos del BCP por el mismo pago** (con distinto `Message-ID`, así que el «visto» no los frena).

Las dos quedan cubiertas: el collapse-id junta dos avisos iguales en un mismo teléfono, el gemelo calla el segundo correo, y
con Apple Pay registrado no sale ninguno. **Cómo confirmarlo** (Dan, sin ver datos): en Analytics Engine, el canario
`bankMailPushDelivered` de ese correo con `x = 2` ⇒ dos tokens; dos eventos con `x = 1` ⇒ dos correos. Y
`wrangler kv key list --binding KV --env production --prefix "pushtok:<sub de Jürgen>:"` cuenta sus tokens.

## Paso 0: ¿puede el intent registrar con el teléfono bloqueado?

Medido en código, no en el iPhone:

- La sesión de la nube **sí**: su refresh token vive con `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`
  (`CloudAuthKeychainStorage.swift`).
- App Attest **no**: el `keyId` vive con `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` (`KeychainService.swift`). Con el
  teléfono bloqueado y sin el token de attest en memoria, producción (`enforce`) responde 401.

Por eso las dos cosas: registra en el acto y, si no sale (sin attest, sin red, 5xx o el límite vencido), lo deja en la cola
del App Group (`ApplePayPendienteServidorCola`, 6 h, 20 como mucho) y lo manda la siguiente ejecución del intent. **En ese
caso la deduplicación solo vale si el registro sale antes de que llegue el correo**, y el respaldo de la extensión
`YalaNotificacionSinDuplicar` sigue cambiando el texto como hoy. Pagar con Apple Pay pide Face ID, así que lo normal es
que el teléfono esté desbloqueado; desde la pantalla bloqueada (doble clic del botón lateral) está por medir en el iPhone.
El envío al abrir la app queda fuera: el servicio que corre al abrir (`BankEmailDraftService`) no estaba en el encargo.

## Pruebas

- **Gateway** (`npx vitest run`: 1119 verdes, 94 saltadas, como antes; `npm run typecheck` limpio):
  - `test/applepay-pendiente.test.ts` (63): la tabla compartida, la ruta (guard, validación, usuario del JWT, idempotencia,
    lo de la 2b tal cual, 6 h, reloj adelantado, migración sin aplicar = 5xx), el correo del caso de Jürgen que deja su
    borrador y no avisa, cinco que no casan y avisan, 6 h, otra cuenta, sin migración y con D1 caída avisa, uno a uno, dos
    cafés con dos correos, dos correos de un pago, nada de importe ni comercio en los logs, borrado de cuenta (también
    sin la migración).
  - `test/aviso-banco-push.test.ts` (+6): collapse-id igual para el mismo movimiento y distinto para otro, que viaja en
    cada envío y en la cabecera (omitida si pasa de 64 bytes), el token repetido recibe un aviso, el gemelo en 10 min y
    que lo de Yala web o la IA no cuenta como gemelo.
  - Mutantes: quitar el silencio de Apple Pay tumba 3 casos; quitar el collapse-id del envío, 1.
- **App** (`YalaTests/BankEmail/ApplePayPendienteServidor/`):
  - `ApplePayPendienteServidorTests`: el cuerpo (signo, moneda ambigua = null, últimos 4 sin el nombre de la tarjeta,
    comercio a 40, huso de Lima), el par de transporte del attest, sin sesión no sale nada, cada respuesta y si se
    reintenta, el límite con la red colgada y con el attest colgado, cuándo se registra, y la cola (lo que no salió sale
    la vez siguiente, primero lo nuevo; sin red no gasta tiempo en lo de antes; 6 h; techo de 20).
  - `ApplePayPendienteEmparejadorTests`: la misma tabla (`casos-emparejador.json`, 28 casos) contra `InboxMatchLogic`.

## Para Dan

Nada de esto está desplegado. Orden: **migración primero, Worker después** (el Worker tolera la tabla ausente —avisa
como hoy—, pero así el primer pago registrado ya se guarda).

1. Staging:
   ```
   cd gateway
   npm run migrate:staging          # wrangler d1 migrations apply yala-gateway-staging --remote
   npx wrangler d1 execute yala-gateway-staging --remote --command "SELECT name FROM sqlite_master WHERE name = 'applepay_pendiente'"
   npm run deploy:staging
   ```
2. Probar en staging con Yala Dev (`test@yala-app.pe`, correo del banco configurado y nube): lanzar a mano el atajo
   «Registrar desde Apple Pay» con importe `S/ 12.34` y comercio `PRUEBA Tambo`; en menos de 6 h reenviar a la dirección
   `auto+…@` de esa cuenta un correo de ejemplo del BCP con «consumo de S/ 12.34 … en TAMBO» y la fecha de hoy.
   Esperado: el borrador llega a la Bandeja y **no** sale «Nuevo movimiento del banco».
   ```
   npx wrangler d1 execute yala-gateway-staging --remote --command "SELECT COUNT(*) AS n, SUM(confirmado_en IS NOT NULL) AS confirmados FROM applepay_pendiente"
   ```
   Control: otro correo con otro importe sí avisa.
3. Producción, igual: `npm run migrate:production`, la comprobación de la tabla con `--env production` y
   `npm run deploy:production`.
4. Qué mirar en `wrangler tail` (no salen importes ni comercios): `[mail] outcome=draft`,
   `[mail] aviso=callado motivo=applepay` (casó con Apple Pay), `[mail] aviso=callado motivo=gemelo` (segundo correo del
   mismo movimiento). `[applepay] busqueda fallo: … no such table` = la migración no está aplicada en ese entorno.
   `POST /mail/applepay-pendiente` con 401 en producción = teléfono sin attest (bloqueado): esperable, se reintenta.
5. La causa de los dos avisos del 12-dic: la sección de arriba dice cómo medirla.

## Para Jürgen

Cuando Dan haya desplegado y tengas un build con este cambio:

1. Con el teléfono desbloqueado, paga algo pequeño con Apple Pay con la tarjeta BCP cuyos correos reenvías a Yala.
2. Mira: sale la tarjeta (o el aviso) de Apple Pay. Cuando llegue el correo del BCP, **no** debe salir «Nuevo movimiento del
   banco».
3. Abre Yala → Bandeja: un solo gasto, con Apple Pay y el correo del banco unidos.
4. Repite el pago desde la pantalla bloqueada (doble clic del botón lateral). Si ahí sí sale el aviso del banco, es el
   límite del Paso 0 (el attest no se lee con el teléfono bloqueado): dímelo y lo apunto.
5. Control: paga con la tarjeta física (sin Apple Pay). El aviso del banco **sí** debe salir, una sola vez.

## Fuera de esta pieza

- La actualización y el cierre de la tarjeta por push: pieza 2b (`live-activity-actualizar-y-cerrar-por-push`), que ya
  puede empezar.
- Mandar la cola del App Group al abrir la app (está en `BankEmailDraftService`, fuera del encargo).
- Añadir la ruta nueva al mapa de guards de `.claude/rules/gateway-attest.md` (fuera del encargo): va con
  `requireUserAndAttest`.
