---
id: 2026-11-29-correo-banco-gratis-y-pro-no-reconocido
status: done
priority: high
area: "bank-email-forwarding, gateway"
created: 2026-11-29
updated: 2026-11-29
source: "bug de Jürgen (29-nov 00:01, captura del iPhone) y decisión t2063u: correo del banco gratis y sin límite para todos"
---

# Correo del banco gratis y sin límite, y el Pro que no se reconocía en esa pantalla

## El bug y su causa (medida)

Jürgen, Yala Pro, veía en Ajustes › Correo del banco «Ya usaste tus correos de prueba… Correos que llegaron sin leerse: 10»
y «Ver Yala Pro». Consulta de solo lectura en D1 de producción (29-nov, ~01:30 Lima):

- Su cuenta del correo: `trial_used = 5`, `skipped_quota = 10`, **sin fila en `account_entitlements`**.
- Su suscripción sí está en `attest_keys` (por dispositivo), `com.yala.pro.yearly`, con renovación **cada 24 h**: es la
  cadencia de TestFlight, o sea una compra **Sandbox**.
- `POST /account/entitlement` rechaza a propósito el Sandbox en producción (`gateway/src/sync/entitlement.ts`: «una compra
  sandbox gratuita concedería Pro a una cuenta de producción»). El correo era la **única** función que miraba Pro solo por
  cuenta; la IA y App Attest miran antes el dispositivo y por eso a Jürgen le funcionan.

⇒ No es un fallo del enlace de la app ni de StoreKit, y la regla del Sandbox se queda. Al quitar el cupo, el correo deja de
mirar Pro y el síntoma desaparece para todos. No hace falta ticket aparte: nada más lee Pro solo por cuenta.

## Qué cambió

- **Gateway** (`gateway/src/mail/email.ts`, `store.ts`, `routes.ts`, `read.ts`): el correo se lee siempre, con la propuesta
  de categoría y cuenta de la IA para todos. Fuera `reserveTrial`/`refundTrial`/`countSkipped`, `TRIAL_LIMIT` y el desenlace
  `quota_exhausted`. Quedan los frenos de dirección desconocida, tamaño (256 KB), techo diario (50) y duplicado. Se conserva
  el reintento ante D1 saturada del lote «Cuenta y gateway» (su PR toca los mismos ficheros y va dentro de este).
- **Compatibilidad con las builds de 2.3 ya repartidas**: piden `pro`, `trial_limit`, `trial_used` y `skipped_quota` como
  obligatorios. El gateway los manda fijos (`LEGACY_COMPAT_QUOTA`): `pro: true` (su texto sale por la rama de Pro y el botón
  del paywall exige `!pro`), `trial_used: 0`, `skipped_quota: 0` y un límite inalcanzable.
- **Migración `0008_correo_banco_gratis.sql`**: suelta el «visto» de los correos que se quedaron sin leer, para que un
  reenvío se lea una vez, y pone `skipped_quota` a 0. Cuáles: los N más recientes de cada cuenta (N = `skipped_quota`),
  solo donde la cuenta cuadra entera (vistos = cupo usado + sin leer; cada visto gastó exactamente una de las dos cosas en
  todas las versiones del flujo, y el cupo se reserva en orden). Si no cuadra, no toca nada. No borra columnas.
- **App**: Correo del banco ya no tiene el pie del cupo ni «Ver Yala Pro»; `BankEmailAddressInfo` deja de declarar los
  cuatro campos (una respuesta con ellos, sin ellos o con el cupo viejo agotado se lee igual); los cinco textos del cupo
  pierden su accesor. El modo `-uitest-bank-email` contesta como un servidor viejo con el cupo agotado.

## Recuperar los 10

El correo no se guarda nunca: no hay copia que reprocesar. Medido antes de tocar: 15 vistos = 5 leídos + 10 sin leer; el
5.º (28-nov 10:26) y el 6.º (10:52) se separan 26 min, sin empate posible. La migración soltó **10 filas** en producción
(28-nov 10:52 a 23:41, Lima) y dejó 5. Un reenvío de cualquiera de esos avisos se lee una vez; un segundo reenvío sale
como duplicado, y reenviar uno de los 5 que sí se leyeron también (lo fijan las pruebas del gateway).

**Rollback** (si hiciera falta volver a marcar como vistos los 10): el respaldo previo está en
`~/Claude/entregas/2026-11-29-correo-banco-gratis-y-pro-no-reconocido/respaldo/produccion-antes-0008.json` (local, permisos
600). Por cada fila de ese JSON que ya no esté en `mail_seen`:
`INSERT OR IGNORE INTO mail_seen (user_id, message_hash, seen_at) VALUES (?, ?, ?);` y
`UPDATE mail_addresses SET skipped_quota = 10 WHERE user_id = ?;` con
`npx wrangler d1 execute yala-gateway-production --env production --remote`. El Worker vuelve a la versión anterior con
`npx wrangler rollback --env production 3fd46308-b200-42d7-bcd2-5f054130d48b`.

## Despliegue

- Staging: desde el worktree (corría 2.3 + el lote del finde, que es la base de este) → versión `20be812e`; migración 0008
  aplicada.
- Producción: la base desplegada (`3fd46308`: 537c9b20b + correo/push/serverCanary/index de a071a00b2e + metrics.ts + lote
  «Cuenta y gateway»), reconstruida y comparada byte a byte con el script vivo, + solo `src/mail/{email,routes,store,read}.ts`
  → versión `355d70f5`. Worker primero, migración después. El script vivo no tiene `quota_exhausted`, sí el arreglo del finde
  y no lleva Compartido.

## Pruebas

- Gateway: `test/correo-banco-gratis.test.ts` (12 casos: 8 correos sin Pro, todos con propuesta; los cuatro frenos; la
  migración suelta solo los sin leer, se relee una vez, lo leído sigue duplicado, no toca nada si no cuadra, idempotente;
  `/mail/address` con el cupo fijo). Tres mutantes (sin la comprobación de que cuadra, con `<=` en el corte, sin la lista de
  la persona) caen. Suite entera: 933 verdes. `mail.test.ts` y `finde23-cuenta-y-gateway.test.ts` ajustados a la regla nueva.
- App: `YalaTests/CorreoBancoGratis/` (7 casos; el mutante con la vista y el cliente de antes cae), `BankEmailTests` sin la
  suite del cupo, y el XCUITest `YalaUITests/CorreoBancoGratis/CorreoBancoGratisUITests` con la respuesta vieja de cupo
  agotado (sin cupo, sin «sin leerse», sin «Yala Pro», con la dirección y las guías).

## Fuera

- Textos del cupo en los 16 `Localizable.strings` y la frase del «contador de correos de prueba» de la política de privacidad
  web: `tickets/backlog/2026-11-29-textos-sin-uso-cupo-correo-banco.md`.
- Ninguna lista de beneficios Pro presentaba el correo como Pro (paywall, «Yala Pro», oferta de primeros pasos, web).
