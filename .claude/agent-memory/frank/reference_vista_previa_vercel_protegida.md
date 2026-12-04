---
name: reference-vista-previa-vercel-protegida
description: La vista previa de Vercel de la web de Yala responde 302 al login; se lee con `vercel curl --deployment` sin depender de Chrome
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Vista previa de Vercel protegida"
---

Las vistas previas de los PR que tocan `Web/` (`yala-app-git-<rama>-jur211296s-projects.vercel.app`) están tras la
protección de Vercel: `curl` devuelve 302 y la extensión de Chrome puede no estar conectada.

Lo que funcionó el 2026-11-09 (CLI 54.2, sesión `jur211296`):

1. Copiar `~/Yala/Web/.vercel/project.json` al `Web/.vercel/` del worktree (está en .gitignore).
2. `vercel curl /privacy --deployment <url de la vista previa> -- -s -o fichero.html` desde `Web/`.
3. La URL sale de `gh api repos/jur211296/Yala/deployments` filtrando por `ref` → `statuses[0].environment_url`.

Para capturas del «después», el mismo commit compilado y servido en local (`.vercel/output/static` con
`python3 -m http.server`) + `agent-browser screenshot --full`. Jürgen sí abre la vista previa con su sesión.

**Preview para que Jürgen lo abra en el celular sin sesión (medido el 2026-12-04, CLI 54.2):**

1. `vercel link --yes --project yala-app --scope jur211296s-projects` y mover `.vercel/` a la RAÍZ del worktree: el
   proyecto tiene Root Directory `Web`, y `vercel build` desde `Web/` muere con «spawn sh ENOENT».
2. Desde la raíz: `PUBLIC_PREVIEW=1 vercel build --yes` y `vercel deploy --prebuilt --yes` (nunca `--prod`). Las ramas
   `encargo/**` no despliegan solas (`vercel.json`), así que el deploy por CLI es la única vía.
3. Dirección fija: `vercel alias set <url del deploy> yala-rediseno-preview.vercel.app`, repetido en cada tanda.
4. Enlace compartible oficial sin panel: `vercel api "/aliases/<alias>/protection-bypass" -X PATCH --input - <<< '{}'`
   devuelve una clave con `scope: shareable-link`; el enlace es `https://<alias>/?_vercel_share=<clave>`. Sigue valiendo
   al mover el alias a otro deploy. `curl -L` acaba en el login aunque funcione: se comprueba con cookies (`-c`/`-b`) o
   con `agent-browser`.
5. Verificar a ancho de celular: `agent-browser set viewport 390 844` + `open` + `eval` (scrollWidth, imágenes rotas).
   Un `<iframe>` no sirve contra Vercel: la web manda `X-Frame-Options: SAMEORIGIN`.

`vercel build` pisa `Web/dist` con el formato de Vercel: tras él, volver a `astro build` antes de servir `dist/` en local.
