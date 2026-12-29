---
name: servidor-de-ejemplo-con-el-worker-de-verdad
description: Para capturas y recorridos de Yala web, un servidor local con el Worker de verdad contra la nube falsa de las pruebas filtra y suma como producción; el servidor-maqueta.mjs da respuestas fijas.
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Yala web: servidor de ejemplo con el Worker de verdad"
---

`servidor-maqueta.mjs` (docs/web-app/…/herramientas) contesta siempre lo mismo: no sirve para ver un filtro, un período o
una cifra que cambia. El del lote 3 monta `world()` de `webapp/test/fakes.ts` (Worker real + PostgREST falso que ejecuta
los filtros) detrás de un `http` que sirve `dist/client`. Copia en la Max:
`~/Claude/entregas/2026-12-16-web-app-registros-filtros-y-busqueda/herramientas/` (`server.mts` y el recorrido `rec.mjs`).

- La más completa, con saldos iniciales, transferencias, tipo de cambio, grupos, tarjetas, préstamos y ventas, y con axe en
  el recorrido: la de `~/Claude/entregas/2026-12-16-web-app-cuentas-detalle-y-tarjetas/herramientas/`. El recorrido entero
  tarda unos 4 min: va en segundo plano.
- Para Grupos y Personas, con préstamos, un archivado y saldar de verdad (acepta POST): la de
  `~/Claude/entregas/2026-12-17-web-app-grupos-personas/herramientas/`. Recorrido de 2 min.
- Para Metas (tres metas, TREA, un uso, cumplida), con `SIN_PERMISO=1` para el estado sin lectura de `savings_goals`:
  `~/Claude/entregas/Yala--web-app-metas/herramientas/server.mts`. En la Mini, capturas con el Chromium headless de la
  caché de Playwright (`--lang=es-419 --accept-lang=es-419`; oscuro con `--blink-settings=preferredColorScheme=0`).
- Para la escritura directa (imita las funciones `web_*` de web6_01 y escribe en la nube falsa: Bandeja, cuentas,
  categorías, subcategorías y etiquetas): `~/Claude/entregas/2026-12-17-web-app-escritura-directa-4-cuentas-y-catalogos/herramientas/servir.ts`
  con `cap-antes.mjs`/`cap-despues.mjs`. Argumentos: `<raíz del worktree> <carpeta del build> <puerto>`.
- Para Cuotas con la RPC de adelantar (web8_02) imitada, y capturas CON CLICS en la Mini sin Playwright (CDP a mano con el
  `WebSocket` de Node 26 contra el `chrome-headless-shell` de la caché; `clic:Texto`, `js:…`, `oscuro`, idioma
  `es-PE`): `~/Claude/entregas/Yala-2026-12-18-cuotas-adelanto-parcial-web/herramientas/` (`server.mts`, `capturar.mjs`).
  Un botón solo con ícono se pulsa por `js:` y su `aria-label`: el clic por texto no lo encuentra.
- Para Pagos planificados (vencido, estimado, lunes y jueves, uno que empieza el mes que viene) con la fecha REAL en vez del
  reloj fijo, para que el Panel y el servidor digan el mismo mes: `~/Claude/entregas/Yala--paridad-pagos/arnes/` (Max). El
  «antes» necesita también los `*.json` de la raíz del repo junto a `webapp/`.
- Desde `webapp/`: `WEB=$PWD PORT=8802 npx vite-node <ruta>/server.mts` (`vite-node` ya viene con vitest). Con
  `node --experimental-strip-types` no arranca: `fakes.ts` usa propiedades de parámetro (medido el 2026-12-17, Node 26).
- El build de la página sale en `webapp/dist/client`, no en `dist/`: sirviendo `dist/` el servidor cae al primer GET.
- El reloj de `world()` es fijo (15-ene-2027): en Playwright, `page.clock.setFixedTime` con esa fecha, o «Hoy» no cuadra.
- El «antes»: `git archive HEAD webapp shared-core gateway mcp` a otra carpeta y otro puerto.
- La sintaxis de una consulta nueva se comprueba contra staging con la clave pública y sin sesión: responde `[]` si la
  acepta y 400 con el motivo si no. No prueba resultados, solo sintaxis y tipos.

Medido el 2026-12-16; lo de Cuotas, el 2026-12-18. Ver también [[verificar-html-y-pdf-con-chromium-de-playwright]].
