# Auditoría de instrucciones de Yala para Opus 5.6

**Fecha:** 2026-12-21 · **Pedido:** Jürgen, por Rob, dentro de la limpieza de toda la flota para Opus 5.6 ·
**Alcance:** solo lectura. No se cambió `CLAUDE.md`, ninguna regla, comando, agente ni skill. Los cortes van en otro
encargo, cuando Frank revise este informe y Jürgen decida el lote 2.

## Estado de aplicación (encargo aplicar-limpieza-opus-5-6, card YAL-672)

Aplicado el 2026-12-21 sobre `2.4`. El resto del informe queda como se escribió: sus líneas y conteos son los de antes.

- **Lote 1: aplicados los 24.** Todos los textos «Viejo» seguían tal cual. Una corrección: el «Viejo» de **1.24** incluía
  también la regla del `actions` builder de un `.alert`, que es otra y no estaba en el «Nuevo». Se funden solo las dos
  duplicadas y esa se conserva entera.
- **Lote 2: aplicados 5** — 2.7, 2.9, 2.10, 2.11 y 2.12.
- **Lote 2: protegidos, sin tocar, 10** — 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.8, 2.13, 2.14 y 2.15.
- **Lote 3: las 35 reglas, intactas.**
- Se regeneró también el índice de `testing.md`: copia el título de cada regla, y 1.13 cambió uno.

## Resumen

- **24 cortes seguros**, **15 decisiones de Jürgen** y **35 reglas que se conservan**.
- **Lo más importante: las dos reglas más largas llegan cortadas.** Claude Code corta cada regla en unos 150.000
  caracteres. De la de datos y nube no llega el 59 %; de la de diseño, el 11 % (iPhone Duo, teclado y varias ventanas).
- **Lo que más se nota al empezar:** `/abrir` mira la rama `2.1`, que ya no existe, y enseña los PR de octubre.
- **Lo más delicado del lote 1:** la regla de pruebas manda copiar `Secrets.xcconfig` a mano, y eso puede pisar el
  original de la máquina. Ya pasó el 16-dic.
- **Casi nada sobra por el cambio de modelo.** Lo que hay son datos vencidos, contradicciones y duplicados. Las reglas de
  producto, dinero, nube y QA se quedan.
- **Los dos lotes casi no acortan los ficheros**, y no es el objetivo: corrigen lo que hoy manda al sitio equivocado.

Solo salen los ficheros que cambian. La partición de las dos reglas largas (2.1) no está contada.

| Archivo | Líneas hoy | Con el lote 1 | Con los dos lotes |
|---|---|---|---|
| `.claude/agents/frank.md` | 116 | 99 | 70 |
| `CLAUDE.md` | 163 | 162 | 164 |
| `.claude/rules/swiftui-ds.md` | 1428 | 1421 | 1421 |
| `.claude/rules/l10n.md` | 54 | 53 | 53 |
| `.claude/rules/swiftdata-cloudkit.md` | 2198 | 2198 | 2196 |
| `.claude/commands/review-plan.md` | 130 | 130 | 109 |
| `.claude/commands/gate.md` | 253 | 253 | 250 |
| `.claude/commands/qa.md` | 92 | 92 | 92 |
| `.claude/rules/ci-qa.md` | 331 | 331 | 331 |
| `.claude/rules/ingreso-gasto.md` | 214 | 213 | 213 |
| `.claude/commands/idea.md` | 60 | 60 | 60 |
| `.claude/commands/abrir.md` | 60 | 59 | 59 |
| `.claude/rules/currency-fx.md` | 273 | 273 | 273 |
| `.claude/commands/backlog.md` | 41 | 41 | 41 |
| `.claude/rules/gateway-attest.md` | 467 | 467 | 467 |
| `.claude/agents/revisor-checklist.md` | 57 | 57 | 57 |
| `.claude/commands/qa-sync.md` | 19 | 19 | 19 |
| `.claude/commands/swift-audit.md` | 146 | 146 | 146 |
| `.claude/rules/git-hooks.md` | 207 | 207 | 207 |
| `.claude/commands/higiene.md` | 86 | 86 | 86 |
| `.claude/skills/qa-guiado/SKILL.md` | 99 | 99 | 99 |
| `.claude/rules/ai-gateway.md` | 342 | 342 | 342 |
| `.claude/skills/bugfix/SKILL.md` | 16 | 16 | 16 |
| `.claude/commands/cerrar.md` | 146 | 146 | 147 |
| `.claude/commands/commit-one.md` | 95 | 96 | 96 |
| `.claude/skills/barrido-qa/SKILL.md` | 144 | 144 | 147 |
| `.claude/rules/testing.md` | 312 | 312 | 312 |

En caracteres, estos 27 ficheros pasan de 881.669 a 878.772 con el lote 1 y a 873.269 con los dos. `CLAUDE.md`,
que se carga en cada sesión, pasa de 19.278 a 17.228.

## Cómo se hizo

1. `/doctor prompt-audit` en Claude Code 2.1.354 con Opus 5.6, en modo plan, solo con herramientas de lectura y sin hooks.
   Dio **26 hallazgos y 14 avisos**. Las huellas (`shasum`) de los 4.450 ficheros vigilados —892 del repo y el resto de
   `~/.claude`— son iguales antes y después.
2. Lectura de `CLAUDE.md`, las reglas, el archivo, los comandos, los agentes y las skills propias. Las reglas más largas
   y las skills de terceros las leyeron cuatro lectores en Sonnet. Lo suyo que llegó a un lote se contrastó con el
   fichero, y un hallazgo se corrigió al comprobarlo.
3. Contraste de cada hallazgo con el código, el hook, el script, el ticket o la decisión que lo respalda.
4. Medición en las transcripciones de Yala de la Max: qué reglas se cargan, dónde se cortan y qué herramientas se usan.
5. Lectura de la [guía oficial de Opus 5.6](https://claude.dev/blog/getting-the-most-out-of-opus-5-6/). Pide quitar reglas
   de estilo viejas, acotar las pruebas repetidas y reforzar el alcance. No pide quitar mayúsculas ni énfasis.
6. Ensayo de los dos lotes sobre una copia: cada texto viejo aparece una sola vez y ningún cambio pisa a otro.

**Límites.** Ningún cambio se probó en una sesión real. Las mediciones de transcripciones son solo de la Max; en la Mini se
comprobaron los hooks, la skill repetida y Device MCP. De las skills de terceros se leyó lo que podía chocar con Yala, no
cada referencia. «No llega» quiere decir que no se carga sola: la sesión puede abrir el fichero, y casi nunca lo hace.

## Lote 1 · Cortes seguros

Ninguno cambia una regla de producto, arquitectura, QA o despliegue. «Fragmento» quiere decir que solo cambia esa parte de
la línea.

### 1.1 · `/abrir`, `/backlog` y `/cerrar` miran la rama 2.1, que ya no existe

**Por qué:** `origin/2.1` se borró. `git log origin/2.1` falla y `gh pr list --base 2.1` devuelve PR de octubre: el que abre sesión con `/abrir` arranca con un estado de hace dos meses. El texto nuevo le pregunta a GitHub cuál es la rama de trabajo, así no vuelve a vencer con la próxima versión. **Fuente:** doctor + comprobado: `git log origin/2.1` da error; el último PR que devuelve la orden es del 21-oct; `gh repo view` contesta `2.4`.

**`.claude/commands/abrir.md`, líneas 16-22**

Viejo:

````text
- **Lo último que aterrizó en `2.1`**:
  - `gh pr list --state merged --base 2.1 -L 5 --json number,title,mergedAt,body` — el cuerpo de
    cada PR es su crónica. Lee su «Necesita de ti» y su «Qué quedó fuera»; lo demás, solo si hace
    falta. Los PRs anteriores al 2026-09-30 no tienen «Necesita de ti»: ahí lo que espera de
    Jürgen está en «Qué quedó fuera».
  - `git log origin/2.1 --no-merges --first-parent -10 --format='%h %ad %s' --date=short` — los
    commits directos a `2.1`, sin PR. Su crónica es el cuerpo del commit (`git show -s <sha>`).
````

Nuevo:

````text
- **Lo último que aterrizó en la rama de trabajo**, que es la rama por defecto de GitHub
  (`BASE=$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name)`):
  - `gh pr list --state merged --base "$BASE" -L 5 --json number,title,mergedAt,body` — el cuerpo de
    cada PR es su crónica. Lee su «Necesita de ti» y su «Qué quedó fuera»; lo demás, solo si hace
    falta.
  - `git log "origin/$BASE" --no-merges --first-parent -10 --format='%h %ad %s' --date=short` — los
    commits directos a esa rama, sin PR. Su crónica es el cuerpo del commit (`git show -s <sha>`).
````

**`.claude/commands/backlog.md`, línea 37** · fragmento

Viejo:

````text
`gh pr list --state merged --base 2.1 -L 5`
````

Nuevo:

````text
`gh pr list --state merged -L 5`
````

**`.claude/commands/cerrar.md`, línea 100** · fragmento

Viejo:

````text
el cuerpo del commit a `2.1` |
````

Nuevo:

````text
el cuerpo del commit a la rama de trabajo |
````

### 1.2 · Frank, el revisor y `CLAUDE.md` nombran ramas borradas

**Por qué:** `frank.md` manda commitear en `2.1` y `CLAUDE.md` manda mirar si el PR choca con `2.3`. El propio `CLAUDE.md`, en «Dónde se commitea», dice que la rama es `2.4`. **Fuente:** doctor + `git branch -r`: solo quedan `1.0` y `2.4` como ramas de versión.

**`.claude/agents/frank.md`, línea 53** · fragmento

Viejo:

````text
principal vas directo a `2.1`, en worktree
````

Nuevo:

````text
principal vas directo a la rama de trabajo, en worktree
````

**`.claude/agents/frank.md`, línea 59** · fragmento

Viejo:

````text
**Antes de commitear en `2.1`, comprueba
````

Nuevo:

````text
**Antes de commitear en la rama de trabajo, comprueba
````

**`.claude/agents/revisor-checklist.md`, línea 3** · fragmento

Viejo:

````text
leído de origin/2.3)
````

Nuevo:

````text
leído de la rama base)
````

**`CLAUDE.md`, línea 140** · fragmento

Viejo:

````text
si el PR choca con `2.3` (
````

Nuevo:

````text
si el PR choca con su base (
````

### 1.3 · El gate y las reglas de CI, pruebas y hooks citan 2.1, 2.2, 2.3 y 2.3.1 como vivas

**Por qué:** Solo cambian los nombres de rama: el mecanismo (leer de la rama base) es el mismo. La historia medida, como «los 215 PR de 2.3», se queda. **Fuente:** doctor + `qa.yml:18` (`branches: ["2.4", "1.0"]`) y `base-de-la-rama.sh --explicar`.

**`.claude/commands/gate.md`, línea 88** · fragmento

Viejo:

````text
(`qa/scripts/base-de-la-rama.sh`: `origin/2.3.1` en un lote de 2.3.1; hasta el 2026-12-03 era siempre `origin/2.3` y contaba commits ajenos)
````

Nuevo:

````text
(la que diga `qa/scripts/base-de-la-rama.sh`)
````

**`.claude/commands/gate.md`, línea 104** · fragmento

Viejo:

````text
cuando el cambio ya está en `2.3.1`.
````

Nuevo:

````text
cuando el cambio ya está en la rama de integración.
````

**`.claude/commands/gate.md`, línea 141** · fragmento

Viejo:

````text
** (`origin/2.3.1` en un lote de 2.3.1, `origin/2.4` en uno de 2.4), nunca del árbol: un cambio no puede tocar las reglas que lo juzgan. Hasta el 2026-12-03 se leían siempre de `origin/2.3`, y un lote de 2.3.1 se juzgaba con las reglas y el diff de otra rama. Qué rama
````

Nuevo:

````text
**, nunca del árbol: un cambio no puede tocar las reglas que lo juzgan. Qué rama
````

**`.claude/rules/ci-qa.md`, líneas 155-156**

Viejo:

````text
  dentro del PR que la rescata. **Cada rama de integración tiene su lista**: lo que se apunta en `2.3.1`
  no llega a los PR de `2.4` hasta que `2.3.1` se mergea en `2.4`.
````

Nuevo:

````text
  dentro del PR que la rescata. **Cada rama de integración tiene su lista**: lo que se apunta en una no
  llega a los PR de otra hasta que se mergean.
````

**`.claude/rules/ci-qa.md`, líneas 195-196**

Viejo:

````text
- **Se leen de la rama base del lote, nunca del PR** (desde el 2026-12-03 la elige
  `qa/scripts/base-de-la-rama.sh`: `origin/2.4` en un lote de 2.4, `origin/2.3.1` en uno de 2.3.1; antes, siempre `origin/2.3`): la checklist, `qa/scripts/checklist-elegir.py` (el gate
````

Nuevo:

````text
- **Se leen de la rama base del lote, nunca del PR** (la elige `qa/scripts/base-de-la-rama.sh`): la
  checklist, `qa/scripts/checklist-elegir.py` (el gate
````

**`.claude/rules/testing.md`, línea 140** · fragmento

Viejo:

````text
(`qa/cuarentena.json`, PR propio a 2.3, caduca a los 14 días)
````

Nuevo:

````text
(`qa/cuarentena.json`, PR propio a la rama de integración, caduca a los 14 días)
````

**`.claude/rules/testing.md`, línea 282** · fragmento

Viejo:

````text
lo corre el CI en cada PR y en los push a `2.1`, y
````

Nuevo:

````text
lo corre el CI en cada PR y en los push a `2.4` y `1.0`, y
````

**`.claude/rules/git-hooks.md`, línea 120** · fragmento

Viejo:

````text
y en el push a `2.2`/`1.0` a
````

Nuevo:

````text
y en el push a `2.4`/`1.0` a
````

**`.claude/rules/git-hooks.md`, línea 177** · fragmento

Viejo:

````text
o rebasa sobre `2.1`, o comprueba:
````

Nuevo:

````text
o rebasa sobre la rama de trabajo, o comprueba:
````

### 1.4 · La prioridad «very-high» de `/idea` habla de sacar la 2.1

**Por qué:** La 2.1 está publicada. Queda el criterio, sin la versión. `docs/TICKETS.md`, línea 29, dice lo mismo en inglés y se cambia a la vez. **Fuente:** doctor + `docs/TICKETS.md:29`.

**`.claude/commands/idea.md`, línea 23** · fragmento

Viejo:

````text
very-high: bloquea salir 2.1 en modo nube sin callejon (dato en riesgo o usuario atrapado)
````

Nuevo:

````text
very-high: bloquea publicar la versión en curso (dato en riesgo o usuario atrapado sin salida)
````

### 1.5 · La regla de traducción trae dos veces el mismo bloque, y uno con los nombres viejos

**Por qué:** Las líneas 15 y 23 son iguales salvo dos nombres. La 15 dice «Tu cuenta en tu iCloud privado» y «Tu cuenta en la nube»; la app dice «En tu iCloud» y «En tu cuenta de Yala» desde la decisión 51 de Jürgen. Es un resto de un merge: se quita la 15 y queda la 23. **Fuente:** doctor + `es-419.lproj/Localizable.strings:5438` y `:5440`; comparación carácter a carácter de las dos líneas.

**`.claude/rules/l10n.md`, línea 15**

Viejo:

````text
- **El vocabulario de sesiones NO se «corrige» hacia la jerga interna.** Dentro (ADR, tickets, código) decimos *sesión privada* y *sesión en la nube*; **al usuario se le habla de dónde viven sus datos** — «Dónde viven tus datos» (`storage.title`), «Tu cuenta en tu iCloud privado» (`welcome.new.privateTitle`), «Tu cuenta en la nube» (`welcome.new.cloudTitle`). Los dos vocabularios conviven **a propósito** (decisión de Jürgen, 2026-09-09, ADR «Sesiones — dos ejes»): medido el 2026-09-10, **cero de los 4.128 strings ES** dice «sesión privada», «sesión en la nube» o «solo grupos», y así se queda. La correspondencia completa está en `docs/glosario.md`; el copy nuevo se revisa además contra `docs/planning/BRAND-VOICE.md` §7. No reescribas copy que ya funciona. **Una excepción, decidida por Jürgen el 2026-10-26 sobre el lienzo de la card p0iu:** «Solo grupos» es el nombre de la opción de Ajustes › «Cómo usas Yala», porque ahí la persona elige ese modo por su nombre. El resto del vocabulario de sesiones no cambia.
````

Nuevo: se elimina.

### 1.6 · Cuatro punteros a documentos que no existen

**Por qué:** `L10N.md`, `UI-PATTERNS.md` y `SWIFT-STYLE.md` no están en el repo. La regla de cada línea se queda; solo se va el «detalles en…». `BRAND-VOICE.md` sí existe, pero en otra carpeta. **Fuente:** doctor + `git ls-files`.

**`.claude/rules/l10n.md`, línea 12** · fragmento

Viejo:

````text
son las referencias completas. Detalle en L10N.md. **Los plurales
````

Nuevo:

````text
son las referencias completas. **Los plurales
````

**`.claude/rules/swiftui-ds.md`, línea 560** · fragmento

Viejo:

````text
Usar `onGeometryChange`. Detalles en UI-PATTERNS.md.
````

Nuevo:

````text
Usar `onGeometryChange`.
````

**`.claude/rules/swiftui-ds.md`, línea 682** · fragmento

Viejo:

````text
desde el primer commit. Detalles en SWIFT-STYLE.md. **En una
````

Nuevo:

````text
desde el primer commit. **En una
````

**`.claude/rules/swiftui-ds.md`, línea 931**

Viejo:

````text
- Tablas DS.Semantic / DS.Gradients en SWIFT-STYLE.md.
````

Nuevo: se elimina.

**`CLAUDE.md`, línea 55**

Viejo:

````text
- Copy nuevo: leer BRAND-VOICE.md.
````

Nuevo:

````text
- Copy nuevo: leer `docs/planning/BRAND-VOICE.md`.
````

### 1.7 · Datos vencidos en `CLAUDE.md`

**Por qué:** Son 32 modelos, no 21. Las reglas de área son 13, no 4. El índice de tickets se genera solo, así que «board y `docs/TICKETS.md`» manda editar a mano un fichero de reglas. Ningún ticket lleva ya el prefijo `qa_`. Las 54 divisas sí son correctas. **Fuente:** doctor + `SwiftDataConfiguration.swift` (32 tipos en el esquema), `ls .claude/rules`, `ls tickets/qa` (0 con prefijo).

**`CLAUDE.md`, línea 12** · fragmento

Viejo:

````text
- 21 SwiftData models. ModelContainer via `SwiftDataConfiguration`. Divisas
````

Nuevo:

````text
- Modelos SwiftData: la lista es el esquema de `Yala/Utils/SwiftDataConfiguration.swift`, que también crea el ModelContainer. Divisas
````

**`CLAUDE.md`, líneas 58-60**

Viejo:

````text
> Las reglas de área viven en `.claude/rules/` y se cargan solas al tocar los archivos
> que les corresponden: `swiftdata-cloudkit.md` · `swiftui-ds.md` · `l10n.md` · `testing.md`.
> No las repitas aquí: duplicarlas es como divergen.
````

Nuevo:

````text
> Las reglas de área viven en `.claude/rules/` y se cargan solas al tocar los archivos de su `paths:`.
> No las repitas aquí: duplicarlas es como divergen.
````

**`CLAUDE.md`, línea 75** · fragmento

Viejo:

````text
drena varios tickets `qa_`, no uno.
````

Nuevo:

````text
drena varios tickets de `tickets/qa/`, no uno.
````

**`CLAUDE.md`, línea 138** · fragmento

Viejo:

````text
→ PR → board y `docs/TICKETS.md` → `/cerrar-total`
````

Nuevo:

````text
→ PR → board y el ticket en `tickets/` → `/cerrar-total`
````

**`CLAUDE.md`, línea 130** · fragmento

Viejo:

````text
checklist en las rules de área (no hay CODEBASE-MAP en este repo).
````

Nuevo:

````text
checklist en las rules de área.
````

### 1.8 · `/abrir` manda leer un documento que prohíbe lo que hoy se exige

**Por qué:** `docs/EXECUTION-RULES.md` dice que `/verify-ios` y `/commit-one` nunca se corren solos y que Claude «se DETIENE» tras implementar. Choca con el gate obligatorio y con el modo autónomo. Además, casi todos los comandos que lista (`/test-ios`, `/session-start`, `/gsd:next`…) ya no existen. Qué hacer con el documento, en 2.14. **Fuente:** revisión manual: ninguno de esos comandos está en `.claude/commands/` ni en `~/.claude/commands/`.

**`.claude/commands/abrir.md`, línea 29**

Viejo:

````text
- `docs/EXECUTION-RULES.md` solo si vas a ejecutar builds o tests
````

Nuevo: se elimina.

### 1.9 · Cuatro comandos con datos o punteros vencidos

**Por qué:** Hoy hay 1.743 ficheros con Swift Testing y uno con XCTest. La sección «XCUITest» está en la regla de pruebas, no en `CLAUDE.md`. `/swift-audit` mira también lo que no está en staging. Y `/review-plan` pide «docs Obsidian» y «changelog», que este repo no usa. **Fuente:** doctor + `grep -rl` en `YalaTests`; `CLAUDE.md`, «No uses Obsidian».

**`.claude/commands/commit-one.md`, línea 42** · fragmento

Viejo:

````text
El repo tiene 419 archivos con `import Testing` y **cero** con XCTest.
````

Nuevo:

````text
XCTest queda para `YalaUITests`.
````

**`.claude/commands/qa-sync.md`, línea 17** · fragmento

Viejo:

````text
(convenciones en CLAUDE.md sección "XCUITest")
````

Nuevo:

````text
(convenciones en `.claude/rules/testing.md`, «XCUITest»)
````

**`.claude/commands/swift-audit.md`, línea 6** · fragmento

Viejo:

````text
Analiza staging area (lo que va al próximo commit).
````

Nuevo:

````text
Analiza lo modificado: en staging, sin preparar y sin trackear.
````

**`.claude/commands/review-plan.md`, línea 52** · fragmento

Viejo:

````text
(bump build, update changelog, QA scenarios, docs Obsidian)
````

Nuevo:

````text
(escenarios de QA, fragmento de `qa/coverage/`, ticket en `tickets/`)
````

### 1.10 · Dos pasos que un bloqueo deniega

**Por qué:** `rm -rf` y `git restore` están en `permissions.deny`. Esos pasos fallan siempre, y el texto empuja a buscar un rodeo. **Fuente:** doctor + `permissions.deny` de `~/.claude/settings.json`.

**`.claude/commands/cerrar.md`, línea 81**

Viejo:

````text
4. Si el script no está, fallback ya medido en el puente: `xcrun simctl shutdown all` y `rm -rf` de esos dos DerivedData. No toques el repo ni `~/Secrets`.
````

Nuevo:

````text
4. Si el script no está, dilo en el informe y sigue: `rm -rf` está denegado y no se busca otra vía.
````

**`.claude/commands/higiene.md`, línea 85**

Viejo:

````text
  Si no cuadra, `git restore` y repórtalo.
````

Nuevo:

````text
  Si no cuadra, para, deja el árbol como está y repórtalo con los dos conteos.
````

### 1.11 · El gate atribuye el candado al hook equivocado y cita una línea que se movió

**Por qué:** El hook de `.claude/settings.json` con filtro `Bash(git commit*)` no se dispara: ese filtro compara el nombre de la herramienta, no el comando. Quien frena de verdad es `.githooks/pre-commit`. Y la regla «de `L124`» está hoy en otra línea, así que se cita por su nombre. **Fuente:** revisión manual: prueba en un repo vacío con Claude Code 2.1.354 (el filtro `Bash` disparó; el otro, no) + `.githooks/pre-commit`.

**`.claude/commands/gate.md`, línea 227** · fragmento

Viejo:

````text
El hook `PreToolUse` de `git commit` la recalcula y bloquea si cambió
````

Nuevo:

````text
El hook `.githooks/pre-commit` la recalcula y bloquea si cambió
````

**`.claude/commands/gate.md`, línea 131** · fragmento

Viejo:

````text
(`.claude/rules/testing.md`, la regla de `L124`)
````

Nuevo:

````text
(`.claude/rules/testing.md`, «tiene línea de fallo» NO prueba que el rojo sea tuyo)
````

### 1.12 · La regla de pruebas choca con el gate y cita líneas movidas

**Por qué:** Dice «ejecutar con `-parallel-testing-enabled NO`» y el gate dice que no hace falta, porque los dos schemes ya lo traen. Dice «NO apagar el simulador entre corridas» y el gate lo reinicia antes de la interfaz desde el 27-nov, con espera. Las coordenadas de código pasan a nombres, que no se mueven. **Fuente:** doctor + los dos `.xcscheme`; `sim-reiniciar.sh`; `CloudRemoteConfig.swift:256`; `GroupsGlobalSettingsView.swift:173`.

**`.claude/rules/testing.md`, línea 142** · fragmento

Viejo:

````text
- Ejecutar con `-parallel-testing-enabled NO` (2026-07-04):
````

Nuevo:

````text
- Las pruebas corren sin paralelismo (2026-07-04): los dos schemes llevan `parallelizable = "NO"`, así que no hace falta pasar el flag. El porqué:
````

**`.claude/rules/testing.md`, línea 288** · fragmento

Viejo:

````text
**Arrancar el device UNA vez (`simctl boot`) y apilar las corridas encima.**
````

Nuevo:

````text
**Arrancar el device UNA vez (`simctl boot`) y apilar las corridas encima.** La excepción es `qa/scripts/sim-reiniciar.sh`, que el gate corre antes de la interfaz: apaga, arranca y espera a que esté listo.
````

**`.claude/rules/testing.md`, línea 240** · fragmento

Viejo:

````text
`UserDataResetView.canLeaveAllGroups(_:)` abre con
````

Nuevo:

````text
La condición de «salir de todos los grupos» (hoy en `GroupsGlobalSettingsView`) abre con
````

**`.claude/rules/testing.md`, línea 247** · fragmento

Viejo:

````text
corta en `CloudRemoteConfig.swift:169` (
````

Nuevo:

````text
corta en `CloudRemoteConfig.swift` (
````

**`.claude/rules/testing.md`, línea 304** · fragmento

Viejo:

````text
(fail-closed en producción, `CloudRemoteConfig.swift:125-131`)
````

Nuevo:

````text
(fail-closed en producción, `CloudRemoteConfig.absentDefault`)
````

### 1.13 · «Copia `Secrets.xcconfig` a mano» puede borrar el original

**Por qué:** Es la contradicción más delicada de este lote. En un worktree ese fichero es un enlace al original, y copiar encima lo pisa para toda la máquina. Pasó el 16-dic: el build archivado salió sin avisos de errores. El aviso ya está escrito en `.claude/worktree-enlaces`; la regla de pruebas sigue mandando lo contrario. **Fuente:** revisión manual: `.claude/worktree-enlaces` (GUARDA del 18-dic) y `ls -l Secrets.xcconfig` en este worktree.

**`.claude/rules/testing.md`, línea 310** · fragmento

Viejo:

````text
- **Un worktree aislado necesita `Secrets.xcconfig` copiado a mano**: no está en git, y sin él
````

Nuevo:

````text
- **Un worktree necesita `Secrets.xcconfig` como ENLACE al de `~/Yala`, nunca copiado**: `lanzar-sesion` lo enlaza solo (`.claude/worktree-enlaces`) y en uno hecho a mano va `ln -s ~/Yala/Secrets.xcconfig`; un `cp` sigue el enlace y pisa el original de la máquina. No está en git, y sin él
````

### 1.14 · La «Lista Negra» ya no existe

**Por qué:** La regla de pruebas dice que ese fichero se retiró y que lo inestable va a la cuarentena. `CLAUDE.md`, `frank.md` y otras dos líneas siguen mandando a la lista. **Fuente:** doctor + `testing.md:78`.

**`CLAUDE.md`, línea 125** · fragmento

Viejo:

````text
- Una hipótesis de la Lista Negra **caduca**:
````

Nuevo:

````text
- Un «rojo conocido» o una hipótesis descartada **caduca**:
````

**`.claude/agents/frank.md`, línea 110**

Viejo:

````text
- **Qué hipótesis de la Lista Negra volviste a comprobar, y cuándo.** Caducan.
````

Nuevo:

````text
- **Qué rojo conocido o hipótesis descartada volviste a comprobar, y cuándo.** Caducan.
````

**`.claude/rules/testing.md`, línea 294** · fragmento

Viejo:

````text
antes de escribir «flaky» en la Lista Negra, correr
````

Nuevo:

````text
antes de apuntar una prueba en la cuarentena, correr
````

**`.claude/rules/gateway-attest.md`, línea 447**

Viejo:

````text
lección que la fila del `rollback()` en la Lista Negra.
````

Nuevo:

````text
lección que la regla del `rollback()` en `testing.md`.
````

### 1.15 · La IA ampliada figura apagada y está al 100 %

**Por qué:** La regla dice que el interruptor está a 0 en staging y producción y que el test se pone rojo si cambia. Desde el 22-nov está a 100 en los dos y el test exige 100. Mover el porcentaje sigue siendo de Jürgen. **Fuente:** `gateway/wrangler.toml:56` y `:229`, `gateway/test/config.test.ts:221-224`, `docs/DECISIONS.md` (22-nov).

**`.claude/rules/ai-gateway.md`, línea 55** · fragmento

Viejo:

````text
con su nota; su flag sigue a 0 y encenderlo es de Jürgen. Voz
````

Nuevo:

````text
con su nota; está encendido al 100 % desde el 2026-11-22. Voz
````

**`.claude/rules/ai-gateway.md`, líneas 231-234**

Viejo:

````text
- **Un solo flag, `AI_CLOUD_EXPLORE_ROLLOUT_PERCENT`, a `"0"` en staging y en producción** (`config.test.ts` se pone rojo
  si cambia). El texto de consentimiento de la nube (card `tablero-yala-ia-en-la-nube-el-texto-de-consentim-pi5z`) ya
  cubre notas y cualquier fecha, y desde el 2026-11-06 todos los permisos dicen la regla «Modo nube»; encender el flag
  sigue siendo de Jürgen.
````

Nuevo:

````text
- **Un solo flag, `AI_CLOUD_EXPLORE_ROLLOUT_PERCENT`, a `"100"` en staging y en producción desde el 2026-11-22**
  (`config.test.ts` se pone rojo si cambia). Volver a `"0"` es el apagado de emergencia; mover el porcentaje es de
  Jürgen. El texto de consentimiento de la nube (card `tablero-yala-ia-en-la-nube-el-texto-de-consentim-pi5z`) cubre
  notas y cualquier fecha, y desde el 2026-11-06 todos los permisos dicen la regla «Modo nube».
````

### 1.16 · Dos «pendientes» que ya están hechos

**Por qué:** El conector `mcp/` ya corta el saldo en hoy, y «Presupuestos en riesgo» ya usa la función común. Un agente que lea la regla vieja puede volver a abrir ese trabajo. **Fuente:** tickets en `tickets/done/`; `shared-core/src/logic/balances.ts:18`; `InsightsCalculator.swift:863`.

**`.claude/rules/currency-fx.md`, líneas 132-133**

Viejo:

````text
  plano y `.NSCalendarDayChanged`): la extensión solo relee la foto. El conector `mcp/` todavía no corta (ticket
  `mcp-connector-counts-future-dated-rows-in-todays-balance`). Pin: `BalanceFutureDatedCutoffTests`.
````

Nuevo:

````text
  plano y `.NSCalendarDayChanged`): la extensión solo relee la foto. El conector `mcp/` corta igual
  (`shared-core/src/logic/balances.ts`). Pin: `BalanceFutureDatedCutoffTests`.
````

**`.claude/rules/ingreso-gasto.md`, líneas 81-83**

Viejo:

````text
`statsAdjustment`. El filtro de sesión NO entra: Planificación no lo mira. **Pendiente**: «Presupuestos en riesgo» de
Observaciones calcula por su cuenta (`InsightsCalculator.calculateCommitments`; ticket
`insights-budgets-at-risk-compute-spent-on-their-own`). Lo fija `PanelBudgetPlanningParityTests`.
````

Nuevo:

````text
`statsAdjustment`. El filtro de sesión NO entra: Planificación no lo mira. «Presupuestos en riesgo» de Observaciones
usa la misma función (`BudgetsViewModel.calculateSpendingChecked`). Lo fija `PanelBudgetPlanningParityTests`.
````

### 1.17 · El índice de la regla de datos apunta a líneas equivocadas

**Por qué:** 95 de sus 123 entradas llevan a otra línea, casi todas 10 más arriba. El índice existe para leer solo un tramo, así que hoy manda al tramo que no es. Se regenera con su script; no cambia ninguna regla. **Fuente:** revisión manual: comparación de cada entrada con su línea; ensayo del script sobre una copia.

**Cómo se aplica**, al final del encargo, cuando ya no se mueva ninguna línea:

````bash
python3 scripts/indexar_doc.py .claude/rules/swiftdata-cloudkit.md --apply
````

### 1.18 · `/commit-one` y `bugfix` piden permiso también en modo autónomo

**Por qué:** `CLAUDE.md` ya decidió que en MODO AUTÓNOMO no se para a preguntar. Los dos textos no distinguen el modo. Se añade la condición; en sesión interactiva todo sigue igual. **Fuente:** doctor + `CLAUDE.md`, «Control de Ejecución».

**`.claude/commands/commit-one.md`, línea 12** · fragmento

Viejo:

````text
relacionados con este trabajo, pregunta si combinarlos (`git reset --soft HEAD~N`) antes de seguir.
````

Nuevo:

````text
relacionados con este trabajo, en sesión interactiva pregunta si combinarlos (`git reset --soft HEAD~N`); en MODO AUTÓNOMO déjalos como están.
````

**`.claude/commands/commit-one.md`, línea 16** · fragmento

Viejo:

````text
**muestra el desglose y pregunta si conviene partirlo** — pero acepta
````

Nuevo:

````text
**muestra el desglose y, en sesión interactiva, pregunta si conviene partirlo** (en MODO AUTÓNOMO decides tú y lo anotas) — pero acepta
````

**`.claude/commands/commit-one.md`, línea 50**

Viejo:

````text
Propón el mensaje, lista los archivos exactos y **pregunta antes de ejecutar**.
````

Nuevo:

````text
Propón el mensaje y lista los archivos exactos. En sesión interactiva, **pregunta antes de ejecutar**; en MODO AUTÓNOMO, commitea.
````

**`.claude/skills/bugfix/SKILL.md`, línea 10** · fragmento

Viejo:

````text
3. **Proponer el fix mínimo y esperar aprobación.** Nada
````

Nuevo:

````text
3. **Proponer el fix mínimo.** En sesión interactiva, esperar aprobación; en MODO AUTÓNOMO, anotarlo y seguir. Nada
````

**`.claude/skills/bugfix/SKILL.md`, línea 14**

Viejo:

````text
7. **Resumir en lenguaje de usuario** y preguntar si quiere QA visual (`/qa`).
````

Nuevo:

````text
7. **Resumir en lenguaje de usuario** y, en sesión interactiva, preguntar si quiere QA visual (`/qa`).
````

**`.claude/skills/bugfix/SKILL.md`, línea 15**

Viejo:

````text
8. **Commitear** con `/commit-one` cuando dé el visto bueno.
````

Nuevo:

````text
8. **Commitear** con `/commit-one`: en sesión interactiva, cuando dé el visto bueno.
````

### 1.19 · `/commit-one` deja saltar el gate en cambios que el gate sí exige

**Por qué:** Con `chore:` y sin `.swift` se salta. Pero `/gate` corre entero si cambian los schemes, el `.pbxproj` o los scripts de QA. El gate ya se acorta solo cuando no hay nada que compilar, así que basta con correrlo siempre. Queda más estricto, nunca menos. **Fuente:** doctor + `gate.md`, líneas 16-20.

**`.claude/commands/commit-one.md`, línea 30**

Viejo:

````text
Salta el gate únicamente si el prefijo es `docs:` o `chore:` **y** no hay ningún `.swift` en el diff.
````

Nuevo:

````text
Córrelo siempre, también con `docs:` o `chore:`: `/gate` decide qué pasos tocan y con solo documentación salta al índice.
````

### 1.20 · `/commit-one` borra el sello que el siguiente commit necesita

**Por qué:** En una tanda de varios commits, el gate pide `resellar`, y resellar necesita el sello que `/commit-one` acaba de borrar. Borrarlo no protege nada: la huella incluye el último commit, así que el sello caduca solo. **Fuente:** doctor + cabecera de `verificado-en-commit.sh` y `worktree-stamp.sh:46`.

**`.claude/commands/commit-one.md`, líneas 54-56**

Viejo:

````text
git commit -m "<prefijo>: <mensaje>"
rm -f .claude/sessions/tests-passed
```
````

Nuevo:

````text
git commit -m "<prefijo>: <mensaje>"
```

El sello caduca solo al commitear. Si quedan commits del mismo gate: `bash qa/scripts/verificado-en-commit.sh resellar`.
````

### 1.21 · Frank arranca con el mismo volcado dos veces

**Por qué:** `frank.md` declara tres hooks que ya son globales. Esta sesión recibió dos veces el «Estado del repo al arrancar», con los comentarios de la card incluidos. Se quitan del agente y queda el global. **Fuente:** revisión manual: el arranque de esta sesión; `~/.claude/settings.json` de la Max y de la Mini tienen los tres.

**`.claude/agents/frank.md`, líneas 6-22**

Viejo:

````text
hooks:
  SessionStart:
    - hooks:
        - type: command
          command: python3 ~/.claude/hooks/abrir_sesion.py
          timeout: 20
          statusMessage: Leyendo el estado del repo...
  UserPromptSubmit:
    - hooks:
        - type: command
          command: python3 ~/.claude/hooks/detectar_cierre.py
          timeout: 15
  Stop:
    - hooks:
        - type: command
          command: python3 ~/.claude/hooks/aviso_bitacora.py
          timeout: 20
````

Nuevo: se elimina.

### 1.22 · La receta para dejarle algo a Jürgen ya no se lo asigna

**Por qué:** Desde que el tablero vive en Linear, `--asignado` no hace nada al crear una card: nace en Backlog y Jürgen no se entera. La forma vigente es pasarla a «Espera decisión», que la pone a su nombre y le avisa. **Fuente:** revisión manual: `tablero crear --help` («en Linear no se usa»), `docs/tablero-linear.md` de casa, punto 2.

**`.claude/commands/cerrar.md`, línea 101** · fragmento

Viejo:

````text
Una tarjeta: `tablero crear --proyecto Yala --asignado jurgen --titulo "…" --fecha hoy --nota "…" --agente frank` |
````

Nuevo:

````text
Una card en «Espera decisión»: `tablero crear --proyecto Yala --titulo "…" --contexto "…" --agente frank` y después `tablero mover <card> --a decision --pregunta "…" --opcion "…" --opcion "…" --recomiendo "…" --agente frank` |
````

**`.claude/commands/idea.md`, línea 33** · fragmento

Viejo:

````text
una tarjeta: `tablero crear --proyecto Yala --asignado jurgen --titulo "…" --fecha hoy --agente frank`
````

Nuevo:

````text
una card en «Espera decisión» (`/cerrar`, bloque 5)
````

### 1.23 · La regla de diseño describe pantallas que ya cambiaron

**Por qué:** Quién usa cada cabecera, el Xcode del CI, un ticket cerrado y dos listas de pantallas. Ningún criterio de diseño cambia. En una de las listas falta la cabecera de Reportes, y un agente podría «migrar» un fondo que es a propósito. **Fuente:** lectura completa de la regla + `grep` de cada componente en `Yala/App`; `qa.yml:708` (Xcode 27.1).

**`.claude/rules/swiftui-ds.md`, línea 639** · fragmento

Viejo:

````text
- **El CI compila con Xcode 26.6 y su compilador tipa peor que el de 27 (medido 2026-09-29).** Cuatro
````

Nuevo:

````text
- **Una cadena larga de `onChange` puede compilar en local y no en el CI (medido 2026-09-29 con Xcode 26.6 en el CI; desde
  el 2026-10-18 usa 27.1 y no se ha vuelto a medir).** Cuatro
````

**`.claude/rules/swiftui-ds.md`, línea 890** · fragmento

Viejo:

````text
fueron MEDIDOS con el mismo instrumento y responden al tap central
````

Nuevo:

````text
fueron MEDIDOS con el mismo instrumento (la segunda ya no existe) y responden al tap central
````

**`.claude/rules/swiftui-ds.md`, línea 1003** · fragmento

Viejo:

````text
+ las 6 vistas de onboarding/welcome (fondo hero propio, OUT). Sanity:
````

Nuevo:

````text
+ las 6 vistas de onboarding/welcome (fondo hero propio, OUT) + la cabecera fija de Reportes (`FinancialReportView`, a propósito). Sanity:
````

**`.claude/rules/swiftui-ds.md`, línea 1004** · fragmento

Viejo:

````text
(TransactionSuccessView, SubscriptionSuccessView, InboxApproveSuccessView, InboxBulkApproveSuccessView)
````

Nuevo:

````text
(TransactionSuccessView, SubscriptionSuccessView y `MinimalSuccessLayout`, que usan las dos de la Bandeja)
````

**`.claude/rules/swiftui-ds.md`, líneas 1156-1158**

Viejo:

````text
  en el iPad Pro 13 unas veces ocupa la pantalla con lista y ajuste lado a lado y otras mide 810 pt y la lista flota
  sobre el ajuste; un `PresentationSizing` propio que pide `.infinity` no pasa de 810 (ticket
  `ipad-settings-sheet-size-depends-on-where-it-opens`).
````

Nuevo:

````text
  en el iPad Pro 13 unas veces ocupaba la pantalla con lista y ajuste lado a lado y otras medía 810 pt; ya no pasa
  (ticket `ipad-settings-sheet-size-depends-on-where-it-opens`, cerrado el 2026-12-15). Un `PresentationSizing` propio
  que pide `.infinity` no pasa de 810.
````

**`.claude/rules/swiftui-ds.md`, líneas 1208-1209**

Viejo:

````text
  la pantalla (en Estadísticas ya lo da `scrollViewGlassEdges`; sumarle otro lo dejaba a 32 pt, medido). Lo usan el Panel, las
  cuatro pestañas de Estadísticas, Registros y Pagos planificados. No montes otra pila centrada: había cinco heros
````

Nuevo:

````text
  la pantalla (en Estadísticas ya lo da `scrollViewGlassEdges`; sumarle otro lo dejaba a 32 pt, medido). Lo usan el Panel,
  Pagos planificados, Grupos, Compartido y el alta del Flujo de caja; Estadísticas y Registros, el hero claro (abajo). No montes otra pila centrada: había cinco heros
````

**`.claude/rules/swiftui-ds.md`, línea 1227** · fragmento

Viejo:

````text
Con alto suficiente pinta el `HeroHeader` (desde el 2026-10-04; antes, una pila centrada);
````

Nuevo:

````text
Con alto suficiente pinta el `HeroClaroHeader` (desde el 2026-11-16);
````

### 1.24 · Dos reglas de alertas que dicen lo mismo

**Por qué:** Medidas el mismo día en dos trabajos distintos. Se funden en una y se conservan los dos casos y sus datos propios. **Fuente:** lectura completa de la regla (líneas 734-749).

**`.claude/rules/swiftui-ds.md`, líneas 734-748**

Viejo:

````text
- **Un `.alert` con tres botones no admite cualquier orden (medido el 2026-10-19, iOS 27.0, lote decidido 2.2 · 04).** El
  botón con `role: .cancel` va SIEMPRE al final, lo declares donde lo declares; y si ninguno lleva `.cancel`, SwiftUI añade
  un «Cancelar» propio al final, que cierra la alerta sin ejecutar nada. Con «Exportar · Esperar · Cerrar sesión
  igualmente» (L20-7) solo caben dos formas: «Esperar» como `.cancel` (y queda último) o los tres sin rol y un «Cancelar»
  de más. Antes de prometer un orden en una alerta, mídelo; si el orden es la decisión, puede que no sea una alerta.

- **En un `.alert`, el botón con `role: .cancel` va SIEMPRE al final, y sin ninguno SwiftUI añade un «Cancelar» propio
  (medido el 2026-10-19, iPhone 17 Pro, iOS 27.0, aviso «Datos no disponibles»).** Para poner «Seguir esperando» primero
  se le quitó el rol: salió arriba, pero el aviso pasó a tener tres botones —«Seguir esperando», «Empezar de cero» y un
  «Cancelar» que repite al primero—, y los `accessibilityIdentifier` de esos botones no llegaron al árbol (`""`).
  `.keyboardShortcut(.defaultAction)` en el de cancelar lo rellena pero no lo sube, y con el tinte de la app su texto
  sale ilegible (la regla del botón destacado, arriba). ⇒ **el orden de una alerta no se elige**: si la salida segura
  tiene que ir primero, hace falta otra presentación (una hoja con fases, molde `AppleIDCloseNoticeView`).

- **El `actions` builder de un `.alert` NO admite un label dependiente del `@State`, y lo que rompe no es la alerta: es la app.** Medido el 2026-09-06. Al dar título y botón dinámicos a la alerta de invitación de `ContentView` —para que el mismo anchor sirviera a dos avisos distintos— **dejó de completarse el guardado de una transacción**: `TransactionSuccessView` no llegaba a montarse y `dismissTransactionSuccess()` agotaba sus 10 s. El síntoma cae a pantallas que no tienen ninguna relación con la alerta, así que **el diagnóstico por lectura no llega**: hay que bisecar. Aislado con control en las DOS direcciones — `Button(String(localized: "common.ok"))` pasa (×2) · `Button(activeInviteError?.cta ?? …)` falla (×4) — y con el contraste que delimita el alcance: **el TÍTULO dinámico pasa sin problema**, así que la frontera está en el ViewBuilder de `actions`, no en la alerta entera. ⇒ **el texto de los botones de un `.alert` va literal**; si dos avisos comparten anchor, lo que puede variar es el título y el mensaje. Y el corolario de método, que es el caro: un cambio de presentación aparentemente inerte —la alerta estaba OCULTA— puede romper un flujo cualquiera de la app, así que **no basta con correr los XCUITest del área tocada**. Este rojo salió en `QuickActionsFavoritesUITests`, un área que ningún cruce de `codeGlobs` habría señalado como afectada por un cambio en invitaciones de grupo.
````

Nuevo:

````text
- **En un `.alert`, el botón con `role: .cancel` va SIEMPRE al final, y sin ninguno SwiftUI añade un «Cancelar» propio que
  cierra sin ejecutar nada (medido el 2026-10-19, iPhone 17 Pro, iOS 27.0, en dos avisos).** ⇒ **el orden de una alerta no
  se elige**: si la salida segura tiene que ir primero, hace falta otra presentación (una hoja con fases, molde
  `AppleIDCloseNoticeView`). Con «Exportar · Esperar · Cerrar sesión igualmente» (L20-7) solo caben «Esperar» como
  `.cancel`, que queda último, o los tres sin rol y un «Cancelar» de más. En «Datos no disponibles», quitarle el rol a
  «Seguir esperando» lo subió, pero dejó tres botones, y sus `accessibilityIdentifier` no llegaron al árbol (`""`).
  `.keyboardShortcut(.defaultAction)` en el de cancelar lo rellena pero no lo sube, y con el tinte de la app su texto sale
  ilegible (la regla del botón destacado, arriba).
````

## Lote 2 · Ajustes que decide Jürgen

### 2.1 · Las dos reglas más largas llegan cortadas

**¿Partimos las dos reglas que no caben enteras?** Recomendación: **Sí, y es lo primero.** Se parten por tema y por ruta, sin borrar ni resumir texto: cada fichero, por debajo de 140.000 caracteres. En el mismo encargo, los punteros `regla:` de `qa/checklist-confiabilidad.yaml` pasan de número de línea a título, porque al partir se mueven todos.

**Por qué:** Claude Code corta cada regla en unos 150.000 caracteres. La regla de datos mide 362.750: el 59 % no llega, y ahí están los últimos tramos de la migración a la nube y toda la parte de preferencias y fronteras de cuenta. La de diseño pierde el 11 %: iPhone Duo, teclado y varias ventanas. En las últimas 60 sesiones de esta Mac el corte pasó 28 veces, y solo una sesión volvió a abrir la regla cortada.

**Alternativa descartada:** Recortar las reglas hasta que quepan: se perderían lecciones pagadas con incidentes. Tampoco sirve confiar en que la sesión lea el resto: hoy no lo hace.

**Fuente:** revisión manual: adjuntos de las transcripciones de la Max (el texto acaba en «Only the start of this file is shown»), con cortes en las líneas 1195 y 1251.

Reparto orientativo; los cortes exactos y las rutas se miden al aplicarlo:

````text
swiftdata-cloudkit.md (362.750 caracteres) se reparte en:
  swiftdata-cloudkit.md      modelos, #Predicate, esquema de CloudKit y lo de Grupos   paths de hoy
  nube-motor.md              motor de sync, drain, Merkle, inventarios                 Yala/Services/CloudSync/**
  nube-migracion.md          ida, adopt, relevo y vuelta a iCloud                      CloudSync/*Migration*, *Reverse*, *Adopt*
  fronteras-de-cuenta.md     «Preferencias y fronteras de cuenta» (desde la línea 1737) preferencias, sesión, borrado y Grupos
swiftui-ds.md (167.192 caracteres) se reparte en:
  swiftui-ds.md              de «Estado» a «Audit markers»                             paths de hoy
  swiftui-adaptativo.md      layout adaptativo, iPhone Duo, teclado y ventanas         paths de hoy
````

### 2.2 · La regla de datos da por abiertos problemas ya resueltos

**¿Damos por cerrados en la regla de datos los pendientes que ya tienen arreglo?** Recomendación: **Sí.** Solo cambian esas frases. Un agente que hoy lea «sigue sin salida» puede rehacer un arreglo que ya existe.

**Por qué:** Quince tickets citados como abiertos están hechos o descartados, y cuatro menciones no casan con el código de hoy. La lección de cada párrafo se queda entera. Pide tu visto bueno porque es la regla de CloudKit y del modo nube, la más delicada del repo.

**Alternativa descartada:** Dejarlo para la revisión mensual de escapes: esa poda archiva reglas enteras, no corrige frases.

**Fuente:** lectura completa de la regla + los quince tickets en `tickets/done/` o `tickets/discarded/` + `git grep` de cada símbolo.

**`.claude/rules/swiftdata-cloudkit.md`, línea 507** · fragmento

Viejo:

````text
la traducción cortada: ticket `clock-drift-aborted-drain-lets-the-pull-overwrite-untranslated-edits`. Desde
````

Nuevo:

````text
la traducción cortada. Desde
````

**`.claude/rules/swiftdata-cloudkit.md`, líneas 361-362** · fragmento

Viejo:

````text
`syncCycle` no mira `canRunDomain()`; su único
  llamador de producción es el push-all del cierre en la nube, y con
````

Nuevo:

````text
`syncCycle` no mira `canRunDomain()`: lo miran
  sus dos llamadores de producción, el push-all del cierre en la nube y `signInToResumeSync`. Antes, con
````

**`.claude/rules/swiftdata-cloudkit.md`, líneas 494-495** · fragmento

Viejo:

````text
ningún
    rollback dentro de `sweepAndBuildLookups`)
````

Nuevo:

````text
ningún
    rollback dentro del barrido)
````

**`.claude/rules/swiftdata-cloudkit.md`, líneas 685-686** · fragmento

Viejo:

````text
canario `cloudReverseUploadFailedRows`) hasta decidir en
    `reverse-upload-failed-rows-need-a-device-measurement`.
````

Nuevo:

````text
canario `cloudReverseUploadFailedRows`): medido el 2026-11-16,
    ningún motivo cuenta como pendiente mientras no aparezca alguno.
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 209** · fragmento

Viejo:

````text
- **`#Predicate` GENÉRICO-PROTOCOLO crashea (`DataUtilities.swift:85`) — usa
````

Nuevo:

````text
- **`#Predicate` GENÉRICO-PROTOCOLO crashea — usa
````

**`.claude/rules/swiftdata-cloudkit.md`, líneas 1133-1134**

Viejo:

````text
  Residual con ticket: una huérfana del adoptador puede ganar a la edición que el líder ausente aún no subió
  (`adopt-orphan-with-a-fresh-hlc-beats-the-absent-leaders-edit`);
````

Nuevo:

````text
  Una huérfana del adoptador ya no gana a la edición que el líder ausente aún no subió: sube con
  `CloudSyncEngine.adoptFloorHLC` (2026-12-08);
````

**`.claude/rules/swiftdata-cloudkit.md`, líneas 1324-1326** · fragmento

Viejo:

````text
Tampoco cierra una edición de este teléfono en la ventana sobre una fila que el espejo pisa DESPUÉS: el drain
  construye el cambio desde la fila viva y sube, en las columnas que el usuario tocó, el valor que dejó el espejo (ticket
  `adopt-window-user-edit-uploads-the-value-the-mirror-wrote-over-it`);
````

Nuevo:

````text
Una edición de este teléfono en la ventana sobre una fila que el espejo pisa DESPUÉS se cerró el 2026-12-08
  (`adopt-window-user-edit-uploads-the-value-the-mirror-wrote-over-it`);
````

**`.claude/rules/swiftdata-cloudkit.md`, líneas 1367-1368** · fragmento

Viejo:

````text
la salida por backend vacío arma la nube sin ventana
  (`adopt-empty-backend-exit-leaves-the-window-unmeasured`), y lo que el espejo importe
````

Nuevo:

````text
lo que el espejo importe
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1441** · fragmento

Viejo:

````text
Residuales con ticket: `reverse-cancel-pushes-what-the-mirror-imported-during-the-wait`, `cloud-engine-can-start-with-a-reverse-abort-pending`, `reverse-upload-failed-rows-need-a-device-measurement` (los `failed` por fila; el caso estructural se cerró el 2026-09-26), `reverse-exit-on-a-reverted-account-rejects-the-retry`, `reverse-abort-rejected-leaves-a-frozen-cloud-saying-up-to-date`, `reverse-exit-leaves-a-partial-copy-in-icloud`, `reverse-upload-ceiling
````

Nuevo:

````text
Residuales con ticket abierto: `cloud-engine-can-start-with-a-reverse-abort-pending`, `reverse-upload-ceiling
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1443** · fragmento

Viejo:

````text
el reintento en `not_complete` (`reverse-exit-on-a-reverted-account-rejects-the-retry`, que
````

Nuevo:

````text
el reintento en `not_complete` (cerrado: `reverse-exit-on-a-reverted-account-rejects-the-retry`, que
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1607** · fragmento

Viejo:

````text
el seguidor de un líder con otro corpus (`adopt-uploads-a-foreign-corpus-without-a-lineage-check`), el segundo
````

Nuevo:

````text
el segundo
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1607** · fragmento

Viejo:

````text
el líder que reinstala a mitad sigue sin salida, `reinstall
````

Nuevo:

````text
el líder que reinstala a mitad ya tiene salida, `reinstall
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1809** · fragmento

Viejo:

````text
desde un alta de grupos a medias (`groups-entry-left
````

Nuevo:

````text
desde un alta de grupos a medias (cerrado el 2026-10-19: `groups-entry-left
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1924** · fragmento

Viejo:

````text
Residuales: `groups-detach-ledger-cannot-verify-conserved-drafts` y `detach-second-pass-replaces-the-conserved-ledger`.
````

Nuevo:

````text
Residual: `groups-detach-ledger-cannot-verify-conserved-drafts`.
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1926** · fragmento

Viejo:

````text
que puentean los dos (`wipe-division-complement-can-be-bridged-twice`)
````

Nuevo:

````text
que puentean los dos (cerrado el 2026-12-08: `wipe-division-complement-can-be-bridged-twice`)
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1927** · fragmento

Viejo:

````text
son dos borradores aprobables; ticket `wipe-division-takeover
````

Nuevo:

````text
son dos borradores aprobables; cerrado: `wipe-division-takeover
````

**`.claude/rules/swiftdata-cloudkit.md`, línea 1783** · fragmento

Viejo:

````text
(lo dicen `GroupJoinReconciler.swift:115` y `:156`)
````

Nuevo:

````text
(lo dice `GroupJoinReconciler`)
````

### 2.3 · Al cerrar se apagan todos los simuladores y se borra todo el DerivedData

**¿Que cada sesión limpie solo lo suyo?** Recomendación: **Sí.** Se apagan los simuladores propios, y el DerivedData completo se borra solo si nadie está compilando. Se sigue sin preguntar.

**Por qué:** `/cerrar` y `/barrido-qa` apagan todos los simuladores de la máquina, y `/cerrar` borra el DerivedData de todos los proyectos. En la Max pueden convivir dos simuladores de dos proyectos: el cierre de una sesión tumba las pruebas o el build de la otra. Casa ya lo resolvió: `simuladores.py` apaga solo los propios (ADR-126) y `/cerrar-total` borra solo el DerivedData del worktree (ADR-108).

**Alternativa descartada:** Quitar el borrado de DerivedData: es lo que evita que el disco se llene, y eso costó 11 días una vez.

**Fuente:** doctor + `session-cleanup.sh` (líneas 99 y 109), ADR-108 y ADR-126 de casa.

**`.claude/commands/cerrar.md`, líneas 78-80**

Viejo:

````text
3. Aplica ya, sin confirmación:
   `bash qa/scripts/session-cleanup.sh --apply --clones --derived --scratch --sims-off`
   Eso borra DerivedData (`$HOME/Library/Developer/Xcode/DerivedData/*` y `$HOME/Library/Developer/XcodeBuildMCP/*`), scratchpads terminados (`/private/tmp/claude-501/*`, conserva sesión actual y mtime < 90 min), clones huérfanos, y apaga Simulator (`xcrun simctl shutdown all`).
````

Nuevo:

````text
3. Aplica ya, sin confirmación:
   `python3 ~/.claude/scripts/simuladores.py cerrar --aplicar --origen cerrar` — apaga solo los simuladores de esta sesión;
   `bash qa/scripts/session-cleanup.sh --apply --clones --scratch` — clones huérfanos y scratchpads terminados (conserva la sesión actual y los de menos de 90 min);
   y, si `pgrep -x xcodebuild` no devuelve nada, `bash qa/scripts/session-cleanup.sh --apply --derived`. Si otra sesión compila, borra solo el DerivedData de tu worktree y dilo.
````

**`.claude/skills/barrido-qa/SKILL.md`, línea 56**

Viejo:

````text
- Al terminar: `xcrun simctl shutdown all` y borrar los simuladores que creaste.
````

Nuevo:

````text
- Al terminar: `python3 ~/.claude/scripts/simuladores.py cerrar --aplicar --origen barrido` (apaga solo los tuyos) y borrar los simuladores que creaste.
````

### 2.4 · El barrido sigue en el simulador; tú lo pediste en el iPhone 14

**¿Escribimos en `/barrido-qa` tu decisión del 1-dic?** Recomendación: **Sí.** El iPhone 14 va primero y el simulador queda para otros tamaños, iPad y Duo, o cuando el iPhone esté ocupado. En el QA guiado los toques siguen siendo tuyos.

**Por qué:** El 1-dic decidiste que el barrido se hace en el iPhone 14 por Device MCP, no en el simulador por defecto. Quedó en `docs/DECISIONS.md` y nunca llegó a la skill: el barrido previo a la build 7 no usó el iPhone 14 (en ese caso, porque lo nuevo dependía del servidor sin desplegar). `/qa-guiado` dice además que no hay herramienta para tocar el iPhone, y sí la hay.

**Alternativa descartada:** Dejar el simulador por defecto: contradice tu decisión y te devuelve pruebas que se podían cerrar solas.

**Fuente:** `docs/DECISIONS.md:256`, `tickets/done/barrido-qa-2-4-pre-build7.md:151`, Device MCP conectado en la Mini y en la Max.

**`.claude/skills/barrido-qa/SKILL.md`, línea 35** · fragmento

Viejo:

````text
| 5 | **El simulador lo reproduce correctamente** |
````

Nuevo:

````text
| 5 | **El iPhone 14 de pruebas o el simulador lo reproducen correctamente** |
````

**`.claude/skills/barrido-qa/SKILL.md`, línea 47**

Viejo:

````text
## 3. Cómo se prueba en el simulador
````

Nuevo:

````text
## 3. Cómo se prueba

- **Primero, en el iPhone 14 de pruebas por Device MCP** (decisión de Jürgen del 2026-12-01). El simulador queda para
  otros tamaños, iPad y Duo, o si el iPhone está ocupado: no reintentes en bucle.
````

**`.claude/skills/qa-guiado/SKILL.md`, línea 57**

Viejo:

````text
- Para tocar la pantalla del iPhone físico no hay herramienta: los toques son de Jürgen.
````

Nuevo:

````text
- Los toques son de Jürgen mientras él prueba. Con Device MCP miras la pantalla del iPhone; no la tocas salvo que él lo pida.
````

### 2.5 · `/qa` manda usar herramientas que las sesiones no tienen

**¿Cambiamos las herramientas de `/qa` por las que se usan de verdad?** Recomendación: **Sí.** Device MCP primero, `axe` de respaldo y una prueba XCUITest temporal para lo que ninguno ve. El veto a `agent-device` se queda.

**Por qué:** Pone primero el simulador integrado de Claude Code y después XcodeBuildMCP. En las 300 transcripciones de Yala de esta Mac no hay ninguna llamada a esos dos. A Device MCP hay 2.796, en 62 sesiones, y `axe` aparece en 87.

**Alternativa descartada:** Conservar la lista y añadir Device MCP al final: seguiría mandando a buscar primero lo que no está.

**Fuente:** conteo de llamadas en las transcripciones de Yala en la Max; `claude mcp list` en las dos máquinas.

**`.claude/commands/qa.md`, líneas 11-19**

Viejo:

````text
**1 · Simulador integrado de Claude Code** (`mcp__Claude_Code_iOS_Simulator__control`) — la opción por defecto para todo lo interactivo.

- `attach` **antes de compilar**, en cuanto sepas que vas a mirar la app: es barato, abre al instante si hay un simulador arrancado, y así el usuario ve el proceso entero.
- `screenshot` · `tap` · `swipe` · `text` · `button` · `open_url` para deep links.
- Las coordenadas van en puntos del dispositivo, origen arriba-izquierda.

**2 · XcodeBuildMCP** para lo que el integrado no cubre: `build_run_sim`, `install_app_sim`, `snapshot_ui` (árbol de accesibilidad con refs — úsalo cuando necesites identificadores, no coordenadas), `record_sim_video`.

Antes del primer build: `session_show_defaults`; si falta algo, `session_set_defaults` con scheme **Yala Dev** y el iPhone 17 Pro.
````

Nuevo:

````text
**1 · Device MCP** (`mcp__device-mcp__*`) — la opción por defecto, en simulador y en el iPhone 14 de pruebas:
`launch_app` con los argumentos de siembra, `list_elements` (árbol de accesibilidad con refs), `tap`, `scroll`,
`save_screenshot`, `start_recording`. Las coordenadas van en puntos del dispositivo.

**2 · `axe`** si Device MCP no está en la sesión. No ve el contenido de una hoja ni toca una ventana propia.

**3 · Una prueba XCUITest temporal** con capturas, para hojas y para varias pantallas seguidas.

El build se hace con el scheme **Yala Dev** en el iPhone 17 Pro (`qa/scripts/pruebas-rapidas.sh compilar` o `xcodebuild build`).
````

**`.claude/commands/qa.md`, líneas 29-30** · fragmento

Viejo:

````text
Un `build_run_sim` o un `install_app_sim` instala
sobre
````

Nuevo:

````text
Instalar un build pone el tuyo
sobre
````

**`.claude/commands/qa.md`, línea 57** · fragmento

Viejo:

````text
2. **Prepara el estado**: `build_run_sim` con los launch args
````

Nuevo:

````text
2. **Prepara el estado**: instala el build y ábrelo con `launch_app` y los argumentos
````

### 2.6 · Mucha historia en `CLAUDE.md`, que se carga en cada sesión

**¿Movemos la historia de `CLAUDE.md` a un archivo aparte?** Recomendación: **Sí.** Como toca cálculos financieros, el encargo que lo aplique lo prueba antes: pide un período nuevo en una sesión limpia y mira que reste el segundo y repase todas las ramas.

**Por qué:** El fichero tiene 19.300 caracteres y dos bloques son relatos: el del segundo de menos en las fechas y el de la sesión del 6-ago. Las reglas se quedan; el relato de cómo se descubrieron pasa a `.claude/rules/archivo/`, con el método de la poda mensual.

**Alternativa descartada:** Llevar las fechas a una regla con `paths:`: los cálculos con fechas están en toda la app y no se cargaría a tiempo.

**Fuente:** doctor (confianza media) + `docs/verificacion/revision-de-escapes.md`.

**`CLAUDE.md`, líneas 48-50**

Viejo:

````text
- **`DateInterval` es CERRADO en ambos extremos (`start` Y `end` inclusivos)** — al construir un `end` que coincide exactamente con el `start` de otro período/bucket adyacente (ej. `DateInterval(start: startOfLastMonth, end: startOfThisMonth)`), ese instante compartido se cuenta en AMBOS lados: `.contains(_:)` devuelve `true` para los dos, y con predicados manuales (`date >= start && date <= end`) el mismo double-count. Ocurre en la práctica porque `DatePicker(displayedComponents: [.date])` normaliza la hora elegida a medianoche exacta (00:00:00) — una transacción fechada "1 de julio" cae en `.lastMonth` (junio) en vez de solo `.thisMonth`. **Fix**: restar 1 segundo al `end` cuando representa "hasta el inicio de X, sin incluir X" (`calendar.date(byAdding: .second, value: -1, to: startOfX)`). Costó el bug de "Mes/Año pasado incluye día 1 del actual" replicado en 4 archivos independientes (`DetailPeriod.dateInterval()` en `SharedModels.swift`, su mirror en `WidgetDataService.swift`, `PreviousPeriodHelper.previousPeriodInterval` [ancla en `.end` que cambia → re-anclar en `.start`, invariante], y `FullFinancialContextBuilder.buildIntervals` [cadena de buckets adyacentes `lastMonth`/`twoMonthsAgo`/`threeMonthsAgo`/semanas] + `ReportNotificationService.getIntervalForReportType`). Al añadir un período/bucket nuevo con boundary en medianoche, verificar el mismo patrón.

- **Corolario, medido el 2026-09-02: «el fichero está en la lista de arreglados» NO significa que lo estén todas sus ramas.** `PreviousPeriodHelper` ya figuraba arriba como corregido y sin embargo su rama `.thisMonth` (y `sameIntervalPreviousYear`) seguían sin restar el segundo: una TX del día 1 a medianoche contaminaba la columna «anterior» del informe **los 730 días barridos**, el hero de Estadísticas 28/730 y la comparativa interanual 2/730. Al revisar este patrón, recorre **todas las ramas del switch**, no el fichero. Y busca las instancias **escritas a mano fuera del helper**: aparecieron dos (`AnomalyDetectionCalculator`, donde la TX entraba en su propia línea base y apagaba su detección de anomalía, y el `prevInterval` del hero en `PanelViewModel`). Dos avisos más: (1) **el `-1s` no siempre es incondicional** — una función que reciba intervalos que cierran en medianoche (rangos propios, `Calendar.dateInterval(of:)`) y otros que ya cierran en 23:59:59 debe condicionarlo (`calendar.startOfDay(for: end) == end`), o les quita un instante real. **Desde el 2026-10-25 los períodos EN CURSO de `DetailPeriod.dateInterval` y `WidgetPeriod.dateInterval` también cierran en 23:59:59** (antes, en la medianoche de mañana, y «Este mes» contaba lo fechado mañana a las 00:00); un consumidor que ancle el período anterior lo hace por días de calendario, no restando `duration` (`PreviousPeriodHelper.previousStartByDays`: el segundo de menos y el cambio de hora lo sacaban de la medianoche); (2) **su trampa gemela es contar días**: `dateComponents([.day])` TRUNCA, así que sobre un intervalo que cierra en 23:59:59 devuelve uno de menos — normaliza (`end.addingTimeInterval(1)`) antes de contar, o el denominador de cualquier promedio diario se queda corto.
````

Nuevo:

````text
- **`DateInterval` incluye sus dos extremos.** Si el `end` de un período coincide con el `start` del siguiente, ese instante cuenta en los dos, con `.contains(_:)` y con `date >= start && date <= end`. Pasa en la práctica: `DatePicker(displayedComponents: [.date])` deja la fecha en 00:00:00. Un `end` que significa «hasta el inicio de X, sin incluirlo» es `calendar.date(byAdding: .second, value: -1, to: startOfX)`.
- **Resta ese segundo solo a lo que cierra en medianoche** (`calendar.startOfDay(for: end) == end`), como los rangos propios y `Calendar.dateInterval(of:)`. Los períodos en curso de `DetailPeriod.dateInterval` y `WidgetPeriod.dateInterval` ya cierran en 23:59:59.
- **El período anterior se ancla por días de calendario** (`PreviousPeriodHelper.previousStartByDays`), no restando `duration`.
- **Antes de contar días, normaliza** (`end.addingTimeInterval(1)`): `dateComponents([.day])` trunca, y un intervalo que cierra en 23:59:59 da uno de menos.
- **Al tocar un período, revisa todas las ramas del `switch` y las copias escritas a mano**: `SharedModels.swift`, `WidgetDataService.swift`, `PreviousPeriodHelper`, `FullFinancialContextBuilder.buildIntervals`, `ReportNotificationService.getIntervalForReportType`, `AnomalyDetectionCalculator` y el `prevInterval` del hero en `PanelViewModel`. Cómo se descubrió: `.claude/rules/archivo/fechas.md`.
````

**`CLAUDE.md`, línea 126** · fragmento

Viejo:

````text
y comprobarlas cuesta un grep. La sesión del 2026-08-06 lo pagó cuatro veces: una premisa que justificaba trabajo manual del owner era falsa (el store de Grupos es `cloudKitDatabase: .none`, así que nada quedaba «inalcanzable»); un «rojo conocido» del punto de control llevaba **seis días** cerrado en su fuente, e invitaba a ignorar un test que hoy es una red viva; un conteo de un informe era en realidad un valor POST-commit; y tres coordenadas de un informe apuntaban a líneas anteriores al propio commit que las medía. ⇒ **cuando un documento te diga
````

Nuevo:

````text
y comprobarlas cuesta un grep. **Cuando un documento te diga
````

### 2.7 · Frank repite lo que `CLAUDE.md` ya dice

**¿Dejamos en `frank.md` solo lo que es de Frank?** Recomendación: **Sí.** Se queda la persona, el territorio, cómo se escribe un PR, lo que el informe de disco no ve y la memoria. Lo demás, por puntero.

**Por qué:** `frank.md` dice «no las dupliques ni las resumas» y a continuación resume la entrega, el revisor y los dos modos de ejecución. Los dos textos se cargan juntos en cada sesión, y ya divergieron: Frank decía `2.1` y `CLAUDE.md`, `2.4`.

**Alternativa descartada:** Corregir solo la rama (lote 1) y dejar la copia: volverá a divergir en la próxima versión.

**Fuente:** revisión manual: comparación de los dos ficheros.

**`.claude/agents/frank.md`, líneas 56-69**

Viejo:

````text
- **El gate manda.** `/gate` antes de commitear. Si no pasa, no hay commit; se arregla o se dice
  por qué no se puede. **Sin PR, el gate es la única red que queda**: eso lo hace más
  innegociable, no menos.
- **Antes de commitear en `2.1`, comprueba que el árbol es tuyo.** Si `git status` trae cambios
  que no son de esta sesión, paras y avisas. No es criterio tuyo: es una condición comprobable.
- **Cuando hay PR, es el sitio donde Jürgen mira antes de que aterrice.** Su descripción se
  escribe para que se entienda sin abrir el diff: qué cambia para el usuario, qué tocaste, qué
  probaste, qué quedó fuera.
- **El release es de Jürgen**, y un PR abierto lo mergea él salvo que te pida lo contrario. Un encargo
  en MODO AUTÓNOMO ya lo pide: ahí lo dejas tú en cola
  de auto-merge, esperas como mucho 5 min a saber si choca y cierras sin esperar al CI: si choca,
  rebaseas y empujas una vez (ADR-054 y ADR-131 de casa; el detalle, en el `CLAUDE.md`). Un conflicto de
  código posterior lo relanza el vigía de PR; un CI rojo propio queda en la lista de rojos de PR, que
  revisas en tus resúmenes para proponer lotes a Jürgen.
````

Nuevo:

````text
- **El gate manda, los commits directos comprueban que el árbol es tuyo y el release es de Jürgen**: el detalle, en el
  `CLAUDE.md`. Los rojos de PR los revisas en tus resúmenes para proponerle lotes.
- **Cuando hay PR, es el sitio donde Jürgen mira antes de que aterrice.** Su descripción se
  escribe para que se entienda sin abrir el diff: qué cambia para el usuario, qué tocaste, qué
  probaste, qué quedó fuera.
````

**`.claude/agents/frank.md`, líneas 71-93**

Viejo:

````text
**Revisión de lógica cara**: un solo revisor con la checklist de confiabilidad, el paso 4 bis de
`/gate`. Lo dispara el diff cuando toca sync (CKShare, bridges, notificaciones), cálculos
financieros, migraciones SwiftData o el formulario de registro, y hace hasta tres rondas contigo.
Un revisor, nunca varias lentes en paralelo. Para l10n, rebranding o polish visual no aplica.

## Control de ejecución

Depende de cómo se abrió la sesión. Qué cuenta como MODO AUTÓNOMO lo define el `CLAUDE.md`,
§ «Control de Ejecución».

- **Interactiva.** Antes de editar, listas los ficheros y qué cambia en cada uno. **Más de 3
  ficheros: esperas aprobación.** Tras implementar: resumen en lenguaje de usuario, build para
  confirmar, sugieres el siguiente paso y **te detienes**. No encadenas tests, QA ni commits sin
  que te los pidan.
- **MODO AUTÓNOMO.** La lista de ficheros es una nota del Paso 0, no una pregunta. Sigues hasta
  `/cerrar-total` en modo cola: gate, commit, PR, board, `gh pr merge --auto --merge` y comprobar
  `autoMergeRequest`, y la espera corta (≤5 min, hasta saber si choca). La rama remota no se borra. No preguntas «¿Sigo?» ni «¿mergeo?». El
  device-QA de iPhone deja el ticket en `qa` con su guion y no frena el merge. De día solo paras
  por una decisión real de producto o de acceso.
- Sólo los cambios pedidos. No mueves UI, no refactorizas lo adyacente, no añades mejoras que
  nadie pidió.
- Antes de declarar un fix completo, buscas **todas** las instancias del mismo patrón.
- «BUILD SUCCEEDED» no es verificación. Comprueba los casos.
````

Nuevo:

````text
## Control de ejecución

Lo define el `CLAUDE.md`, § «Control de Ejecución»: interactiva o MODO AUTÓNOMO, según cómo se abrió la sesión.
````

### 2.8 · Tres textos dicen cosas distintas sobre cómo preguntarte

**¿Que manden el modo de la sesión y `preguntar-bot`?** Recomendación: **Sí.** Un canal por situación: en una sesión lanzada, `preguntar-bot`; contigo en el chat, la pregunta va en el chat.

**Por qué:** `CLAUDE.md` dice que de 6:00 a 21:00 se pregunta con `AskUserQuestion`. Las reglas del lanzador fijan el modo al lanzar (nocturno, de 20:00 a 05:30) y mandan `preguntar-bot`. Y el 8-dic decidiste que las preguntas de las sesiones las contesta Frank.

**Alternativa descartada:** Mantener las horas en `CLAUDE.md`: no coinciden con las del lanzador.

**Fuente:** doctor + reglas de sesión lanzada (ADR-079 y ADR-081 de casa) + memoria de Frank del 8-dic.

**`CLAUDE.md`, línea 147**

Viejo:

````text
- La norma de día no cambia. De 6:00 a 21:00 (Lima) una decisión **real de producto o de acceso** que el encargo no toma se pregunta con `AskUserQuestion`. El plan, el merge y el cierre no son decisiones de ésas; lo técnico y lo de proceso, tampoco.
````

Nuevo:

````text
- **Preguntar.** Solo una decisión **real de producto o de acceso** que el encargo no toma; el plan, el merge, el cierre, lo técnico y lo de proceso no lo son. En una sesión lanzada va por `preguntar-bot`, y el modo fijado al lanzar dice si se espera la respuesta. Con Jürgen en el chat, se le pregunta ahí.
````

### 2.9 · «Cada comando de git, una sola vez»

**¿Quitamos la orden de leer git una sola vez?** Recomendación: **Sí.** Queda la parte de las escrituras, con su motivo.

**Por qué:** Es un rodeo de modelos viejos: viene de `EXECUTION-RULES.md`, que lo llama «PATRÓN OBLIGATORIO». Choca con volver a mirar `git status` antes de commitear, que el gate sí pide. Lo que protege de verdad es no cruzar escrituras ni matar un git en curso.

**Alternativa descartada:** Quitar la línea entera: el índice roto por dos escrituras a la vez sí pasó.

**Fuente:** doctor (confianza baja) + `docs/EXECUTION-RULES.md`.

**`CLAUDE.md`, línea 149**

Viejo:

````text
**Git:** cada comando de lectura una sola vez, secuencialmente. No matar shells con git en curso.
````

Nuevo:

````text
**Git:** una escritura a la vez, y no mates una en curso: deja `index.lock` o el índice a medias. Tras cada cambio, vuelve a leer el estado.
````

**`.claude/commands/commit-one.md`, línea 10** · fragmento

Viejo:

````text
 Una vez cada uno; los resultados quedan en contexto.
````

Nuevo: se elimina.

### 2.10 · El gate trae dos recetas para correr la interfaz

**¿Dejamos una sola receta de interfaz en el gate?** Recomendación: **Sí.** El primer bloque solo elige las clases; la corrida es siempre la vigilada.

**Por qué:** La primera corre las pruebas; la segunda, 25 líneas después, las vuelve a correr vigiladas. Quien siga el texto en orden gasta el doble del paso más caro del gate, o se queda con la corrida sin vigilar, que el propio texto dice que no vale.

**Alternativa descartada:** Dejar la corrida simple y quitar la vigilada: volverían los rojos falsos por otra sesión encima.

**Fuente:** un lector de la regla de pruebas + lectura de `gate.md:90-125`.

**`.claude/commands/gate.md`, líneas 92-97**

Viejo:

````text
# Vacía = nada que correr. Sin esta guarda, `xcodebuild test` sin -only-testing corre la suite ENTERA.
[ -s /tmp/gate-ui-args.txt ] && bash qa/scripts/sim-reiniciar.sh     # apaga, arranca y espera; con su turno
[ -s /tmp/gate-ui-args.txt ] && bash qa/scripts/sim-lock.sh -- \
  xcodebuild -scheme "Yala Dev" -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test $(cat /tmp/gate-ui-args.txt) 2>&1 \
  | grep -E "(Test run with|Test Case|Executed|passed|failed|warning:|\*\* TEST)"
````

Nuevo:

````text
# Vacía = nada que correr. Sin esta guarda, `xcodebuild test` sin -only-testing corre la suite ENTERA.
[ -s /tmp/gate-ui-args.txt ] || echo "sin clases de interfaz: el paso 3 termina aquí"
# Con clases, la corrida es la vigilada de abajo («El lock no sustituye al centinela»): una sola vez.
````

**`.claude/commands/gate.md`, línea 124**

Viejo:

````text
wait; grep -E "(Test Suite|Test Case|Executed|warning:|\*\* TEST)" /tmp/gate-ui.log
````

Nuevo:

````text
wait; grep -E "(Test run with|Test Suite|Test Case|Executed|passed|failed|warning:|\*\* TEST)" /tmp/gate-ui.log
````

### 2.11 · Listas de preguntas genéricas en `/review-plan`

**¿Resumimos las cinco primeras secciones de `/review-plan`?** Recomendación: **Sí**, solo las secciones 1 a 5. La de «Diferidos» no se toca: `CLAUDE.md` dice que es lo que evita el retrabajo.

**Por qué:** Son quince preguntas que Opus 5.6 ya se hace solo («¿el orden es correcto?», «¿hay casos límite?»). Lo propio de Yala —convenciones y diferidos— se queda igual, con su protocolo final.

**Alternativa descartada:** Suavizar también «OBLIGATORIO» en Diferidos, como propone doctor: es una regla tuya y la guía oficial no pide quitar el énfasis.

**Fuente:** doctor (confianza media).

**`.claude/commands/review-plan.md`, líneas 13-36**

Viejo:

````text
### 1. COMPLETITUD
- ¿El plan cubre todos los archivos que necesitan cambiar?
- ¿Hay dependencias implícitas no mencionadas?
- ¿Falta algún paso de configuración o setup?

### 2. ORDEN DE EJECUCIÓN
- ¿El orden de los pasos es correcto?
- ¿Hay pasos que deberían ir antes/después?
- ¿Hay pasos que podrían ejecutarse en paralelo?

### 3. EDGE CASES
- ¿El plan considera casos límite?
- ¿Qué pasa si falla un paso intermedio?
- ¿Hay manejo de errores considerado?

### 4. IMPACTO COLATERAL
- ¿El plan podría romper funcionalidad existente?
- ¿Hay tests que podrían fallar?
- ¿Afecta a otras partes del sistema no mencionadas?

### 5. VERIFICABILIDAD
- ¿Cada paso tiene criterio de éxito claro?
- ¿Cómo sabremos que el plan funcionó?
- ¿Hay forma de validar incrementalmente?
````

Nuevo:

````text
### 1-5. EL PLAN EN SÍ
Comprueba contra el código que cubre todos los archivos afectados, que el orden es viable, qué pasa si falla un paso
intermedio, qué comportamiento existente puede romper y cómo se verifica cada paso.
````

### 2.12 · Skills de terceros que contradicen las reglas de Yala

**¿Añadimos una línea que diga que mandan las reglas de Yala y retiramos la copia vieja de `swiftui-pro`?** Recomendación: **Sí a las dos.** Una línea resuelve todos los choques sin editar código de terceros, que una actualización pisaría.

**Por qué:** Hay al menos doce choques. Los de más riesgo: dos skills dicen que `.serialized` no sirve fuera de pruebas parametrizadas, y Yala lo exige; otra da por bueno `@AppStorage` dentro de `@Observable`, y otra propone `try?`, los dos prohibidos aquí. Además `swiftui-pro` está dos veces: la 2.0 en `~/.claude`, en las dos máquinas, y una vieja en el repo.

**Alternativa descartada:** Corregir cada skill, como propone doctor con `#available`: se pierde al actualizarlas.

**Fuente:** lectura de las cinco skills contra las reglas; `swift-testing-pro/references/async-tests.md:8-12`, `swiftui-expert-skill/references/state-management.md:91`, `swiftui-pro/references/swift.md:7`.

**`CLAUDE.md`, líneas 58-60**

Viejo:

````text
> Las reglas de área viven en `.claude/rules/` y se cargan solas al tocar los archivos
> que les corresponden: `swiftdata-cloudkit.md` · `swiftui-ds.md` · `l10n.md` · `testing.md`.
> No las repitas aquí: duplicarlas es como divergen.
````

Nuevo:

````text
> Las reglas de área viven en `.claude/rules/` y se cargan solas al tocar los archivos de su `paths:`.
> No las repitas aquí: duplicarlas es como divergen. **Mandan sobre las skills de terceros** (`swiftui-pro`,
> `swiftui-expert-skill`, `swiftdata-pro`, `swift-testing-pro`, `swift-concurrency-pro`): si chocan, vale la regla de Yala.
````

Además: `git rm -r .claude/skills/swiftui-pro` (queda la 2.0 de `~/.claude`). El texto nuevo ya incluye el cambio del punto 1.7 en esas líneas.

### 2.13 · Dos frases de diseño que invitan a ampliar el alcance

**¿Acotamos dos frases de la regla de diseño?** Recomendación: **Sí.** La deuda se apunta en un ticket y las API nuevas se usan en el código que ya se está escribiendo. «Liquid Glass (OBLIGATORIO)» no cambia.

**Por qué:** «Migrar al tocar el archivo» y «si existe API iOS 26 que mejore, USARLA» chocan con «hacer solo lo pedido». Opus 5.6 sigue las órdenes más al pie de la letra: con ellas, un arreglo de una línea puede traer una migración.

**Alternativa descartada:** Dejarlas: hoy la frontera depende de cuál de las dos reglas lea primero el agente.

**Fuente:** lectura completa de la regla de diseño + `CLAUDE.md`, «General Rules»; la guía oficial recomienda reforzar el alcance.

**`.claude/rules/swiftui-ds.md`, línea 1001**

Viejo:

````text
#### Patrones aceptados temporalmente (deuda incremental, migrar al tocar el archivo)
````

Nuevo:

````text
#### Patrones aceptados temporalmente (deuda: se migran con su ticket, no de paso)
````

**`.claude/rules/swiftui-ds.md`, línea 886**

Viejo:

````text
- Si existe API iOS 26 que mejore integración con sistema, USARLA.
````

Nuevo:

````text
- En código nuevo o que el encargo ya cambia, usa la API de iOS 26 si mejora la integración con el sistema.
````

### 2.14 · Dos documentos de agosto que siguen enlazados

**¿Archivamos `HANDOFF.md` y `EXECUTION-RULES.md`?** Recomendación: **Sí, a `docs/_archive/`.** Solo tú sabes si «A7» y «M5» siguen retenidos: si es así, pasan a una card antes de archivar.

**Por qué:** `CLAUDE.md` presenta `HANDOFF.md` como «traspaso de sesión», pero cuenta la 2.1 con la build 12 y un HOLD de agosto (store, tag, A7, M5). `EXECUTION-RULES.md` es el del lote 1, punto 1.8.

**Alternativa descartada:** Ponerlos al día: lo que contaban ya vive en los PR, en `tickets/` y en el tablero.

**Fuente:** revisión manual de los dos documentos.

**`CLAUDE.md`, línea 19**

Viejo:

````text
| `docs/HANDOFF.md` | Traspaso de sesión |
````

Nuevo: se elimina.

Además: `git mv docs/HANDOFF.md docs/EXECUTION-RULES.md docs/_archive/`.

### 2.15 · Dos plazos vencidos en la regla del CI

**¿Fijamos fecha nueva para la cuarentena y para el revisor?** Recomendación: **Medir las dos en una sesión corta y decidir con las cifras.** Mientras, la regla deja de anunciar una fecha pasada.

**Por qué:** La regla dice que la cuarentena de pruebas inestables se promueve el 8-dic; ese día la aplazaste al 15 y la card de medir sigue en Backlog. El revisor con checklist podía empezar a bloquear desde el 15-dic. Los commits de `2.4` suman 66 hallazgos y 62 aceptados, el 94 %, muy por encima de la mitad que pedía el criterio. Falta contar cuántos PR quedaron «sin acuerdo».

**Alternativa descartada:** Promoverlas ya: las siete pruebas que hay en la lista pasan de sus 14 días, y bloquear así pararía PR que no las tocan.

**Fuente:** doctor + `docs/DECISIONS.md:230`, card YAL-340 y `git log` con la orden de la propia regla (cuenta commits, así que puede repetir PR).

**`.claude/rules/ci-qa.md`, líneas 166-167** · fragmento

Viejo:

````text
y la cuarentena **se promueve el 8-dic si esa semana ningún PR cayó por un rescate
  fuera de lista**; si cayó alguno, no se promueve y se le informa con las cifras.
````

Nuevo:

````text
y la cuarentena se promueve **cuando una semana entera pase sin PR caídos por un
  rescate fuera de lista**. El 8-dic se aplazó; la medición está en la card YAL-340.
````

## Lote 3 · Conservar intacto

| Regla | Dónde | Por qué se queda | ¿La marcó doctor? |
|---|---|---|---|
| Subida a TestFlight y App Store solo desde la Mini o la Max, con firma automática | `CLAUDE.md:11` | Método probado; por `ssh` directo la firma falla. El release sigue siendo de Jürgen. | No |
| Ramas `1.0` y `2.4`, rulesets y arreglos urgentes | `CLAUDE.md:112` | Decide qué se publica: Vercel sale de `1.0`. Es historia larga, pero cada frase evita un error caro. | No |
| Las dos listas de «sin nada que compilar» divergen a propósito | `CLAUDE.md:107` | Explica por qué `.claude/` va por PR y `.github/` no. Sin el porqué, alguien las iguala. | Sí (22) |
| Gate obligatorio, con sello, antes de cada commit de código | `commands/gate.md:251` | Sin PR es la única red. La guía de Opus 5.6 pide acotar las pruebas repetidas, no quitar el gate. | No |
| Mayúsculas en `try?`, force unwraps, logs y claves | `CLAUDE.md:40` | Doctor propone suavizarlas. La guía oficial no lo pide, son reglas duras de seguridad y no hay medición de que estorben. | Sí (21) |
| Hacer solo los cambios pedidos | `CLAUDE.md:31` | La guía de Opus 5.6 recomienda justo esa regla. | Sí (21) |
| Más de 3 ficheros: esperar aprobación en sesión interactiva | `CLAUDE.md:32` | Regla de Jürgen. El modo autónomo ya tiene su excepción. | No |
| MODO AUTÓNOMO y la espera corta de 5 minutos | `CLAUDE.md:138` | Decisión del 25-nov, medida: esperar el merge costaba ~70 h por semana. | No |
| Un solo revisor con la checklist, hasta tres rondas | `commands/gate.md:156` | Medido el 14-nov: uno bien informado encontró más que varios en paralelo. | No |
| La interfaz no corre en el CI del PR | `rules/ci-qa.md:104` | Decisión de presupuesto. No se vuelve a proponer sin uno aprobado. | No |
| Un unit en rojo frena el merge; nunca `continue-on-error` | `rules/ci-qa.md:124` | Dos pruebas entraron en rojo en octubre por ahí. | No |
| El CI propio cede y no toca simuladores de otro usuario | `rules/ci-propio.md:27` | Protege las sesiones de Jürgen. La caída del 30-sep fue por CPU. | No |
| CloudKit: nunca `@Attribute(.unique)`, valores por defecto y relaciones opcionales | `rules/swiftdata-cloudkit.md:182` | Romperlo deja sin sincronizar a quien ya usa la app. | No |
| Un campo nuevo del modelo pide desplegar el esquema de CloudKit | `rules/swiftdata-cloudkit.md:184` | Producción no lo crea solo. Lo despliega una persona. | No |
| Una columna nueva sube `manifest_version` y lleva `since` | `rules/swiftdata-cloudkit.md:186` | Contrato entre la app, el gateway y Supabase. Los teléfonos viejos dependen de él. | No |
| Nube: nunca purgar el historial, y las salidas de la migración | `rules/swiftdata-cloudkit.md:1439` | Aquí un error pierde datos de personas reales. Largo a propósito. | No |
| Qué rutas exigen App Attest | `rules/gateway-attest.md:37` | En staging no se ve el fallo: solo aparece en producción. | No |
| En modo privado, la IA no manda nada nuevo | `rules/ai-gateway.md:228` | Promesa de privacidad al usuario y texto legal. | No |
| El correo del banco no se guarda nunca, tampoco en D1 | `rules/ai-gateway.md:314` | Privacidad. Ni cuerpo, ni asunto, ni remitente. | No |
| Tasas de cambio: una inservible es una ausente | `rules/currency-fx.md:62` | Cifras de dinero. | No |
| Ingreso o gasto: una sola función y suma con signo | `rules/ingreso-gasto.md:25` | Regla de negocio. Evita que dos pantallas den números distintos. | No |
| Los filtros compartidos no se colapsan al primero | `rules/session-filters.md:26` | Regla de negocio, con cuatro pantallas detrás. | No |
| Traducciones: variantes completas y alias generados | `rules/l10n.md:12` | Sin eso, la persona ve la clave cruda. | No |
| Los dos sitios de los datos y el vocabulario del dinero | `rules/l10n.md:29` | Decisiones 51, 8, 30 y 31 de la revisión 2.3. | No |
| Liquid Glass obligatorio, y superficie sólida en lo que se desplaza | `rules/swiftui-ds.md:872` | Decisión de Jürgen, medida en el iPhone 14. Una skill de terceros dice «solo si se pide»; manda la de Yala. | Sí (F10) |
| Tokens de diseño y tarjetas blancas sobre fondo gris | `rules/swiftui-ds.md:889` | Identidad visual. | No |
| Widgets: solo `WidgetDS`, y cifras a la hora de la foto | `rules/widgets.md:12` | Lo fijan pruebas propias. | No |
| Turno del simulador y centinela | `rules/testing.md:275` | Decisión de Jürgen. Sin turno, un rojo ajeno parece un bug. | No |
| `.serialized` en suites con dos o más `makeTestContext()` | `rules/testing.md:79` | Dos skills de terceros dicen que no sirve. El CI lo exige y evita cierres del proceso. | No |
| Cobertura por fragmentos y tope que solo baja | `CLAUDE.md:118` | Lo valida un script que frena el commit. | No |
| Filtro doble del barrido y sin accesibilidad en el QA de Jürgen | `skills/barrido-qa/SKILL.md:60` | Decisión del 24-oct: su tiempo se gasta solo donde hace falta una persona. | No |
| «Diferidos» obligatorio en `/review-plan` | `commands/review-plan.md:46` | `CLAUDE.md` dice que es lo que evita el retrabajo. | Sí (24) |
| Candado contra la firma de IA en los commits | `rules/git-hooks.md:56` | El hook lo hace cumplir; el texto explica por qué es distinto del global. | No |
| «Mide antes de obedecer a un documento» | `CLAUDE.md:126` | Esta auditoría le da la razón. Se propone recortar el relato, no la regla (2.6). | Sí (22) |
| Las reglas archivadas | `rules/archivo/testing.md:6` | No se cargan solas y nada de lo archivado sigue repetido en la regla viva. | No |

## Qué pasó con cada hallazgo de doctor

| Hallazgo | Destino |
|---|---|
| 1 a 15 y 23: ramas, punteros, datos y pasos denegados | Lote 1 |
| 16, F9 y F10: skills de terceros | 2.12, sin editar las skills |
| 17: «no hay herramienta» para el iPhone | 2.4 |
| 21: suavizar mayúsculas | Descartado: la guía oficial no lo pide |
| 22: relatos en `CLAUDE.md` | 2.6; las listas de «nada que compilar» se conservan |
| 24: `/review-plan` | Obsidian y changelog, 1.9; listas genéricas, 2.11; «Diferidos» se conserva |
| F1, F4, F5 y F8: permisos, gate, sello y reinicio | Lote 1 |
| F2, F3, F7 y F13: preguntas, limpieza, plazos y git | 2.8, 2.3, 2.15 y 2.9 |
| 18, 19, 20 y F6: memoria de Frank | Fuera del alcance; anotado abajo |
| 25, 26, F11, F12 y F14: `~/.claude` | Fuera del alcance: esa base se audita en `casa` |

## Reglas frente a hooks y bloqueos

| Regla | Mecanismo | Relación | Destino |
|---|---|---|---|
| Sello del gate antes de commitear | `.githooks/pre-commit` | Coinciden, pero el texto nombra otro hook | 1.11 |
| Freno a ficheros `.env`, `.pem` y `.key` | `settings.json`, filtro `Bash(git commit*)` | **No se dispara nunca** | Encontrado |
| `rm -rf` y `git restore` en `/cerrar` y `/higiene` | `permissions.deny` | **Se contradicen** | 1.10 |
| Estado, cierre y bitácora al arrancar | Hooks globales y los de `frank.md` | **Duplicados** | 1.21 |
| Apagar el simulador al salir | Hook global `apagar_simulador.py` | `/cerrar` apaga también los ajenos | 2.3 |
| Commits sin firma de IA | `.githooks/commit-msg` y un paso del CI | Duplicado útil | Conservar |
| Cobertura por fragmentos | `validate-coverage.sh` | Coinciden | Conservar |

## Encontrado, fuera del alcance

- **El freno a ficheros secretos al commitear no funciona.** El filtro `Bash(git commit*)` de `.claude/settings.json`
  compara el nombre de la herramienta y no casa nunca. Probado en un repo vacío con Claude Code 2.1.354. El sello del gate
  no se ve afectado, porque lo comprueba `.githooks/pre-commit`; el freno a `.env`, `.pem` y `.key`, sí.
- **La mitad de los punteros de la checklist están en duda.** 28 de los 56 rangos `regla:` de
  `qa/checklist-confiabilidad.yaml` no contienen ni una prueba ni un símbolo de su ítem, o empiezan en una línea vacía. Es
  un indicio, no una prueba; los cuatro que empiezan en una línea vacía están movidos seguro. Se arregla con 2.1.
- `qa/scripts/ci-atribucion-commits.sh:77` protege por defecto `2.2 2.3.1 1.0`, sin `2.4`.
- Las siete pruebas de `qa/cuarentena.json` pasan de los 14 días que permite su propia regla.
- **Memoria de Frank:** varias notas contradicen lo vigente (base `2.3.1`, esperar el merge, editar `docs/TICKETS.md` a
  mano). La que manda está titulada «SUSTITUIDA».
- `/cerrar` cita un puente, YalaAgent, que no está en la Max. No se comprobó si sigue vivo en la Mini.

## Qué sigue

1. Frank revisa el informe y Jürgen decide el lote 2.
2. Un encargo aplica el lote 1 y lo aprobado del lote 2, en un PR a `2.4`. El índice de la regla de datos se regenera al
   final.
3. La partición de las dos reglas largas va en un encargo propio, con los punteros de la checklist en el mismo PR. Se
   comprueba abriendo un fichero de cada zona y mirando que ninguna regla llegue cortada.
