---
id: 2026-12-15-mascota-chat-de-grupos
status: backlog
priority: low
area: grupos
created: 2026-12-15
updated: 2026-12-15
card: YAL-460
source: "Encontrado en la pieza 2 de la mascota (card YAL-448): el encargo dejó fuera el chat de Grupos y pidió ticket si necesitaba lo mismo."
---

# Mascota Yala IA en el chat de Grupos: el mismo avatar junto a sus mensajes

Card: [YAL-460](https://linear.app/yala-pe/issue/YAL-460).

La pieza 2 de la mascota puso a Yala IA como avatar junto a sus mensajes en el chat de Yala IA y la oreja al dictar.
El chat de Yala IA dentro de un grupo (`GroupAIChatView`) comparte la burbuja y el indicador de carga, pero el avatar
solo sale donde el chat lo pide, así que ahí sigue sin mascota. Lo mismo la captura de voz de Grupos
(`GroupVoiceCaptureView`) y el dictado de Dividir boleta (`DividirBoletaDictation`).

## Cómo

- `GroupAIChatView`: `.environment(\.chatMuestraAvatarYalaIA, appPreferences.muestraMascota(en: .ia))`.
- `GroupVoiceCaptureView` y `DividirBoletaDictation`: el título «Escuchando…» con `YalaIAEscuchaTitulo`.

## Hecho cuando

- Los mensajes de Yala IA en el chat de un grupo llevan el avatar, y sus dictados la mascota escuchando.
- Capturas de Yala Dev en claro, oscuro y texto grande.
