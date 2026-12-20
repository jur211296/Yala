# Postulación de Yala a la tienda de plugins de ChatGPT

Preparada el 20-dic-2026 (card YAL-627). **No se ha enviado nada ni se ha publicado ningún token**: el envío lo hace
Jürgen en `https://platform.openai.com/plugins` → «Upload new or existing plugin».

**Página para decidir y copiar** (artifact, privado: la organización de claude.ai no permite compartir con enlace):
https://claude.ai/artifact/XXRCnEfQKwoxhZdHYSPvLr

| Fichero | Qué es |
|---|---|
| `index.html` | Fuente del artifact, **generada**: no se edita a mano |
| `plantilla.html` | La página, con `__DATA__` y `__ICON__` por rellenar |
| `generar.py` | Rellena la plantilla con `mcp/openai-plugin/plugin.json`, `mcp.json` y el icono: `python3 docs/propuestas/postulacion-tienda-chatgpt/generar.py` |

El paquete del plugin está en `mcp/openai-plugin/` (su README explica cómo armar el ZIP).

## Lo que cambió en OpenAI

Ya no hay un formulario campo a campo: se sube un ZIP en formato «Agent Plugins» (`plugin.json`, `mcp.json`, al
menos una skill y `assets/` en la raíz). La ficha, los casos de prueba, el enlace del video y las notas de versión
van dentro de `plugin.json`, en `extensions.com.openai`. Las credenciales del revisor se escriben aparte en el panel.

## Decisiones abiertas (recomendación primero)

1. **Cuenta demo sin 2FA.** A: acceso de revisor con correo y contraseña en el conector de producción, solo para
   correos en una lista guardada como secreto (como la «Cuenta de prueba» de staging). B: cuenta de Google dedicada
   (Google suele pedir un código en un acceso nuevo; frágil). C: correo y contraseña para todos los usuarios (semanas
   de trabajo, decisión de producto). Apple queda descartado: toda cuenta nueva exige 2FA.
2. **Token de dominio.** A: fichero estático en `Web/public/.well-known/openai-apps-challenge` (PR contra `1.0`).
   B: servido por el conector (código del servidor y despliegue).
3. **Países.** A: todos (no declarar `publication.countries`). B: Perú y Latinoamérica. C: solo Perú.
4. **Identidad.** A: el mismo titular que en la App Store. B: individual. C: empresa.

## Lo medido (20-dic-2026)

- Metadatos OAuth de producción: registro dinámico, PKCE S256, `iss` en la respuesta, CIMD apagado.
- `POST /mcp` sin token: 401 con `WWW-Authenticate` y `resource_metadata`.
- Vueltas de ChatGPT permitidas en `mcp/src/authorize.ts`. Anotaciones explícitas en `mcp/src/server.ts`.
- `/en/privacy/`, `/en/terms/`, `/en/support/`, `/en/features/your-ai/` y la portada dan 200.
- `/.well-known/openai-apps-challenge`: 404 en `mcp.yala-app.pe` y en `yala-app.pe`.
- La herramienta de borradores se ofrece a toda conexión de producción (la cola está enlazada); no depende de una
  casilla del usuario.

## Fuentes

- https://developers.openai.com/apps-sdk/deploy/submission
- https://developers.openai.com/apps-sdk/app-submission-guidelines
- https://developers.openai.com/apps-sdk/build/auth
- https://developers.openai.com/plugins/build/plugins
- https://developers.openai.com/plugins/deploy/submission-errors

No confirmado en ninguna fuente: documentos y plazo de la verificación de identidad, plazo de la revisión, países
disponibles, si `yala-app.pe` cuenta como dominio padre elegible, si un caso negativo admite comportamiento esperado,
si una herramienta que crea borradores puede llevar `destructiveHint=false`, y si los nombres de herramientas en
español afectan a la revisión. Además, las guías dicen que las justificaciones de anotaciones ya no hacen falta y el
validador final las lista como requeridas: están preparadas en el artifact.
