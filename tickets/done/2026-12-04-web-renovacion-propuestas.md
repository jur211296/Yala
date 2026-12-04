---
id: 2026-12-04-web-renovacion-propuestas
status: done
priority: medium
area: "web"
created: 2026-12-04
updated: 2026-12-04
source: "Encargo de Jürgen (4-dic): renovar la web con más de una propuesta por sección"
cards:
  - tablero-renovar-la-web-de-yala-propuestas-por-se-z5ne
---

# Renovar yala-app.pe: propuestas por sección

Jürgen pidió renovar la web: añadir lo nuevo, quitar lo menos importante y enfocar lo más poderoso, con más de una
propuesta y cada parte de la web por separado. Esta sesión propone y no implementa.

## Qué se entregó

- Auditoría de la web de hoy con capturas reales (escritorio y teléfono, oscuro y claro), tomadas levantando una copia de
  `Web/` en local sobre `origin/2.3.1`.
- 13 secciones con 38 alternativas en maqueta: el hilo de la portada, hero, funciones, Yala IA y Tu IA, Compartido, la
  Bandeja y el correo del banco, precios, privacidad, ayuda, navegación y pie, invitación, páginas por función, y Yala en el
  navegador con el cierre. Cada una dice qué se añade, qué se quita, cómo se enfoca, su tamaño y qué cuesta en los 11 idiomas.
- Un orden sugerido en seis lotes.
- Todo en `docs/web-renovacion-2026-12/` (`README.md`, `index.html`, `capturas/`, `maquetas-png/` y `fuente/`) y en el
  artifact público <https://claude.ai/artifact/Pvow3QERtqhX4W27JqSCiV>, donde Jürgen marca su elección por sección.

## Qué queda

La implementación depende de lo que elija Jürgen. Cuando elija, cada lote del orden sugerido va con su propio ticket y card.
Ninguna línea de `Web/` cambió.

## Encontrado

- La página de ayuda no se lee en tema claro: `tickets/backlog/2026-12-04-web-ayuda-ilegible-en-tema-claro.md`.
- El ticket `2026-11-20-web-promete-beneficios-pro-que-la-app-no-tiene` apunta a claves que no se pintan. Las que se ven son
  `v3ProDesc`, `faq7A` y `supportTopic4Text`. Detalle en el `README.md` de la carpeta.
