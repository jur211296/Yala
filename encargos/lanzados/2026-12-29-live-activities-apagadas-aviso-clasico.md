Yala
# Aviso clásico al momento cuando el usuario apaga las Live Activities
---
card: YAL-819
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Logic/LiveActivities24/LiveActivities24Correo.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift, gateway/src/mail/liveactivityCorreo/rutas.ts, gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/src/mail/liveactivityCorreo/guardado.ts, gateway/src/mail/liveactivityCorreo/contrato.ts, gateway/test/liveactivityApagadas/, YalaTests/LiveActivities24/Apagadas/, YalaUITests/LiveActivities24/Apagadas/, tickets/done/2026-12-29-live-activities-apagadas-aviso-clasico.md
---

## Contexto

Escrito el 2026-12-29. Jürgen lo aprobó el 29-dic (t2597u). Trabaja sobre `origin/2.4`.

Yala no tiene interruptor propio de Live Activities: el usuario solo puede apagarlas en Ajustes de iOS > Yala > Live Activities. Revisado en `origin/2.4`:

- **Apple Pay y pago planificado ya están bien:** `LiveActivities24Gestor.habilitadas` (`ActivityAuthorizationInfo().areActivitiesEnabled`) devuelve `false`, `abrir` devuelve `nil` y quien llama manda la notificación de siempre en el acto (elección 7 de Jürgen).
- **El gasto del correo del banco no:** la tarjeta la abre el servidor con push-to-start (`gateway/src/mail/liveactivityCorreo/tarjeta.ts`). La app deja de registrar el permiso de inicio cuando están apagadas (`LiveActivities24Correo.registrarInicio`, guard `habilitadas`), pero **el token ya guardado en el servidor sigue ahí**. Si el usuario las apaga después de haberlas usado, el servidor manda el `start`, APNs lo acepta, iOS no muestra nada, y la notificación clásica llega recién a los 5 minutos por el cron (`cerrarTarjetasCorreoVencidas`). Hipótesis leída en el código, no medida: confírmala primero (en pruebas del gateway y, si se puede, en el iPhone 14 de QA).
- No hay ninguna prueba con Live Activities apagadas. Existe el gancho DEBUG `-uitest-live-activities-off` pero ninguna prueba lo usa.

## Qué se pide

1. **La app avisa del cambio.** Observa `ActivityAuthorizationInfo().activityEnablementUpdates` (y comprueba al volver a primer plano) y, cuando cambia, avísale al servidor por la ruta existente de la tarjeta del correo: apagadas → el servidor olvida o marca inactivos los tokens de inicio de ese teléfono; encendidas → se vuelve a registrar el permiso de inicio como hoy. Idempotente y con reintento como `registrarInicio`. Sin cuenta conectada al correo, no hace nada.
2. **El servidor manda el aviso de siempre al instante.** Si ningún teléfono de la cuenta tiene Live Activities encendidas, `abrirTarjetaCorreo` devuelve `false` y sale la notificación clásica en el acto (con su categoría de aprobar al mantener pulsado y respetando el silencio de noche, como hoy). Con varios teléfonos, cada uno recibe lo suyo: la tarjeta el que las tiene encendidas y nadie se queda sin aviso. Un teléfono viejo que no manda el estado sigue como hoy.
3. **Compatibilidad.** Campo nuevo opcional en el contrato; versiones de la app sin este cambio siguen funcionando igual. Nunca loguear importe, comercio ni token.
4. **Pruebas.**
   - Gateway (`gateway/test/liveactivityApagadas/` o el patrón de pruebas que ya use el gateway): apagadas → aviso inmediato sin `start`; encendidas → tarjeta como hoy; dos teléfonos mezclados; volver a encender.
   - App (`YalaTests/LiveActivities24/Apagadas/`): el observador manda el aviso al servidor en cada cambio y no repite si no cambió; Apple Pay y pago planificado con `habilitadas == false` mandan la notificación de siempre.
   - Si es viable, una de interfaz en `YalaUITests/LiveActivities24/Apagadas/` con `-uitest-live-activities-off`.
   - Permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (tope: 2 simuladores en la Max, 1 en la Mini). Compila una vez y corre las pruebas filtradas sin recompilar.
5. **Entrega.** Commits y PR sin firma de IA (el hook la rechaza). El PR dice en «Despliegue» que hay que desplegar `gateway/` a staging y producción después del merge (lo hace Dan). Deja la nota en `tickets/done/2026-12-29-live-activities-apagadas-aviso-clasico.md` y termina con `/cerrar-total` (cierre autónomo). Al cerrar, apaga los simuladores que usó esta sesión y borra el DerivedData de su worktree.

## Qué NO hay que tocar

El diseño de la tarjeta, la lógica de Apple Pay y de pago planificado (solo pruebas), el canal de difusión (`LIVEACTIVITY_CORREO_CANAL`) y las llaves de APNs. No cambies flags de producción.

## Cómo se sabe que está bien

Con Live Activities apagadas, un gasto del correo del banco llega como notificación clásica al instante, probado en pruebas del gateway y de la app. Al volver a encenderlas, vuelve la tarjeta. Apple Pay y pago planificado siguen igual. Todas las pruebas en verde.

## Paso 0 — decisiones

> Resueltas en semi (menores y reversibles): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Olvidar el token o marcar el teléfono como apagado?** → Marcarlo (`latinicio:` con `off` en la metadata).
Por qué: la entrada lleva el silencio de noche y los textos del teléfono; al borrarla, de noche el aviso pasaría a sonar. Alternativa descartada: borrar el token.

**D2 · ¿Cómo sabe el servidor qué teléfono es?** → La app manda `aviso`, su token de notificaciones, opcional, junto al permiso de inicio.
Por qué: hace falta para avisar en el acto solo al apagado y para no dejar activos los tokens de inicio viejos de ese teléfono. El servidor solo lo usa para filtrar entre los tokens que ya tenía registrados con App Attest: nunca manda a uno que no conozca. Alternativa descartada: un id nuevo por instalación.

**D3 · Dos teléfonos, uno apagado** → tarjeta al encendido, aviso al momento al apagado, y a los 5 minutos el aviso va a todos menos a los que ya lo recibieron.
Por qué: «cada uno recibe lo suyo» sin que suene dos veces. Si el aviso al momento no sale, ese teléfono sigue en el de los 5 minutos.

**D4 · Ruta** → la misma `inicio-token`, con `activas: false`. Sin el campo, como siempre.
Por qué: lo pide el encargo y ya va solo con la sesión.

**D5 · `gateway/src/mail/notify.ts` está fuera del `toca:`** → se le añade un filtro opcional de teléfonos.
Por qué: es donde se eligen los destinatarios; nadie más lo toca (`turno_merge.py ver`). Alternativa descartada: un `send` falso que finja entregas, que ensuciaría los conteos.
