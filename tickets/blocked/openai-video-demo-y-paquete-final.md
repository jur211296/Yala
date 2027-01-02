---
id: openai-video-demo-y-paquete-final
status: blocked
priority: high
area: "web, integraciones"
created: 2026-12-23
updated: 2026-12-23
card: YAL-739
source: "encargo de Jürgen: video demo y ZIP final para la tienda de plugins de ChatGPT"
---

# OpenAI: video demo de 90 s y ZIP final del plugin

El borrador del plugin en OpenAI solo espera el video. **El video no está grabado y no hay ZIP final.**

## Qué lo bloquea (medido el 2026-12-23)

1. ChatGPT web no tiene sesión en el Chrome de la Mini que usan las sesiones. Paso bloqueado: escena 2, y con ella de la
   3 a la 7.
2. Conectar Yala pide escribir la contraseña del revisor en producción. Lo hace una persona.
3. La app solo entra con Apple o Google y la cuenta demo es de correo y contraseña. Por eso el borrador real no se puede
   enseñar en la Bandeja del iPhone (escena 6) ni desconectar desde Ajustes (escena 8).

## Qué quedó hecho

- `docs/propuestas/postulacion-tienda-chatgpt/video/`: montador con los subtítulos del guion y los pasos que faltan.
  Probado en modo ensayo: 90,0 s, sin audio, H.264.
- Dos tomas del simulador con datos de ejemplo: el Panel y «Your AI» → desconectar. No son de la cuenta demo.

## Qué no se hizo, a propósito

- `review.demo_recording_url` sigue vacío y no existe `yala-openai-plugin-final.zip`: sin video, el portal lo rechaza.
- No hay PR contra `1.0`: no hay video que publicar. La URL prevista da 404.

## Qué decide Jürgen

Cómo se graban las escenas que la cuenta demo no permite. Opciones en la card.
