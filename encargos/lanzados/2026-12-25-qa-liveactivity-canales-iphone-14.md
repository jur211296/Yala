Yala
# Probar en el iPhone 14 que la tarjeta del correo se va sola por canal
---
card: YAL-774
escrito: 2026-12-25
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
toca: tickets/done/qa-liveactivity-canales-iphone-14.md, capturas/qa-liveactivity-canales-iphone-14/
---

El 24-dic-2026 Jürgen vio otra vez tarjetas del correo del banco pegadas en la pantalla bloqueada pasados los 5 minutos y pidió la solución definitiva con canales de difusión de iOS: «Quiero solucion definitiva, no parches» (t2566u). Las dos piezas del servidor ya están mergeadas en `2.4` (YAL-760 y YAL-761, PR #1702 y #1703) y dejaron el guion de prueba `tickets/qa/liveactivity-canales-iphone-14.md`. El 25-dic-2026 Jürgen autorizó mover este frente ahora (t2575u). Dan desplegó staging, midió los canales contra Apple (`POST /v1/debug/canales` con `ok: true`) y a las 11:26 (hora de Lima) dejó `LIVEACTIVITY_CORREO_CANAL = "on"` **solo en staging** (`yala-gateway-staging`, versión `740980e3-dd18-42cb-b669-374559861512`). Producción sigue en `"off"`.

## Contexto

- Guion: `tickets/qa/liveactivity-canales-iphone-14.md`. Léelo entero antes de empezar, junto con `tickets/done/liveactivity-canales-abrir-cerrar.md` y `docs/propuestas/live-activity-canales-ios18/propuesta.md`.
- El simulador no recibe los push de Live Activities: solo vale el iPhone real.
- La sección «Antes de empezar: staging (Dan)» del guion pide desplegar staging y encender la bandera en `wrangler.toml`. **Eso ya lo hizo Dan y no se repite** (ver abajo).

## Notas de Dan (obligatorias)

- `yala-gateway-staging` ya tiene `LIVEACTIVITY_CORREO_CANAL = "on"` (versión `740980e3`), pero `origin/2.4` sigue con `"off"` en `gateway/wrangler.toml`. **NO redespliegues staging desde git durante la prueba**: la volvería a apagar. Tampoco corras `npm run deploy:staging` ni cambies `wrangler.toml`.
- Al iniciar la prueba, abre `npx wrangler tail` sobre staging (desde `gateway/`) para confirmar las líneas `[correo-tarjeta]` (`abrir … porCanal=`, `cron cerradas=… sinPermiso=… avisos=…`, `canales=`).
- **NO toques producción** ni cambies `LIVEACTIVITY_CORREO_CANAL` a `"on"` en producción en esta sesión. El resultado de la prueba y su evidencia (capturas y artifact visual) deciden el encendido posterior, que queda para otra sesión.

## Qué se pide

1. Comprueba que staging sigue con los canales encendidos sin desplegar nada: repite `POST /v1/debug/canales` como dice el guion y confirma `ok: true`. Si no lo está, no despliegues: déjalo dicho con `BLOQUEANTE:`.
2. Monta el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP con **Yala Dev** apuntando a `yala-gateway-staging`, siguiendo «Montaje del iPhone 14» del guion. Compila e instala con `-allowProvisioningUpdates`, porque los perfiles de aprovisionamiento se renovaron al activar Broadcast Capability. Revisa que Actividades en vivo estén encendidas y que las horas de silencio de Yala no caigan en la hora de la prueba.
3. Corre los casos del guion:
   - **Caso 1 · Nadie la toca** (el que fallaba), tres veces: Yala Dev cerrada deslizándola, iPhone bloqueado. Bien si entre 5 y 6 minutos después la tarjeta desaparece y llega un solo aviso, con `porCanal=1`. Si `porCanal=0`, se está probando el camino viejo: busca `canal sin crear`.
   - **Caso 2 · Se guarda en otro teléfono.** Solo si hay un segundo iPhone de QA con Yala Dev y la misma cuenta. Nunca el iPhone personal de Jürgen. Si no hay, el caso queda sin probar y se dice.
   - **Caso 3 · Sin red a los 5 minutos.**
   - **Caso 4 · Dos gastos seguidos.**
4. Al terminar, lo que pide el guion: el registro del cron deja de decir `canales=`, `POST /v1/debug/canales` da `quedan: 0`, la consulta de `cierre` en `correo_tarjeta` de staging (solo lectura), y borra los gastos de prueba.
5. Escribe el resultado en `tickets/done/qa-liveactivity-canales-iphone-14.md`: primera línea **PASA** o **NO PASA**, una tabla por caso (qué se hizo, hora de Lima, qué pasó, líneas del registro) y las capturas en `capturas/qa-liveactivity-canales-iphone-14/`. Si algún caso falla, describe lo observado y la causa probable sin arreglar código del servidor ni de la app.
6. Entrega un artifact visual de Claude con el resultado por caso y las capturas, para que se decida si se encienden los canales en producción.
7. Si el iPhone 14 no está disponible desde la máquina donde corre la sesión, está ocupado o hace falta una mano para desbloquearlo o confiar en la app, no des la prueba por buena: dilo con `BLOQUEANTE:`.

## Qué NO hay que tocar

- Producción: ni desplegar, ni migrar, ni cambiar `LIVEACTIVITY_CORREO_CANAL`.
- Staging: no redesplegar, no cambiar variables, no aplicar migraciones.
- `gateway/`, la app, los widgets y `wrangler.toml`: esta sesión prueba, no construye.
- El iPhone personal de Jürgen y los datos reales.
- No desactives nunca la capacidad de difusión en el portal de Apple: borra todos los canales.
- Solo se escriben los archivos de `toca:` y los índices generados que exige el cierre.

## Cómo se sabe que está bien

- Cada caso del guion tiene PASA, NO PASA o «sin probar» con su motivo, y evidencia (capturas y líneas `[correo-tarjeta]`).
- El caso 1, repetido tres veces, muestra la tarjeta yéndose entre 5 y 6 minutos después con Yala cerrada deslizándola y el iPhone bloqueado, con `porCanal=1`.
- Al terminar no queda ningún canal vivo (`quedan: 0`) y los gastos de prueba están borrados.
- Staging no se redesplegó y producción no se tocó.
- Existe el artifact visual y el PR contra `2.4` solo con el resultado y las capturas.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Permiso explícito para usar un segundo simulador (tope 2 en la Max; en la Mini, 1) y el **iPhone 14 de QA por DeviceMCP**, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada (ni staging ni producción) ni subas a TestFlight.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
