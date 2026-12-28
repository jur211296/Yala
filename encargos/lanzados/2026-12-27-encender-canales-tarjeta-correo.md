Yala
# Encender en el servidor que la tarjeta del correo del banco se vaya sola por canal
---
card: YAL-761
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
toca: gateway/wrangler.toml, gateway/test/liveactivity-correo.test.ts, docs/propuestas/live-activity-canales-ios18/propuesta.md, tickets/done/2026-12-27-encender-canales-tarjeta-correo.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Jürgen dio el «Ok» (t2581u-1) para encender en producción que la tarjeta del correo del banco se retire sola por canal de difusión de iOS 18.
- La función entró apagada con el PR #1703, detrás de `LIVEACTIVITY_CORREO_CANAL` en `gateway/wrangler.toml` (hoy `"off"` en `[vars]` y en `[env.production.vars]`).
- La QA en el iPhone 14 contra staging pasó (PR #1728, `tickets/done/qa-liveactivity-canales-iphone-14.md`): la tarjeta se fue sola las 7 veces con Yala cerrada y llegó un solo aviso. Quedó sin probar guardar el gasto desde otro teléfono, porque no hay un segundo iPhone de pruebas; Jürgen lo sabe y aprobó igual.
- Dan ya habilitó Broadcast Capability en los dos App IDs (`com.jurgenschmidt.yala` y `com.jurgenschmidt.yala.dev`) y aplicó la migración `gateway/migrations/0012_correo_tarjeta_canal.sql` en staging y en producción. Staging ya corre con la bandera encendida desde el despliegue de la prueba.

## Qué se pide

1. Antes de abrir el PR, verifica en `gateway/` que todo lo que la bandera necesita está en `origin/2.4`: la migración 0012, `src/push/apnsCanales.ts`, el camino por canal en `src/mail/liveactivityCorreo/` y el cron de cada minuto en los dos entornos. Si puedes comprobar en solo lectura que la 0012 está aplicada en las bases D1 de staging y producción y que `POST /v1/debug/canales` de staging respondió `ok: true` (ya consta en la QA), hazlo sin desplegar ni escribir nada. Si algo no cuadra, no enciendas la bandera y repórtalo con `BLOQUEANTE:`.
2. Pon `LIVEACTIVITY_CORREO_CANAL = "on"` en staging (`[vars]`) y en producción (`[env.production.vars]`), y actualiza los comentarios de las dos líneas: encendida por decisión de Jürgen del 27-dic-2026 tras la QA del iPhone 14.
3. Actualiza la prueba `describe("wrangler.toml")` de `gateway/test/liveactivity-correo.test.ts` para que fije la bandera encendida en los dos entornos y `LIVEACTIVITY_PUSH` siga en `"off"`.
4. Anota el encendido en `docs/propuestas/live-activity-canales-ios18/propuesta.md` y deja la nota en `tickets/done/2026-12-27-encender-canales-tarjeta-correo.md`.
5. En el cuerpo del PR y en el cierre deja escrito que falta el despliegue del gateway, que lo hace Dan después del merge.

## Qué NO hay que tocar

- No despliegues el gateway ni en staging ni en producción. No apliques migraciones.
- No cambies `LIVEACTIVITY_PUSH` ni ninguna otra variable de `wrangler.toml`.
- No toques la app ni los widgets. No cambies la lógica de las tarjetas.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- `LIVEACTIVITY_CORREO_CANAL = "on"` en los dos entornos de `gateway/wrangler.toml`.
- Las pruebas y la verificación de tipos de `gateway/` en verde.
- PR contra `2.4` en auto-merge, sin despliegue, con la nota para que Dan despliegue.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: dos valores, una prueba y dos documentos.
Por qué: la lógica entró con el PR #1703. Alternativa descartada: partir por entorno, porque staging ya corre encendida.

**D2 · ¿Se cumplen las condiciones para encender?** → Sí. La 0012 consta aplicada en las dos bases D1, leída hoy.
Por qué: sin sus columnas, cada tarjeta caería al camino viejo. Alternativa descartada: fiarse solo de la nota.

**D3 · ¿Se repite `POST /v1/debug/canales`?** → No: vale el `ok: true` del 26-dic.
Por qué: la llamada crea y borra un canal real en Apple, y el encargo pide solo lectura. Alternativa descartada: repetirla.

**D4 · ¿Se incorporan aquí las demás decisiones del 27-dic (mascota, cifra grande, ciclo, resortes, Pro)?** → Solo la de canales.
Por qué: las otras se construyen en sus propios encargos y quedan fuera del `toca:`. Alternativa descartada: anotarlas todas aquí.
