---
id: liveactivity-gateway-inicio-y-applepay-solo-sesion
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-644
source: "encargo 2026-12-21-liveactivity-gateway-inicio-y-applepay-solo-sesion (decisión 6C de la auditoría de Live Activities, YAL-625, primera parte, servidor; Jürgen, t2493u)"
---

# Gateway: permiso de inicio y registro de Apple Pay aceptan solo la sesión

Segunda mitad del lado servidor de la decisión 6C de la auditoría de Live Activities y notificaciones (`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`). La primera mitad (`tickets/done/liveactivity-gateway-permiso-cierre-solo-sesion.md`, YAL-643) hizo lo mismo con el permiso de cierre. Con el iPhone bloqueado Yala no puede leer su llave de App Attest y producción (`ENFORCE = enforce`) rechazaba la petición. En el caso de Apple Pay eso tenía un efecto visible: el registro del pago no llegaba al servidor, y el correo del banco del mismo pago abría una segunda tarjeta.

## Qué cambia para quien usa Yala

Cuando pagas con Apple Pay con el iPhone bloqueado, el servidor ya se entera del pago. Así, cuando llega el correo del banco del mismo pago, no abre otra tarjeta ni manda otro aviso. También se guarda con qué abrir la tarjeta del correo en ese teléfono aunque esté bloqueado.

## Qué se hizo

- `gateway/src/mail/liveactivityCorreo/rutas.ts`: `POST /mail/liveactivity/inicio-token` usa `requireUser` (`gateway/src/sync/account.ts`) en vez de `requireUserAndAttest`. Exige el JWT de la cuenta y aplica el límite por cuenta del cubo `accountQuotaBucket(sub)`, que bajo `enforce` responde 429 al pasarse. El `user_id` sigue saliendo del JWT. Un sello de App Attest no se mira: con o sin él, pasa.
- `gateway/src/mail/applepay-pendiente.ts`: `POST /mail/applepay-pendiente`, el mismo cambio.
- En la cabecera de los dos ficheros queda escrito el riesgo aceptado por Jürgen: alguien con la sesión robada de una cuenta podría registrar pagos falsos para callar los avisos del banco de esa cuenta, o cambiar con qué teléfono y plantilla se abren sus tarjetas. No lee nada ni toca otra cuenta.
- `usada` sigue con `requireUserAndAttest`: se llama con Yala abierta. `actividad-token` ya iba solo con la sesión. `ENFORCE`, la verificación de App Attest y la lógica de emparejar pagos no cambian. Sin migraciones.
- `gateway/test/liveactivity-inicio-applepay-solo-sesion/rutas.test.ts`: 11 casos con la guard real bajo `enforce` (solo se finge la verificación del JWT de Supabase). Para cada ruta: con sesión y sin App Attest, guarda y cuenta en el cubo `sub:<user_id>`; un sello válido o roto no cambia nada; sin JWT da 401 `yala_attest_required` y con un JWT que no verifica, 401 `yala_attest_invalid`, sin guardar nada; lo guardado queda en la cuenta de la sesión aunque el cuerpo traiga otra; pasado el límite, 429 sin guardar nada. Y `usada` sigue dando 401 sin el sello. Mutante: con `requireUserAndAttest` de vuelta en las dos rutas, 8 de los 11 casos se ponen en rojo (los otros 3 deben pasar con cualquiera de las dos guards).
- Tests viejos que rompía el cambio, adaptados en lo mínimo: `applepay-pendiente.test.ts` y `liveactivity-push.test.ts` fingían solo `requireUserAndAttest`, y ahora fingen también `requireUser`. `liveactivity-correo-solo-sesion/actividad-token.test.ts` afirmaba que `inicio-token` exige App Attest: se queda solo con `usada`.
- `.claude/rules/gateway-attest.md`: en el mapa de guards, `inicio-token` y `applepay-pendiente` pasan a la fila de `requireUser`, con el porqué y el riesgo.
- Suite del gateway entera en verde (1385 casos) y `tsc --noEmit` limpio.

## Despliegue

**El despliegue del Gateway a producción queda aparte, después del merge.** Esta sesión no desplegó nada. Hasta que se despliegue, producción sigue exigiendo App Attest en estas dos rutas.

## Qué quedó fuera

- La segunda parte de la decisión 6C (canales de difusión de iOS 18).
- La app no cambia: ya manda el JWT en estas peticiones.
