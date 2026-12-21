---
id: liveactivity-gateway-permiso-cierre-solo-sesion
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-643
source: "encargo 2026-12-21-liveactivity-gateway-permiso-cierre-solo-sesion (decisión 6C de la auditoría de Live Activities, YAL-625, primera parte, servidor; Jürgen, t2493u)"
---

# Gateway: el permiso de cierre de la tarjeta del correo acepta solo la sesión

Sale del hallazgo principal de la auditoría de Live Activities y notificaciones (`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`): en producción, 0 de 12 tarjetas del correo tenían su permiso de cierre. La causa probable es que, con el iPhone bloqueado, Yala no puede leer su llave de App Attest, y producción (`ENFORCE = enforce`) rechazaba la petición sin ese sello. Jürgen aprobó el 21-dic-2026 la opción 6C: primero, el permiso de cierre con solo la sesión y un límite por cuenta; después, los canales de difusión de iOS 18.

## Qué cambia para quien usa Yala

Cuando llega un gasto por el correo del banco con el iPhone bloqueado, el servidor ya puede recibir el permiso para cerrar esa tarjeta. Así, a los 5 minutos la tarjeta se retira de la pantalla bloqueada en vez de quedarse ahí hasta 8 horas. Junto con el reintento de la app (pieza P5), cubre el caso que en producción fallaba siempre.

## Qué se hizo

- `gateway/src/mail/liveactivityCorreo/rutas.ts`: `POST /mail/liveactivity/actividad-token` usa `requireUser` (`gateway/src/sync/account.ts`) en vez de `requireUserAndAttest`. Exige el JWT de la cuenta y aplica el límite por cuenta del cubo `accountQuotaBucket(sub)`, que bajo `enforce` responde 429 al pasarse. El `user_id` sigue saliendo del JWT. Si llega un sello de App Attest, no se mira y la petición pasa igual. La cabecera del fichero deja escrito el riesgo aceptado por Jürgen: alguien con la sesión robada de una cuenta podría cerrar las tarjetas de esa cuenta.
- `inicio-token` y `usada` siguen con `requireUserAndAttest`, igual que el resto de rutas con App Attest. `ENFORCE` y la verificación de App Attest no cambian.
- `gateway/test/liveactivity-correo-solo-sesion/actividad-token.test.ts`: 6 casos con la guard real bajo `enforce` (solo se finge la verificación del JWT de Supabase). Con sesión y sin App Attest, el permiso se registra y cuenta en el cubo `sub:<user_id>`. Un sello válido o roto no cambia nada. Sin JWT da 401 `yala_attest_required`, y con un JWT que no verifica da 401 `yala_attest_invalid`. La sesión de otra cuenta no encuentra la tarjeta (`ok: false`). Pasado el límite da 429 y no registra nada. Por último, `inicio-token` y `usada` siguen dando 401 sin el sello. Mutante: con `requireUserAndAttest` de vuelta en la ruta, 4 de los 6 casos se ponen en rojo.
- `gateway/test/liveactivity-correo.test.ts`: además del mock de `requireUserAndAttest`, finge `requireUser`, porque la ruta cambió de guard. Sin eso, sus casos de `actividad-token` darían 401.
- `.claude/rules/gateway-attest.md`: en el mapa de guards, `actividad-token` pasa de la fila de `requireUserAndAttest` a la de `requireUser`, con el porqué y el riesgo.
- Suite del gateway entera en verde (1374 casos) y `tsc --noEmit` limpio.

## Despliegue

**El despliegue del Gateway a producción queda aparte, después del merge.** Esta sesión no desplegó nada. Hasta que se despliegue, producción sigue exigiendo App Attest en esta ruta.

## Qué quedó fuera

- Las rutas `inicio-token`, `usada` y `applepay-pendiente`: van en otra pieza.
- La segunda parte de la decisión 6C (canales de difusión de iOS 18).
- La app no cambia: ya manda el JWT en esta petición y, desde P5, reintenta el permiso que no pudo mandar.
