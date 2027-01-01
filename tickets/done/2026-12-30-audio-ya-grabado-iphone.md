---
id: 2026-12-30-audio-ya-grabado-iphone
status: done
priority: low
area: "voice, share-extension"
created: 2026-12-30
updated: 2026-12-31
source: NUEVO-49 de `2026-12-29-paridad-a-la-app-registros-2`, opción C elegida por Jürgen (YAL-941).
---
# Usar un audio ya grabado en el iPhone: elegirlo o compartirlo a Yala

La hoja de voz ofrece «Elegir un audio», que abre Archivos, y Yala aparece al compartir una nota de voz desde otra app.
Los dos caminos leen el audio en la hoja de voz y terminan en la revisión de siempre.

## Lo que conviene saber

- **Un solo camino.** Elegido y compartido pasan por `leerCopia` en `VoiceRecordingView`, se convierten con
  `AudioCompartidoLogic` a lo mismo que graba la hoja (M4A, 16 kHz, mono) y siguen por `processAudio`: mismos borradores,
  cupo y permiso de IA.
- **Límites:** 2 minutos (como la web) y un audio por vez.
- **La extensión se fía poco:** iOS no abre un audio si su extensión no cuadra con el contenido; se reintenta sin ella.
- **La cola es `PendingAudio/`**, aparte de `PendingImages/`. Se vacía al leer, a las 24 h y en la purga del App Group.
- **El botón no sale** en la práctica guiada ni en la prueba de cortesía: ahí se aprende a dictar.

## Sin probar

Una nota de WhatsApp real en un iPhone y la transcripción de verdad: en el simulador la lectura de la IA es la fija de las
pruebas. El formato (OGG con Opus) sí se probó con un audio sintético.
