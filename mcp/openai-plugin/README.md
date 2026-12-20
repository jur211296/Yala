# Plugin de Yala para ChatGPT (paquete de OpenAI)

Paquete para postular Yala a la tienda de plugins de ChatGPT, en el formato «Agent Plugins» que OpenAI pide hoy.
**No se ha enviado.** El envío lo hace Jürgen en https://platform.openai.com/plugins. El material para decidir y
copiar está en `docs/propuestas/postulacion-tienda-chatgpt/`.

## Qué trae

| Fichero | Qué es |
|---|---|
| `plugin.json` | Manifiesto: ficha en inglés (`extensions.com.openai.interface`), 5 casos positivos y 3 negativos (`review.test_cases`), notas de versión (`publication.release_notes`) |
| `mcp.json` | El conector de producción `https://mcp.yala-app.pe/mcp`, con OAuth y registro dinámico de clientes (`client.mode: dcr`) |
| `skills/` | Tres skills en inglés: gasto del mes, presupuestos y pagos recurrentes. OpenAI exige al menos una skill en el ZIP |
| `assets/` | Copias del icono de la app: `logo.png` y `logo-dark.png` a 512 px, `icon.png` e `icon-dark.png` a 128 px. Cuadrados, PNG |

Los iconos salen de `Yala/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png`, que no se toca.

## Antes de subir

1. Graba el video de demostración y pon su enlace público en `review.demo_recording_url`. Hoy está vacío a
   propósito: así el validador frena la subida hasta que exista el video.
2. Si se decide limitar países, añade `publication.countries` (códigos ISO en mayúsculas). Sin el campo, OpenAI
   aplica su segmentación por defecto.
3. Arma el ZIP con estos ficheros en la raíz:

   ```bash
   cd mcp/openai-plugin && zip -r ~/Desktop/yala-openai-plugin.zip plugin.json mcp.json skills assets
   ```

Las credenciales del revisor **no van en el ZIP**: se escriben en el panel, en «Review information → Review details».

## Lo medido el 20-dic-2026

- Metadatos OAuth de producción: `registration_endpoint` presente (registro dinámico), PKCE `S256`,
  `authorization_response_iss_parameter_supported: true`, `client_id_metadata_document_supported: false`.
- `POST /mcp` sin token da 401 con `WWW-Authenticate` y `resource_metadata` →
  `/.well-known/oauth-protected-resource/mcp`.
- Las vueltas de ChatGPT (`https://chatgpt.com/connector_platform_oauth_redirect` y
  `https://chatgpt.com/connector/oauth/{id}`) ya están permitidas en `mcp/src/authorize.ts`.
- Cada herramienta declara `readOnlyHint`, `destructiveHint` y `openWorldHint` explícitos (`mcp/src/server.ts`).
- `/.well-known/openai-apps-challenge` da 404 en `mcp.yala-app.pe` y en `yala-app.pe`: falta publicar el token.
