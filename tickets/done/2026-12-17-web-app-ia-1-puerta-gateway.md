---
id: 2026-12-17-web-app-ia-1-puerta-gateway
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
card: YAL-578
source: encargo 2026-12-17-web-app-ia-1-puerta-gateway (parte 6 de 9 de Yala web: la primera de IA)
---
# Yala web IA 6/9: la puerta de IA en el gateway y en el Worker

La web ya puede pedir tareas de IA al gateway con su propia sesión, sin App Attest ni StoreKit, con el plan de la cuenta
y su cuota. Todavía no hay pantallas ni rutas propias: las partes 7 a 9 las conectan sobre esta puerta.

## Qué quedó

- **Gateway** (`gateway/src/web/aiGateway.ts`, clase `WebAIGateway` en `src/worker.ts`): entrada interna, sin ruta
  pública, alcanzable solo por el service binding `GATEWAY_WEB_AI`. Exige token `yala_web` (otro rol → `role`, la web
  renueva una vez), lee Pro/Free de `account_entitlements` (D1) y cuenta en el cubo `sub:<id>` con la política de siempre,
  aplicada también con `ENFORCE = "observe"`. Lista cerrada de 14 tareas, nombradas siempre por cabecera.
  - `runChatTask(token, { task, body, timeZone? })` y `runTranscriptionTask(token, { task, audio, mimeType, language?,
    prompt? })` devuelven `{ ok, status, body }` o `{ ok: false, error, detail }`.
  - El trabajo lo hace el núcleo de `/v1/*`, ahora separado en `runChatCompletion` / `runAudioTranscription`
    (`ai/handler.ts`): mismo proveedor, reembolso si el proveedor falla, nota de voz que cuenta una vez y registro de uso.
    Las rutas del iPhone resuelven su sesión de App Attest y llaman a ese núcleo igual que antes.
  - Interruptor `WEB_AI_GATEWAY`: `on` en staging, `off` en producción (encenderla es de Jürgen).
- **Worker web** (`webapp/src/worker/ia.ts`, `handleIA` en `app.ts`): binding `GATEWAY_WEB_AI` en los dos entornos, mapa
  `RUTAS_DE_IA` (vacío) por dirección exacta `/api/ia/…`, cada ruta con su alcance (viva/completa), tipo de cuerpo
  (JSON o audio) y tope. Errores: `pro_required` 403, `rate` 429, `too_large` 413, `invalid` 400, `disabled`/`upstream` 503.

## Pruebas

- `gateway/test/web-ai-gateway.test.ts` (21): rol, plan, cubo compartido, cuota en observe, reembolso, nota de voz,
  lista cerrada, forma y tope, y que `/v1/*` sigue pidiendo su sesión y su cubo de dispositivo. Mutantes (sin la cuota
  forzada, sin el rol, con el cubo del `sub` pelado): rojos.
- `webapp/test/ia/puerta.test.ts` (24): despachador, alcance, cuerpo y tope, renovación compartida, errores a HTTP y
  bindings. Mutantes (sin renovación, sin alcance): rojos.

## Despliegue (Dan)

1. Gateway primero (staging y luego producción) con `WebAIGateway`: sin esa clase, el binding de la web no resuelve.
2. Después, la web (`npm run deploy:staging`; producción con `npx vite build && npx wrangler deploy --env production`).
3. Sin SQL ni migraciones.

## Fuera

- Las rutas y pantallas de IA de la web (partes 7 a 9).
- Encender `WEB_AI_GATEWAY` en producción.
