---
name: capturar-la-web-de-yala-en-local
description: Cómo sacar capturas por sección de yala-app.pe (Web/) sin tocar Web/: copia en el scratchpad, astro dev y playwright-core con el Chromium de la caché; trampas medidas el 4-dic-2026.
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Capturar la web de Yala en local"
---

Para capturar `Web/` sin ensuciarla: `rsync` de `Web/` al scratchpad (sin `node_modules` ni `Screenshots`), `npm ci` y
`npx astro dev --port <p>` ahí. Capturas con `playwright-core` instalado en otra carpeta del scratchpad y
`executablePath` al `chrome-headless-shell` de `~/Library/Caches/ms-playwright/` (da captura por elemento, tema y móvil real,
que el binario a pelo no da). Ver [[verificar-html-y-pdf-con-chromium-de-playwright]].

- El tema se fija antes de cargar con `addInitScript` → `localStorage.theme = 'light' | 'dark'`.
- `astro dev` pinta su barra de desarrollo en las capturas: ocultar `astro-dev-toolbar` con un `addStyleTag`.
- Para captura por sección: ocultar `header.fixed` y `#sticky-cta`, o tapan el borde de cada sección.
- Las imágenes con `loading="lazy"` salen negras en una captura de página completa: recorrer la página con scroll antes.
- La invitación se arma con `?n=<grupo>&u=<quien invita>&m=<a,b,c>&s=<x>&c=<hex>`; `k=p` es la de persona.

Para el artifact de propuestas: `publish_files` con `index.html` + imágenes como ficheros, y `declare_capabilities` después
para la `db` del selector. Ver [[propuestas-como-artifact-visual]].
