Yala
# Dejar al día las reglas de CI y de ramas: ruleset de la 2.2 que sobra, ci-qa.md con el ruleset de 2.1 y nombres de los rulesets de 2.3.1 y 2.4
---
toca: .claude/rules/ci-qa.md, CLAUDE.md, tickets/backlog/2026-12-04-ramas-y-reglas-ci-al-dia.md, tickets/done/2026-12-04-ramas-y-reglas-ci-al-dia.md, encargos/lanzados/2026-12-04-ramas-y-reglas-ci-al-dia.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/hallazgos-del-barrido-2-3-1
card: tablero-ramas-y-reglas-de-ci-al-dia-ruleset-de-l-01x9
---

Pedido de Jürgen (4-dic, 15:00 Lima, mensaje t2245u): «Todos los lotes de hallazgos mételos al final de la cola». Segundo de tres lotes. Es trabajo de reglas y documentación, sin código de la app ni pruebas de interfaz. Un solo PR y un solo cierre.

## Contexto
El 4-dic la rama de trabajo pasó de `2.3` a `2.3.1` (PR 1314), la 2.3 se publicó en `1.0` y se borraron las ramas `2.2` y `2.3`. Quedaron reglas desfasadas que salieron como hallazgos de los cierres del 1, 2 y 4-dic. Frank las contrastó hoy (15:00 Lima) contra el repo y GitHub, solo lectura:

- **Ruleset de la 2.2 (id 24270515, «2.2 exige tests y coverage-index»)** sigue `active` y apunta a `refs/heads/2.2`, y esa rama ya no existe (el ref da 404). Hoy los rulesets son cuatro: `1.0` (25636083), `2.2` (24270515), `2.3.1` (28591626) y `2.4` (28591627).
- **`.claude/rules/ci-qa.md`**, líneas 15 a 17: «El ruleset de `2.1` exige tres checks…» y manda a leer `gh api repos/jur211296/Yala/rulesets/24270515`, que hoy es el de la 2.2 que sobra. Los tres checks (`tests`, `coverage-index`, `gateway`) siguen siendo los que exigen `1.0`, `2.3.1` y `2.4`, con `strict` apagado.
- **Los nombres de los rulesets de 2.3.1 y 2.4** dicen «exige tests y coverage-index» pero también exigen `gateway`. El hallazgo de noviembre (PR 1025) era que el `CLAUDE.md` del repo no menciona el check `gateway` en el ruleset; hoy habría que comprobar si el texto actual de `CLAUDE.md` (sección de ramas desde el 4-dic, ~línea 102) lo nombra.
- **La regla de CI vs. el CI real (hallazgo del PR 1277).** Decía que el push a 2.3 corre las tandas y que la interfaz va con 3 a la vez; desde el 2-dic el push solo compila y la nocturna corre 4 tandas de UI a la vez. El texto actual de `ci-qa.md` ya parece haberlo corregido en parte (habla de la nocturna y de `max-parallel`); falta confirmarlo contra `.github/workflows/qa.yml`.
- **`lanzar-sesion` crea los worktrees de Yala desde 2.3** (hallazgo del PR 1285): **ya está resuelto**: `~/.claude/scripts/ramas-base.conf` dice hoy `Yala 2.3.1`. No lo toques (no es del repo) y anótalo en el cierre como «ya resuelto».

## Qué se pide
1. **Ruleset de la 2.2.** Antes de tocar nada, guarda el JSON completo de cada ruleset (`gh api repos/jur211296/Yala/rulesets/<id>`) en un archivo de trabajo de tu worktree, no en el repo, y su copia de la 2.2 en el PR (en el ticket) por si hay que recrearlo. Comprueba que `refs/heads/2.2` no existe (`gh api repos/jur211296/Yala/git/ref/heads/2.2` da 404) y que el ruleset apunta **solo** a esa rama y no a un patrón más amplio. Si ambas cosas se cumplen, bórralo (`gh api -X DELETE repos/jur211296/Yala/rulesets/24270515`) y comprueba que quedan los otros tres y que `1.0`, `2.3.1` y `2.4` siguen protegidos. Si no hay permisos, o el ruleset apunta a algo más, no lo borres ni busques otra vía: déjalo explicado en el cierre.
2. **`ci-qa.md`.** Cambia las líneas del principio para que digan lo real: los rulesets de `1.0`, `2.3.1` y `2.4` exigen tres checks (`tests`, `coverage-index` y `gateway`), con `strict` apagado, y la lectura de uno de ellos (usa el id del de `2.3.1`). Recorre el resto del archivo: lo histórico medido con fecha se queda; lo que describe la regla vigente (`2.1`, `2.2`, `2.3`) se pone al día. Confirma contra `.github/workflows/qa.yml` y `nocturna-vigilante.yml` que lo dicho del push (solo compila) y de la nocturna (4 tandas de UI a la vez, `max-parallel`) es cierto y corrige lo que no lo sea. Lo que ya esté bien, anótalo como tal.
3. **`CLAUDE.md` y nombres de rulesets.** Si `CLAUDE.md` no dice que el ruleset exige también `gateway`, añade una línea en la sección de ramas desde el 4-dic (sin reescribir lo que hay). Para los rulesets de `2.3.1` y `2.4`: si el nombre dice «exige tests y coverage-index» y la regla exige los tres, renómbralos a «exige tests, coverage-index y gateway». Para renombrar: lee el JSON completo, cambia solo `name`, mándalo de vuelta con `PUT`, y compara el JSON antes y después: `enforcement`, `conditions`, `bypass_actors` y las reglas tienen que quedar idénticos. Si algo cambió, restáuralo con el JSON guardado y dilo. Si no hay permisos, déjalo anotado.
4. **Ticket y card.** Un ticket en `tickets/` (un archivo, no el índice) con lo hecho y lo «ya resuelto», y la card de `card:` al día. En el cierre: tabla de punto → estado (hecho, ya resuelto, o no hecho con motivo) y los ids de los rulesets tocados.
5. Un solo PR contra `2.3.1` en auto-merge (solo toca `.claude/rules/ci-qa.md`, `CLAUDE.md` y tickets), con un solo rebase sobre `origin/2.3.1` justo antes de empujar. No cierres con el PR abierto: espera a verlo mergeado; si hay conflicto o el CI falla, arréglalo tú. Si pasados ~90 min sigue en CI de macOS sin fallo, cierra y di la hora estimada.

## Qué NO hay que tocar
- Solo lo de `toca:`. La única acción fuera del repo permitida es sobre los rulesets de GitHub de los puntos 1 y 3 (borrar el de la 2.2 y renombrar los de 2.3.1 y 2.4), siempre con el JSON guardado antes. No cambies los checks exigidos, `strict`, `enforcement`, `bypass_actors` ni ningún ruleset de `1.0`.
- No toques workflows (`.github/workflows/`), scripts de `qa/`, `~/.claude/scripts/` ni nada de la app, de producción (iCloud, Supabase, Worker, web) o de las otras ramas.
- No cambies la versión ni subas nada a TestFlight.
- Sin firma de IA.

## Cómo se sabe que está bien
- El ruleset de la 2.2 ya no existe (o está explicado por qué no se pudo borrar), y `1.0`, `2.3.1` y `2.4` siguen protegidos con los mismos checks; el JSON borrado queda en el ticket.
- `ci-qa.md` y `CLAUDE.md` dicen lo mismo que GitHub y `qa.yml` hoy; los nombres de los rulesets no mienten.
- El PR está mergeado en `2.3.1` con CI verde, la card y el ticket al día y la tabla de puntos en el cierre.


## Cómo trabajar (común)
- Sin firma de IA en commits ni en el PR. No toques los `.ckdb` sin commitear del árbol principal de ~/Yala (trabaja siempre en tu worktree; si el trabajo choca con ellos, para y avisa con `BLOQUEANTE:`). Todo texto en español neutro latinoamericano.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; si el iPhone 14 está ocupado (candado de flota), sigue con otra cosa o con un simulador y nunca reintentes en bucle. Apaga y borra los simuladores que usaste.
- Pipeline serial en la Mini: limpia sims muertos y DerivedData de sesiones ya cerradas, build con `xcodebuild -jobs 2` sin simulador booteado, después arranca 1 simulador, corre las pruebas y apágalo. Nada de build con el simulador ya booteado ni de pruebas mientras compila. Un solo DerivedData de esta sesión, sin caché de compilación, borrado al cerrar, y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Pruebas de interfaz: solo las que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable y sigue. Tope total de 30 min en pruebas de interfaz. Ninguna espera de más de 3 min sin escribir avance (qué corre y cuánto lleva). Antes de compilar mira la carga: si otra sesión compila con xcodebuild y la carga pasa los núcleos, espera en tramos cortos, no en paralelo.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Si creaste una clave o secreto en el Llavero, al cerrar va a 1Password (vault Yala); no lo dejes solo en el Llavero.
- Al cerrar deja la Mini limpia: apaga los simuladores que usaste, borra su data, quita el worktree y las cachés de XcodeBuildMCP si el PR ya entró.

## Cierre
Cierra sola con `/cerrar-total` cuando el trabajo esté completo y mergeado (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. Enlázalo en «Qué salió».
