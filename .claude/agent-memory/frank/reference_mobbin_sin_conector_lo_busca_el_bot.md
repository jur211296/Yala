---
name: mobbin-sin-conector-lo-busca-el-bot
description: Si la sesión no tiene el conector de Mobbin ni sesión en mobbin.com, el bot de Frank busca las pantallas con el suyo; se pide una vez con lo que se necesita
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Mobbin sin conector: lo busca el bot"
---

El 2026-12-30, en la Mini, `ToolSearch` no traía Mobbin y Chrome «Browser 2» no tenía sesión en mobbin.com. Se preguntó con
`preguntar-bot` dando los patrones buscados, y el bot dejó 8 imágenes con enlace, app y descripción en
`~/Claude/flota/tmp/`. Jürgen pidió no cambiar de Chrome, no reconectar el conector y no sustituir Mobbin por otra galería.

**How to apply:** pide de entrada los patrones concretos (6-8) y sigue con el código mientras llega. Mira cada imagen antes de
citarla. Ver [[sembrar-un-caso-exacto-en-el-simulador]].

Sin sesión también sirven sus páginas públicas `mobbin.com/explore/mobile/screens/<categoría>` (`select`, `transfer-send-money`,
`order-detail`, `audio-video-recorder`, `favorite-pin`, `add-create`): unas 20-30 pantallas por categoría, con la app debajo.
