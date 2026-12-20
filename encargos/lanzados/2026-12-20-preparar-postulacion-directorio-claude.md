Yala
# Preparar la postulación de Yala al directorio de conectores de Claude

---
escrito: 2026-12-20
cierre: cierra-sola
esfuerzo: medium
card: YAL-626
release: no
toca: mcp/plugin/.mcp.json, mcp/plugin/.claude-plugin/plugin.json, mcp/plugin/README.md, mcp/plugin/LICENSE, docs/propuestas/postulacion-directorio-claude/, tickets/done/maquetas-preparar-postulacion-directorio-claude.md
---

## Contexto

Yala tiene un conector MCP para que el usuario consulte sus finanzas desde su IA. El conector de producción, `https://mcp.yala-app.pe/mcp`, ya responde con OAuth, y ya están publicadas la política de privacidad (con la sección «Tu IA»), los términos, la página de soporte y la guía «Conecta tu IA».

El 23-oct-2026 Jürgen pidió que Yala salga en los directorios oficiales de conectores (card YAL-348). El domingo 20-dic-2026 recordó: «También quiero que postulemos a la Store de plugins de ChatGPT y claude de una vez, se nos ha olvidado», y decidió: «Ambos en paralelo, con sus cards propias para que uno no retrase al otro» (decisión registrada con clave t2487u). Por eso YAL-348 se dividió en dos cards independientes:

- **YAL-626** (esta sesión): directorio de conectores de Claude.
- **YAL-627** (otra sesión, en paralelo): tienda de plugins de ChatGPT.

En `origin/2.4` existe un borrador del plugin de Claude en `mcp/plugin/`:
- `mcp/plugin/.mcp.json` apunta hoy al Worker de **staging** (`https://yala-mcp-staging.misty-surf-6866.workers.dev/mcp`).
- `mcp/plugin/.claude-plugin/plugin.json` declara `"license": "Propietaria"` y versión `0.0.1`.
- `mcp/plugin/README.md` lo describe como «borrador de la fase 0», no publicado.
- Tres skills: `skills/gasto-del-mes`, `skills/presupuesto`, `skills/recurrentes-a-revisar`.
- No hay archivo `LICENSE`.

Para contexto previo puedes leer (sin editarlos) `mcp/README.md`, `mcp/CONECTAR-TU-IA.md`, `mcp/RUNBOOK-produccion.md` y `tickets/done/claude-plugin-read-only-mcp-connector.md`.

Esta sesión **prepara** la postulación; **no la envía**. El envío en `https://claude.ai/directory/manage` y la aceptación de los términos del directorio los hace Jürgen después de revisar el material.

## Qué se pide

1. **Actualizar el borrador del plugin** `mcp/plugin/` para producción:
   - `.mcp.json`: que apunte a `https://mcp.yala-app.pe/mcp`.
   - `.claude-plugin/plugin.json` y `README.md`: quitar el estado de staging y dejarlos coherentes con producción (el README explica que el conector es de producción y que la postulación al directorio todavía no se ha enviado).
   - Comprueba que el JSON sigue siendo válido y, si el repo tiene una validación de plugin o de MCP, córrela.
2. **Revisar los requisitos vigentes** del directorio de conectores de Claude (portal `https://claude.ai/directory/manage`, guías y términos públicos de Anthropic). Cita la fuente de cada requisito y marca lo que no puedas confirmar.
3. **Textos de ficha completos**, listos para copiar (en español y, si el directorio lo pide o conviene, también en inglés), con el conteo de caracteres de cada uno:
   - nombre,
   - línea corta (máximo 200 caracteres),
   - descripción (máximo 2000 caracteres),
   - de 1 a 5 categorías,
   - casos de uso,
   - datos de contacto, soporte, privacidad y términos (usa las URLs públicas ya publicadas de Yala; verifica que responden).
4. **Checklist de las 10 pantallas del formulario** del portal, con la respuesta propuesta para cada una, y **los 7 reconocimientos**, incluido el de **transacciones / operaciones financieras**, con una nota de qué implica cada uno para Yala.
5. **Resumen práctico de los Directory Terms de Anthropic** para la revisión legal de Jürgen: obligaciones principales, tratamiento de datos, marcas, responsabilidad, terminación y cualquier punto que merezca atención. No aceptes los términos en nombre de Jürgen.
6. **Propuesta A/B/C para la licencia del plugin** (`LICENSE`): por ejemplo, licencia propietaria con todos los derechos reservados, una licencia abierta, u otra opción razonable, cada una con ventajas, riesgos y una recomendación. Prepara el texto de cada opción en la carpeta de la propuesta; **no crees todavía `mcp/plugin/LICENSE`**: se crea cuando Jürgen elija.
7. **Artifact visual interactivo de Claude** (HTML autocontenido; nunca solo Markdown ni PDF) con el checklist listo para copiar (botones de copiar por campo), los textos de ficha con su conteo, el resumen de los términos y un **selector de decisiones A/B/C** para que Jürgen elija (licencia y cualquier otra decisión abierta). Si diseñas vistas de ficha o preview del directorio, usa **Mobbin** como referencia y guárdalas en la carpeta de la propuesta. Publícalo y deja el enlace en la card YAL-626 y en el PR.
   - Fuente del artifact en `docs/propuestas/postulacion-directorio-claude/`.
   - Nota de cierre en `tickets/done/maquetas-preparar-postulacion-directorio-claude.md`.

## Qué NO hay que tocar

- **No envíes ningún formulario** ni postules en nombre de Jürgen, y no aceptes los términos del directorio.
- **No despliegues** a Cloudflare, Supabase ni CloudKit Producción.
- **No toques el código del servidor MCP** (`mcp/src/`, `mcp/wrangler.toml`, pruebas) **ni el código Swift** de la app.
- No toques `mcp/openai-plugin/` ni el material de la postulación a ChatGPT (card YAL-627, otra sesión).
- No modifiques las skills salvo que sea imprescindible; si lo fuera, dilo en el cierre sin cambiarlas.
- Solo se escriben los archivos de `toca:` (y los índices generados que el cierre exige).

## Reglas de trabajo

- Commits y PR **sin firma de IA** (nada de «Generated with…» ni coautorías de herramientas).
- Deja el PR en **auto-merge sin esperar al CI ni a otros PRs**; si hace falta ponerte al día, **haz un único rebase sobre origin/2.4**.
- Tienes permiso explícito para usar un **segundo simulador** o el **iPhone 14 de QA** si hiciera falta validar algo (tope: 2 simuladores en la Max, 1 en la Mini), aunque esta tarea no debería necesitar simulador.
- Si usas simulador o compilas: borra al empezar y al cerrar el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen, y apaga y limpia los simuladores que abriste.
- Cierra con `/cerrar-total`, con el enlace del artifact en la card YAL-626.

## Cómo se sabe que está bien

- `mcp/plugin/.mcp.json` apunta a `https://mcp.yala-app.pe/mcp` y el README y `plugin.json` ya no hablan de staging como estado actual.
- Los textos de ficha están completos, respetan los límites (línea ≤ 200, descripción ≤ 2000, 1 a 5 categorías) y traen su conteo de caracteres.
- El checklist cubre las 10 pantallas y los 7 reconocimientos, incluido el de transacciones financieras.
- Hay un resumen práctico de los Directory Terms y una propuesta A/B/C de licencia con recomendación.
- El artifact interactivo existe, está enlazado en la card y en el PR, permite copiar cada campo y elegir las decisiones, y se ve bien en el teléfono (390 px) y en escritorio.
- No se envió ningún formulario ni se desplegó nada; `git diff origin/2.4 --stat` solo muestra archivos de `toca:` y los índices generados.

## Paso 0 — decisiones (resueltas en semiautónomo, sin preguntar)

1. **Versión del plugin**: 0.0.1 → 1.0.0. Es la primera que apunta a producción.
2. **Descripción honesta**: el conector de producción no es «solo lectura» — con el permiso de Bandeja deja borradores (`apuntar_movimiento`). `plugin.json`, README y ficha lo dicen; la página pública de términos ya lo dice.
3. **`privacyPolicyUrl`** en `plugin.json` (lo pide `claude plugin validate --profile directory`). El **icono** también lo pide, pero `mcp/plugin/.claude-plugin/icon.png` está fuera del `toca:`: se prepara en la carpeta de la propuesta y queda como decisión para Jürgen.
4. **`license` en `plugin.json` se queda en «Propietaria»** hasta que Jürgen elija A/B/C; no se crea `mcp/plugin/LICENSE`.
5. **Contacto**: `admin@yala-app.pe`, el único correo que publica la web (soporte, privacidad y términos).
6. **Idiomas de la ficha**: inglés como texto principal (el directorio es global y en inglés) y español al lado.
7. **El portal** (`claude.ai/directory/manage`) solo se mira en lectura, sin guardar ni enviar nada.
8. Sin simulador ni build de la app: el cambio no toca Swift. El gate se reduce a validar JSON, `claude plugin validate` y el índice.
