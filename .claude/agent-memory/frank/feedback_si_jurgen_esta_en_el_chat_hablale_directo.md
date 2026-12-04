---
name: si-jurgen-esta-en-el-chat-hablale-directo
description: En una sesión lanzada, si Jürgen escribe él mismo en el chat, se le habla y se le pregunta directo, no por preguntar-bot.
metadata:
  type: feedback
  indice: raiz
  titulo: "Si Jürgen está en el chat, háblale directo"
---

Cuando Jürgen aparece en el chat de la sesión, los pasos y las preguntas van a él en la respuesta, no por
`preguntar-bot`. El bot es para cuando él no está delante.

**Why:** 2026-11-05, QA en su iPhone: seguía mandando los pasos del iPad por el bot mientras él tocaba
Device Hub y me escribía; dijo «habla conmigo, no con el bot».

**How to apply:** un mensaje suyo directo (no un `decirle` del bot) = está delante; contesta ahí con
pasos numerados hasta que deje de escribir. Relacionado: [[device-mcp-lo-enciende-jurgen]].
