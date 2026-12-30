---
name: web-en-local-con-nube-que-guarda
description: Cómo recorrer Yala web de punta a punta sin staging — el Worker real con la nube falsa de las pruebas detrás de un servidor de 100 líneas, y Chromium headless; así salieron fallos que las pruebas no veían.
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Yala web en local con una nube que guarda"
---

Para ver un flujo que ESCRIBE en Yala web (importar, deshacer, el alta) sin sesión de staging:

1. `npx vite build --outDir <tmp>` (y otro build de la base para el «antes», ANTES de tocar nada).
2. Un script con `node_modules/.bin/vite-node --root webapp` que llama a `montar()` de
   `webapp/test/lote-web-conciliador-cuentas-grupos/montaje.ts`, reenvía `/api/*` a `browser.request` (con `Origin: BASE` y
   `Content-Length`) y, en `responder`, hace que cada `web_*` escriba en `supabase.tables`. `ahoraMs: Date.now()`.
3. `playwright-core` instalado en el scratchpad con el `chrome-headless-shell` de la caché de Playwright.

**Por qué:** el 30-dic-2026 (YAL-865) las 46 pruebas estaban verdes y el recorrido enseñó un campo de saldo de 0 px y un
«Creamos BCP» falso. Las cuentas archivadas y las categorías ocultas no llegan a la página (`/api/panel`, `/api/categorias`): eso
salió leyendo, no recorriendo, porque la siembra no las tenía. **Cómo aplicarlo:** siembra también lo archivado y lo oculto.
Ver [[verificar-html-y-pdf-con-chromium-de-playwright]].
