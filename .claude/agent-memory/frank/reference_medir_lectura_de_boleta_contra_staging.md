---
name: medir-lectura-de-boleta-contra-staging
description: Cómo medir qué devuelve receipt.photo (Dividir una boleta) con una frase, contra staging o, con un campo nuevo sin desplegar, contra OpenAI con la clave del banco.
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Medir la lectura de una boleta contra staging"
---

Medido el 30-nov-2026 (bug «Negro» por «Nero» del QA guiado de la 2.3 build 13).

- **Staging:** token con `POST /v1/attest/dev` y el secreto de `~/Secrets/yala-gateway/staging-dev-shared-secret`
  (cabecera `X-Yala-Dev-Tier: pro`), luego `/v1/chat/completions` con `X-Yala-Task: receipt.photo` y
  `X-Yala-Category: receipt`. El prompt se lee del Swift (`systemPrompt(currency:)`, literal multilínea) y la foto de
  ejemplo con ceviche es `Yala/Resources/Assets.xcassets/ExampleImages/example-receipt-es…png` (`sips -Z 1536`).
  Cada lectura ~3 s.
- **Un campo nuevo del esquema no se puede medir en staging antes de que Dan despliegue:** la fila es `strict` y
  `additionalProperties: false`. Se mide directo contra OpenAI con `~/Secrets/yala-gateway/openai-staging.key`, el
  modelo y los parámetros de la fila (`routes.ts`) y el esquema importado de `gateway/src/ai/schemas.ts` (Node 26 lo
  carga sin compilar). Pocas llamadas: la clave cobra del saldo de producción.
- Los scripts del 30-nov vivían en el scratchpad (`repro.mjs`, `repro-openai.mjs`); si hace falta otra vez, se
  rehacen en diez líneas con lo de arriba.

Relacionado: [[medir-miles-de-filas-en-la-nube-contra-staging]].
