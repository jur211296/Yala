---
id: 2026-12-30-web-bloquea-su-propio-microfono
status: backlog
priority: high
area: "web, ai"
created: 2026-12-30
updated: 2026-12-30
source: Medido en Chrome al cerrar la paridad de la lectura con IA (YAL-867).
toca:
  - webapp/src/worker/headers.ts
---
# «Grabar» no funciona en la web: la propia web bloquea el micrófono

**Qué ve la persona.** En Nuevo registro › Voz, y en el chat de Yala IA, toca «Grabar» y sale «No hay permiso para usar el micrófono. Actívalo en tu
navegador o sube un audio.» Activarlo en el navegador no cambia nada. Subir un audio sí funciona.

**Causa, medida.** `webapp/src/worker/headers.ts` manda `Permissions-Policy: … microphone=()`, que prohíbe el micrófono también a la propia página. La
consola de Chrome lo dice: «Permissions policy violation: microphone is not allowed in this document.»

**Por qué no se arregló en YAL-867.** Es un ajuste de seguridad de la web y lo decide Jürgen.

**Decidido por Jürgen (30-dic-2026):** la opción 1. Solo la propia web puede pedir el micrófono.

## Opciones

1. **`microphone=(self)` (recomendada).** Solo la web de Yala puede pedirlo y el navegador pregunta a cada persona. Los sitios incrustados siguen sin él.
2. **Dejarlo como está y esconder «Grabar»**, con «Subir un audio» como única vía.

## Prueba de cierre

En Chrome y Safari, «Grabar» pide permiso, graba y lee la nota; al negarlo, sale el aviso de hoy.
