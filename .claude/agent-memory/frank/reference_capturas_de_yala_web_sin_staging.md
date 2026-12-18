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
