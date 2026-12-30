---
name: capturar-una-hoja-de-la-webapp-aislada
description: Para el antes y el después de una hoja de Yala web sin sesión ni staging, montar el componente solo con Vite desde el scratchpad, con fetch falso, y capturar con playwright-core
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Capturar una hoja de la webapp aislada"
---

Una hoja de `webapp/src/client/app/` (Importar, Conciliador…) se captura sin sesión de Supabase: un `entrada.tsx` en el
scratchpad espera `loadTexts()`, importa el componente por ruta absoluta y sustituye `window.fetch` para `/api/*`.

Tres trampas del 29-dic-2026:
- Vite no arranca con una config fuera del repo si la empaqueta: `npx vite --config <ruta> --configLoader native`, con alias de
  `react` y `react-dom` a `webapp/node_modules`.
- Sin `locale: "es-PE"` en el contexto de Playwright, la página sale en inglés y además lee las fechas como mes/día.
- Para la captura entera, quitar `max-height` y `overflow` de `[role=dialog]` y subir la ventana a su `scrollHeight`.

**Why:** `npm run test:e2e` va contra staging y no enseña un estado raro a pedido; así, el antes y el después salen con los mismos
datos en un minuto.

**How to apply:** en cualquier cambio visual de una hoja de la web. Relacionado: [[verificar-html-y-pdf-con-chromium-de-playwright]].
