# Postulación de Yala al directorio de conectores de Claude

Preparada el 20-dic-2026 (card YAL-626). **No se ha enviado nada ni se ha aceptado ningún término**: el envío
lo hace Jürgen en `https://claude.ai/directory/manage` → «Enviar nuevo» → «Conector MCP».

**Página para decidir y copiar** (artifact público): https://claude.ai/artifact/VZcx9mbzqvciZVxfcAkWyt

| Fichero | Qué es |
|---|---|
| `index.html` | Fuente del artifact: checklist de los 7 pasos del portal con botón de copiar, textos de ficha con su conteo, confirmaciones, resumen de los términos y selector de decisiones |
| `ficha.json` | Los textos de ficha en inglés y español (lo que inyecta `index.html`) |
| `licencias/` | Los tres textos de licencia: A propietaria, B MIT, C Apache 2.0 |

## Lo medido (20-dic-2026)

- **Portal**, en solo lectura con la cuenta de Yala (0 envíos antes y después): 7 pasos — Origen, Contenido,
  Ficha, Probar y lanzar, Gestión de datos, Cumplimiento normativo, Revisar y enviar — y 6 casillas de política.
  La documentación habla de 10 pantallas y 7 reconocimientos: la séptima («API propia») es una pregunta del paso 5.
- **Límites del portal**: descripción breve 200, descripción 2000, hasta 5 categorías de 16, hasta 3 casos de uso.
  El slug no se puede cambiar tras enviar.
- **Producción**: `https://mcp.yala-app.pe/mcp` da 401 con `WWW-Authenticate` y `resource_metadata`; los metadatos
  OAuth publican S256, registro dinámico y `refresh_token`. Los callbacks de claude.ai y claude.com están permitidos
  en `mcp/src/authorize.ts`.
- **URLs públicas** en 200: `/privacy`, `/en/privacy/`, `/terms`, `/en/terms/`, `/support/`, `/en/support/`,
  `/funciones/tu-ia/`, `/en/features/your-ai/`, `/icon-192.png`. Contacto publicado: `admin@yala-app.pe`.
- **Sin favicon** en `mcp.yala-app.pe` (404): por eso la decisión del icono.

## Textos de ficha (conteo en caracteres)

| Campo | Inglés | Español | Límite |
|---|---|---|---|
| Nombre «Yala» | 4 | 4 | 100 |
| Descripción breve | 163 | 171 | 200 |
| Descripción | 1465 | 1452 | 2000 |
| Categorías | Financial Services, Productivity | — | 1 a 5 |
| Requisitos previos | 249 | 293 | — |
| Notas para revisores | 643 | 685 | — |

## Decisiones abiertas (recomendación primero)

1. **Licencia del plugin**: C Apache 2.0 (abierta, y excluye la marca «Yala»). A propietaria · B MIT. Solo hace
   falta si se postula también el paquete de plugin; cuando Jürgen elija se crea `mcp/plugin/LICENSE` y se ajusta
   `license` en `plugin.json` (hoy «Propietaria»).
2. **Icono**: A URL personalizada `https://yala-app.pe/icon-192.png`. B favicon servido desde el conector (código
   del servidor, otro encargo) · C sin icono.
3. **Qué postular**: A solo el conector ahora. B conector y paquete de plugin (pide repo público en GitHub,
   licencia e icono de 512 px o más) · C solo el plugin.
4. **Idioma de la ficha**: A inglés. B español · C inglés con una línea en español.
5. **Categorías**: A Financial Services + Productivity. B + Data & Analytics · C solo Financial Services.

## Fuentes

- Portal: https://claude.ai/directory/manage (leído el 20-dic-2026)
- https://claude.com/docs/connectors/building/submission · `/review-criteria` · `/authentication` · `/testing`
- https://claude.com/docs/directory/publish · https://claude.com/docs/plugins/submit
- Anthropic Software Directory Policy: https://support.claude.com/en/articles/13145358-anthropic-software-directory-policy
- Anthropic Software Directory Terms: https://support.claude.com/en/articles/13145338-anthropic-software-directory-terms
- No confirmado en ninguna fuente: costo de postular, ley aplicable de los términos, cuenta de prueba para fichas Community.
