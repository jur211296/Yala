---
id: 2026-12-04-web-ayuda-ilegible-en-tema-claro
status: backlog
priority: medium
area: "web"
created: 2026-12-04
updated: 2026-12-04
source: "Encontrado al capturar la web para las propuestas de renovación (encargo 2026-12-04-web-renovacion-propuestas)"
cards:
  - tablero-web-la-pagina-de-ayuda-no-se-lee-en-tema-pzvk
---

# La página de ayuda no se lee en tema claro

En `yala-app.pe/support`, con el tema claro, los títulos de los temas de ayuda y de las dudas frecuentes salen en azul oscuro
sobre tarjetas azul oscuro. El texto secundario se ve gris sobre oscuro y apenas se lee.

Medido el 2026-12-04 en local sobre `origin/2.3.1`, en escritorio y en teléfono: el título de una tarjeta (`.bg-yala-slate h3`)
tiene color `rgb(15, 23, 42)` y su tarjeta tiene fondo `rgb(15, 23, 42)`. En tema oscuro el título es blanco y se lee.

Causa, leída en el código: `Web/src/styles/global.css` cambia `.text-white` a oscuro bajo `body.light`, pero las tarjetas de
`Web/src/components/SupportPage.astro` usan `bg-yala-slate`, que no cambia con el tema. No se comprobó si otras páginas que
usan `bg-yala-slate` tienen el mismo problema: hay que buscar todas las instancias antes de dar el arreglo por completo.

Captura: `docs/web-renovacion-2026-12/capturas/pag-soporte-escritorio-claro.jpg`.

## Qué hacer

Arreglo de estilos en `Web/`. Puede ir junto con quitar las promesas de Pro de más
(`tickets/backlog/2026-11-20-web-promete-beneficios-pro-que-la-app-no-tiene.md`). Un cambio en `Web/` que deba verse ya es un
arreglo urgente sobre `1.0` (`docs/FLUJO-RAMAS-Y-HOTFIX.md`): lo decide Jürgen.
