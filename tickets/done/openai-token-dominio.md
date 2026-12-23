---
id: openai-token-dominio
status: done
priority: medium
area: "web, integraciones"
created: 2026-12-23
updated: 2026-12-23
card: YAL-731
source: "encargo de Jürgen: postulación de Yala a la tienda de plugins de ChatGPT"
---

# OpenAI: token de dominio en yala-app.pe y descripción sin «free»

OpenAI pide probar que yala-app.pe es nuestro y avisa de que la descripción del plugin no puede hablar de precios.

## Resolución (2026-12-23)

- `Web/public/.well-known/openai-apps-challenge` lleva el token en texto plano, sin salto de línea final. Entra por dos PR: uno contra `1.0`, que es la rama que Vercel publica, y otro contra `2.4`, para que el archivo no se pierda al mergear la 2.4.
- `longDescription` de `mcp/openai-plugin/plugin.json` dice «a Yala account» en vez de «a free Yala account». La página de la postulación se regeneró con `generar.py`.

## Después del merge en `1.0`

1. Comprobar que `https://yala-app.pe/.well-known/openai-apps-challenge` responde 200 con el token.
2. Pulsar «Verify» en el formulario de OpenAI y pegar allí la descripción larga nueva.
