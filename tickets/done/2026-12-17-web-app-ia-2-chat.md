---
id: 2026-12-17-web-app-ia-2-chat
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
card: YAL-579
source: encargo 2026-12-17-web-app-ia-2-chat (parte 7 de 9 de Yala web: el chat de Yala IA)
---
# Yala web IA 7/9: el chat de Yala IA

La web tiene su pantalla de Yala IA: la persona pregunta por sus finanzas y Yala IA contesta leyendo sus datos de la nube
(`chat.explore` en el gateway), con preguntas sugeridas y avisos claros cuando la cuenta no es Pro o se acabó el cupo.

## Qué quedó

- **Worker** (`webapp/src/worker/ia.ts`, dos líneas de `RUTAS_DE_IA`; `app.ts` sin cambios):
  - `POST /api/ia/chat` `{ mensajes: [{ rol: "usuario"|"yala", texto }], idioma, zona }` → `{ respuesta }`. Valida 1–60
    mensajes, textos de 1–2000 caracteres, el último de la persona; tope 32 KB. Al modelo van los últimos 12 turnos y
    un prompt de sistema con las reglas del asistente del iPhone que no dependen de su JSON grande, más un JSON corto
    (divisa principal, hoy, zona). La zona del iPhone manda; si no hay, la del navegador.
  - `POST /api/ia/sugerencias` `{ idioma }` → `{ sugerencias, origen: "ia"|"local" }`. `chat.suggestions` con las
    categorías y subcategorías de gasto. Sin categorías no gasta llamada; con cupo agotado, fallo o JSON roto, lista
    vacía y `local` (la página pone 4 traducidas). El 403 de plan pasa tal cual.
- **Página**: sección `/ia` (nube completa) en la barra lateral y en «Más», en lugar de «Yala IA · Pronto».
  `ChatIA.tsx` + `chat-ia.css`: estado vacío con saludo y preguntas sugeridas, burbujas, «Pensando…» accesible,
  respuestas con párrafos, listas y negritas (sin HTML crudo), «Nueva conversación», aviso de Pro (sin botón de compra:
  se activa en el iPhone), límite del día, ráfaga y no disponible con «Reintentar». Historial en la memoria de la
  pestaña. «Ocultar montos» difumina las cifras en negrita. Textos en `i18n/areas/ia.ts` (16 idiomas).
- Diseño con referencias de Mobbin: Mailchimp Analytics AI (vacío con chips) y Pi (burbujas y barra de entrada).

## Pruebas

- `webapp/test/ia/chat.test.ts` (22): tarea, zona, prompt y recorte de turnos; entradas vacías, rotas o pasadas de tope
  (400/413); 403 plan y prueba agotada; 429 día y ráfaga; respuesta sin texto (503); cuenta «solo Grupos» (409);
  sugerencias de la IA, respaldo local y 403; piezas puras. Mutantes (sin el paso del 403 en sugerencias, sin el
  recorte de turnos): rojos.
- `webapp`: typecheck, 1570 pruebas y `vite build` en verde.

## Riesgos y fuera

- Con `AI_CLOUD_EXPLORE_ROLLOUT_PERCENT` a 0 en el gateway, `chat.explore` sale sin herramientas y, como la web no manda
  el JSON grande del iPhone, contestará que no tiene el dato. Para probarla de verdad hace falta el interruptor encendido
  en staging.
- Sin despliegue: el chat sale con `WEB_AI_GATEWAY` encendido en el gateway (staging `on`, producción `off`) y el Worker
  web desplegado. Sin SQL ni migraciones.
