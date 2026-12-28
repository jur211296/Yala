Yala
# Servidor de ofertas de Yala Pro: firma de ofertas promocionales y campañas con fecha
---
card: YAL-786
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/encender-canales-tarjeta-correo
toca: gateway/src/ofertasPro/, gateway/src/config.ts, gateway/src/index.ts, gateway/src/env.ts, gateway/wrangler.toml, gateway/test/ofertas-pro.test.ts, gateway/test/config.test.ts, docs/propuestas/ofertas-pro-revenuecat/contrato-servidor.md, tickets/done/2026-12-27-ofertas-pro-servidor-firma-y-campanas.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Depende de `Yala/encender-canales-tarjeta-correo`. Si su PR todavía está abierto y necesitas su código, parte de su rama `encargo/2026-12-27-encender-canales-tarjeta-correo` y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

Primera de dos piezas para construir las ofertas y campañas de Yala Pro (YAL-42). La segunda, en la app, usa este contrato.
- El 16-dic Jürgen eligió hacerlo con lo nuestro: StoreKit 2; el gateway firma las ofertas promocionales y la campaña va en su configuración remota; sin RevenueCat, sin pantallas remotas ni pruebas A/B.
- El 27-dic eligió cómo se ven (t2581u-6): banda con fecha límite, enlace «¿Tienes un código?» bajo «Restaurar compras» y, para quien nunca tuvo Pro, solo el mes gratis de hoy.
- Lee `docs/propuestas/ofertas-pro-revenuecat/README.md` y `tickets/done/maquetas-ofertas-campanas-pro.md`.
- El precio, el nombre y las fechas de cada campaña real se deciden después. La oferta de la maqueta ($19.99) es solo de ejemplo.

## Qué se pide

1. **Firma de ofertas promocionales** en `gateway/src/ofertasPro/`: un endpoint autenticado con el mecanismo que ya usa la app frente al gateway, que firma la oferta promocional de StoreKit 2 con la llave de compras dentro de la app de Apple. Solo firma ofertas que estén en una campaña vigente. Con límite de peticiones.
2. **Campañas en la configuración remota** (`GET /config`, `gateway/src/config.ts`): lista de campañas con identificador, título, oferta y producto de App Store Connect, público (ya estuvo, Pro hoy), momento, fecha de inicio y fecha límite, y tope de frecuencia por persona. No se admite campaña para quien nunca tuvo Pro. De fábrica la lista va vacía en staging y en producción.
3. **Secretos:** declara los nombres de las variables que hacen falta para la llave de firma. No crees ni pidas llaves. Sin llave configurada, el endpoint responde que no está disponible y nada se rompe.
4. **Contrato** en `docs/propuestas/ofertas-pro-revenuecat/contrato-servidor.md`: rutas, cuerpos, errores y la forma de la campaña, para la pieza de la app.
5. Pruebas en `gateway/test/ofertas-pro.test.ts`: firma verificable con una llave de prueba, rechazo sin autenticación, fuera de campaña, sin llave, y configuración vacía de fábrica.
6. Nota en `tickets/done/2026-12-27-ofertas-pro-servidor-firma-y-campanas.md` con lo que falta hacer a mano: llave de compras dentro de la app, ofertas en App Store Connect y despliegue por Dan.

## Qué NO hay que tocar

- No despliegues. No configures App Store Connect. No crees secretos.
- No cambies `LIVEACTIVITY_CORREO_CANAL` ni otras banderas.
- No toques la app.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Pruebas y tipos de `gateway/` en verde, incluidas las nuevas.
- Sin campañas configuradas, `/config` no ofrece ninguna.
- El contrato queda escrito para la pieza de la app.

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

## Paso 0

Decidido por la sesión, sin consultar (modo nocturno; todo es reversible y nada está desplegado):

- **Sesión:** App Attest (`requireSession`), como la IA. No pide cuenta de Yala, porque quien compra Pro puede no tenerla.
- **Fechas:** días de calendario con los dos extremos incluidos, no instantes. «Hasta el 6 de enero» vale igual en todos los
  países; el servidor da margen de husos (UTC+14 a UTC-12).
- **Producto y oferta** los pone la campaña; la app solo manda la campaña y una transacción suya, que es obligatoria.
- **Momentos:** página de Pro y aviso del Panel, los dos de la propuesta B que eligió Jürgen.
- **Campañas programadas:** se publican en `/config` antes de empezar, para que la app llegue a tiempo.
- **Sin llave:** 503 con un código propio. **Fuera de campaña:** 403 con otro. Se reusan los tipos de error que ya existen.
- **Límite de peticiones** dentro de `ofertasPro/`, para no tocar `policy.ts`, que está fuera de `toca:`.
