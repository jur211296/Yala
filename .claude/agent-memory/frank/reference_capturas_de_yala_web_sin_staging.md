---
name: capturas-de-yala-web-sin-staging
description: Capturas de antes/después de Yala web sin staging ni gasto — Worker real con los fakes de las pruebas, IA de mentira y Chrome headless por CDP
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Capturas de Yala web sin staging"
---

El repo no trae arnés de capturas para `webapp/` (medido el 2026-12-18). El que armé en la parte 9 de la IA web está
en `~/Claude/entregas/2026-12-18-web-app-ia-4-insights-y-sugerencias/arnes/` (Max):

- `servidor.ts` (correr con `npx vite-node` desde `webapp/`, `DIST=<vite build --outDir …> PUERTO=8799`): `createApp` con
  `FakeSupabase`, datos de `test/ia/insights-datos.ts`, login social del fake y un proxy HTTP que pone las cookies. La IA
  es un stub por tarea (`MODO=free` da el 403 de Pro) y las RPC `web_*` contestan `upsert` para que «guardar» funcione.
- `capturar.mjs <puerto> <dir> '<plan JSON>'`: Chrome headless con `--remote-debugging-port` y CDP por el `WebSocket` de
  Node (sin playwright). Pasos con `url`, `clic` (texto del botón), `js`, `scroll` (selector), `ancho` (390 = móvil).

**Cuidado:** el reloj del fake es el 15-ene-2027 y el navegador usa la fecha real: el chip del período del Panel puede
decir otro mes que las cifras. No afecta a lo que se captura del servidor.

Versión más completa (lote del conciliador, 18-dic, Max): `~/Claude/entregas/2026-12-18-lote-web-conciliador-pro-saldo-grupos-boleta/arnes/`.
Añade un grupo de mentira (`GATEWAY_GROUPS` lector y `GATEWAY_GROUPS_WRITER` que tarda y falla), la D1 en memoria con la
migración 0011 (`MODO=usado` gasta la gratis del conciliador, `MODO=pro` da Pro), el tema por `localStorage`
(`yala-web-tema`) y en `capturar.mjs` el paso `jsTras` (js DESPUÉS de los clics, para llenar una hoja ya abierta).
`node --experimental-strip-types` no sirve: `test/fakes.ts` usa parámetros de constructor con `private`; va con `vite-node`.

Última versión (candados Pro, 20-dic, Max): `~/Claude/entregas/2026-12-20-web-candados-pro-iphone-qr-enlace/arnes/`.
`servidor.mts` (extensión `.mts`: con `.ts`, `npx tsx` lo compila a CJS y falla por el `await` de arriba), `IA_GRATIS=1`
contesta 403 `requiere_pro` a toda `/api/ia/*`, `plan.py <prefijo> [390]` genera el plan de los seis candados en claro,
oscuro o celular, y `capturar.mjs` acepta URL absolutas (sirve para `astro dev` y producción). Al cambiar de tema,
`sessionStorage.clear()` + `location.replace`: una hoja abierta en el paso anterior volvía a salir abierta.

Versión para las piezas del rediseño (28-dic, Mini): `~/Claude/entregas/Yala--web-rediseno-01-base/arnes/`. `lote.mjs
<puerto> <dir>` saca doce pantallas en claro y oscuro a 1440, 900 y 390 px (~2,5 min, en segundo plano) y dice el ancho de
desborde de cada una; `extra.mjs`, las hojas y las pestañas. En la Mini pide `CHROME=` con el `chrome-headless-shell` de la
caché de Playwright. Las capturas «después» de la pieza 1 son el «antes» de las piezas 2 a 14.

**Con lo escrito guardado de verdad (29-dic-2026, YAL-849, Max):** `~/Claude/entregas/Yala--paridad2-registros/arnes/`. Su
`servidor.mts` usa `webapp/test/paridad2-registros/nube.ts`, que imita las funciones de registros sobre las tablas del fake: editar,
deshacer y borrar se ven en la lista y en las cifras. `node plan.mjs p` recorre un flujo entero y lee el resultado del DOM. Los
arneses anteriores contestan «upsert» sin guardar, así que ahí un guardado roto pasa por bueno. Solo funciona desde `webapp/`.

Con guiones de verdad (30-dic, Mini): `~/Claude/entregas/Yala--paridad3-nuevo-registro/arnes/`. `cdp.mjs` da `clic`, `pon`, `tecla`,
`archivos` (sube fotos y PDF) y `foto`; `FALLA=2` hace fallar la segunda lectura de IA una vez por arranque del servidor; `w.mjs`
repite lo principal en WebKit.

**Con pagos planificados y un grupo (30-dic-2026, YAL-872, Mini):** `~/Claude/entregas/Yala--paridad3-pagos-cuotas/material/arnes/`. Guarda
los pagos sobre las tablas del fake, sube fotos a un Storage de mentira y crea el gasto en el grupo; `SIN_SQL=1` contesta como si `web9_23`
no estuviera aplicada. Las direcciones de la web son `/pagos`, `/cuotas`…, sin `/app`.

**Con teclas y hojas (30-dic-2026, YAL-864, Max):** `~/Claude/entregas/Yala--paridad3-registros-filtros/arnes/`. `plan.mjs` pulsa atajos,
escribe en campos de React y busca los botones dentro de la hoja de arriba (`enHoja`). El `clic` por texto de los planes anteriores coge
el primer botón de la página: con una hoja abierta pulsó una fila de la lista de detrás y pareció que la hoja se cerraba sola.

**Con metas, etiquetas y categorías que se guardan (30-dic-2026, YAL-871, Max):** `~/Claude/entregas/Yala--paridad3-metas-categorias/arnes/`.
`ir.sh <antes|despues> <dist> [puerto] [VAR=1…]` enciende el Worker, captura y lo apaga; `PLAN='[…]'` cambia el guion; `SIN_METAS=1 SIN_CUENTAS=1`
deja la cuenta vacía. Ajustes es `/configurar`. Si el paso anterior dejó una hoja abierta en la misma dirección, vuelve a salir: limpia
`sessionStorage` y pasa por otra dirección.

**Con las notificaciones de Ajustes (30-dic-2026, YAL-876, Max):** `~/Claude/entregas/Yala--paridad3-estadisticas-reportes/arnes/`. `servidor.mts`
contesta `/api/alertas/listar` con un resumen semanal: el fake no tiene esa lista y sin eso la hoja sale con error. `ir.sh <dist> <plan.json>`.

**Con preferencias guardadas y tasas de varios días (30-dic-2026, YAL-881, Max):** `~/Claude/entregas/Yala--paridad3-panel-cifra/arnes/`.
`ir.sh <dist> <plan.json> [TASAS=1] [SIN_SQL=1] ['PREFS={"clave":"valor"}']` siembra preferencias del iPhone, guarda de verdad las que cambia la
página y pasa el cursor por una gráfica con `PointerEvent`. Al marcar un filtro y pulsar «Aplicar» hacen falta dos pasos: en el mismo `js`,
React aún no repintó y se aplica sin nada.

**Con registros sin cuenta y la hoja de salud (30-dic-2026, YAL-893, Max):** `~/Claude/entregas/Yala--paridad3-salud-financiera/arnes/`.
`ir.sh <dist> <plan.json> [TASAS=1] [HUERFANOS=1] [COMIDA=1] [VACIA=1] [SIN_SQL=1]`: mueve de verdad los registros sin cuenta, guarda el
límite de un presupuesto y `VACIA=1` deja la cuenta sin presupuestos ni pagos. Tras cambiar un plan, mira que ningún paso herede una hoja
abierta: `history` la guarda y sale apilada con la siguiente.

**Con el alta entera y una cuenta vacía (30-dic-2026, YAL-882, Max):** `~/Claude/entregas/Yala--paridad3-navegacion-bienvenida/arnes/`.
`ir.sh <dist> <plan.json> ALTA=1` entra como quien nunca tuvo cuenta y escribe en `servidor.log` las cuentas y preferencias que guardaría;
`NUEVA=1` es una cuenta completa sin nada y `SIN_CUENTAS=1`, con registros y sin cuentas. Los valores del tema son `claro` y `oscuro`, no `light`.

**Con la letra del navegador al doble y los temas (31-dic-2026, YAL-883, Max):** `~/Claude/entregas/Yala--paridad3-perfil-ajustes/arnes/`. `ir.sh <dist>
<plan.json> LETRA=32` abre Chrome con `defaultFontSize` 32; `MODO=pro` da Pro y `SIN_SQL=1` contesta como si no estuviera ninguna función nueva. Pone
una foto en un `input type=file` con `DataTransfer`, sin selector del sistema.

**Con IA conectadas y el resumen automático (31-dic-2026, YAL-884, Max):** `~/Claude/entregas/Yala--paridad3-avisos-ia/arnes/`. `ir.sh <dist>
<plan.json> MODO=pro 'PREFS={"aiInsightsConsentAccepted":"true","aiInsightsConsentVersion":"9"}'`: sin esas dos preferencias no hay permiso y la IA no
sale sola. `SIN_MCP=1` quita el conector y `CODIGO=1` pone el código de Gmail. `<dist>` es la carpeta con `index.html`: con `vite build` a secas es
`dist/client`, y con `dist` todas las capturas salen iguales («te redireccionó demasiadas veces»).
