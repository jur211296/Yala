---
id: 2026-11-27-finde-cuenta-y-gateway
status: done
priority: medium
area: "cloud-auth-session, account-deletion, groups-backend-g2-sync-channel, groups-crud-balances-settlements, gateway"
created: 2026-11-27
updated: 2026-11-29
source: "lote «Cuenta y gateway 2.3» (encargo 2026-11-28-finde-cuenta-y-gateway), decisión de Jürgen del 27-nov 18:32 (t2026u)"
---

# Cuenta y gateway 2.3: Release-Dev, cancelar Apple, alta antigua, correo bajo saturación, staging al día, Rechazar en grupos y revocar Google

Siete cards del tablero de 2.3. Comprobadas una a una en `origin/2.3` (785dc62a3f) antes de tocar nada.

## 1. Release-Dev no compilaba sin DEBUG

**Seguía.** `CloudSyncDebugView` (spike S7: `MigrationPhaseStore.SimulatedPhase`; botón «Force awaitingRelaunch»:
`CloudSessionSignOut._debugForceAwaitingRelaunch`) e `iCloudSyncSettingsView` (panel QA: `iCloudSyncService._qaSimulate*`)
usaban miembros que solo existen en DEBUG. Envueltos en `#if DEBUG`, sin tocar proyecto ni esquemas. Comprobado:
`xcodebuild -scheme "Yala Dev" -configuration Release-Dev` falló cuatro veces seguidas (cada vuelta destapa el siguiente) y
la quinta sale `exit 0` (con `-Onone` para acortar; las condiciones de compilación son las de Release-Dev).

## 2. Cancelar el inicio de sesión de Apple

**Seguía.** El cancel de SIWA llegaba como `ASAuthorizationError` crudo y dejaba el rastro `apple-authorization`.
`CloudAuthService.appleAuthorizationFailure` lo convierte en `CloudAuthError.cancelled` (solo `.canceled`; `.unknown` sigue
siendo error), sin rastro, como Google. Las cinco pantallas de entrada ya consumían `.cancelled` sin aviso. Prueba:
`YalaTests/Finde23CuentaYGateway/AppleSignInCancelTests`.

## 3. Alta antigua de «Activar Yala completo»

**No se implementa: ya estaba decidido.** Es la card que Jürgen mandó a 2.4 con prioridad alta el 27-nov 18:32 («Activar la
parte personal desde una cuenta de solo Grupos usa el onboarding viejo de 4 pasos, no la bienvenida 2.3»). La de 2.3 se
cierra como duplicada de esa.

## 4. El correo no reintentaba bajo saturación de D1

**Seguía.** Cada sentencia o batch D1 de `gateway/src/mail/store.ts` va por `conReintentoD1` (una a la vez: la saturación
significa que no se ejecutó, así que repetirla es seguro), y también la lectura del derecho Pro en `routes.ts` y `email.ts`.
La saturación que agota sus intentos en el alta de la dirección ya no se toma por un choque de código: sube como 503. Prueba:
`gateway/test/finde23-cuenta-y-gateway.test.ts` (D1 real con el error de producción; mutante sin el reintento: 6 rojos).

## 5. Staging por detrás de 2.3

**La parte de la card ya estaba hecha**: staging y producción anunciaban `manifestVersion 11`. Lo que seguía por detrás era
Grupos (v3; 2.3 trae la 4, `split_groups.is_person`). Staging se desplegó con 2.3 entero y anuncia ya `groupsManifestVersion
4` (su base tenía la columna). Producción sigue en v3: no tiene `split_groups.is_person` y añadirla es un cambio de esquema
que este lote no podía hacer.

## 6. «Rechazar» podía expulsar a quien otro admin aprobó

**Seguía.** Función nueva `reject_member` (`qa/cloud/g23_reject_member.sql`, marcha atrás en `g23_reject_member_rollback.sql`):
solo rechaza a quien sigue pendiente; si no, devuelve su estado sin escribir (`changed: false`). En la lista permitida del
gateway, con aviso a la persona solo con `changed: true`. `GroupService.rejectMember` la usa. Pruebas: banco local con
Postgres 17 (30 casos, mutante sin la regla: 8 rojos), gateway (allowlist, kill-switch, aviso) y
`YalaTests/Finde23CuentaYGateway/RejectMemberTwoAdminsTests` (dos admins: uno aprueba y el otro rechaza después → sigue
dentro). Recorrido real en staging por el gateway desplegado: 9/9.

## 7. Revocar Google al borrar la cuenta sin sesión del SDK

**Seguía.** Decisión del 26-oct: revocar por el token guardado. El refresh token de Google del inicio interactivo se guarda
con el par (Keychain de auth, `GoogleRevocationTokenStore`), viaja con la credencial reusada al alta, y sin sesión del SDK
se revoca con `POST https://oauth2.googleapis.com/revoke` (token en el cuerpo, nunca en la URL ni en un log). Prueba:
`YalaTests/Finde23CuentaYGateway/GoogleRevokeWithStoredTokenTests`.

## Desplegado

| Dónde | Qué | Versión | Vuelta atrás |
|---|---|---|---|
| Supabase staging | `reject_member` (md5 `cda845ff…`) | g23 | `qa/cloud/g23_reject_member_rollback.sql` |
| Gateway staging | `origin/2.3` entero (785dc62a3f) + este lote | `1c234277` | `npx wrangler rollback 3855350a` |
| Supabase producción | `reject_member` (mismo md5) | g23 | `qa/cloud/g23_reject_member_rollback.sql` (antes, el Worker) |
| Gateway producción | lo que corría + solo este lote | `3fd46308` | `npx wrangler rollback 0cd94b89 --env production` |

Producción: la base que corría (`0cd94b89` = 537c9b20b + `src/mail`, `push/register`, `serverCanary`, `index` de a071a00b2e +
`src/metrics.ts`) se reconstruyó y se comparó con el script vivo (API `content/v2`): idéntica salvo las rutas de
`node_modules` incrustadas. Encima, solo `src/mail/{store,routes,email}.ts` y el parche de `src/groups/rpc.ts`. Tras desplegar,
lo vivo es byte a byte el candidato. Producción sigue en Grupos v3 a propósito (sin `split_groups.is_person`).
Verificado: staging con un recorrido real de dos admins por el gateway (9/9) y `wrangler tail` sin 5xx ni excepciones;
producción con `/healthz`, las rutas sin JWT en 401 y `wrangler tail`.

## Device-QA (Jürgen, cuando pueda)

1. Yala Dev en el iPhone 14, sin sesión. «Ya tengo una cuenta» → «Continuar con Apple» → en la hoja de Apple, «Cancelar».
   Esperado: vuelves a la pantalla sin ningún aviso de error.
2. Grupo de la nube con dos admins (tú en el iPhone y otra cuenta en el iPad). Alguien pide entrar. Apruébalo en el iPad y,
   antes de que el iPhone se entere, rechaza en el iPhone. Esperado: la persona sigue dentro; al bajar los cambios sale
   activa.
3. Cuenta de staging creada con «Registrarse con Google» tras «Esa cuenta usa otro método». Borra la cuenta. Esperado: en
   myaccount.google.com → Seguridad → Apps de terceros, Yala Dev ya no aparece.
