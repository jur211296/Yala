---
name: capturas-de-la-web-desde-la-mini
description: El Chrome de Claude in Chrome puede ser el de otra máquina y no ve el localhost de la Mini; el antes/después de Yala web se saca con agent-browser contra un arnés local.
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Capturas de Yala web desde la Mini: agent-browser"
---

Medido el 2026-12-18 en la Mini (paridad web 8/9): Claude in Chrome estaba conectado al Chrome de otro equipo y
`localhost:<puerto>` daba «connection refused» con el puerto escuchando en la Mini. No es un fallo del servidor.

Lo que funcionó para el antes/después de Yala web, sin tocar staging:

- Un arnés con `npx vite-node` que monta el Worker de `webapp/` con el `FakeSupabase` de las pruebas y datos de muestra.
  `PUBLIC_URL` tiene que ser https: el arnés traduce el origen local al de `PUBLIC_URL` y reescribe `location`.
- El «antes», con el `dist` de un worktree desechable de `origin/2.4` (`git worktree add --detach`), en otro puerto.
  Se retira al cerrar con `git worktree remove`.
- `agent-browser` con `AGENT_BROWSER_SESSION` propio por lado, `set viewport 390 844` para móvil. Los clics, con los
  refs del `snapshot` (`find text … click` no respondía). Varios `Escape` seguidos sacan de Ajustes: la página queda
  en blanco; para cerrar una hoja, su botón «Cerrar».

Relacionado: [[dos-chrome-conectados-frena-el-artifact-publico]], [[reference-vista-previa-vercel-protegida]].
