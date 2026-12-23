# Yala (iOS)

Yala es una app iOS de finanzas personales. Objetivo: entender gastos, cuentas, presupuestos y reportes con claridad.

## Stack

- Swift, SwiftUI, SwiftData (.xcodeproj)
- **Target iOS 26+** — APIs nativas (Liquid Glass, ToolbarSpacer, etc.)
- Schemes: **Yala** (producción) | **Yala Dev** (con toggle Pro y `DEV_BUILD`) | Tests: YalaTests
- Simulador: **iPhone 17 Pro**
- **La subida a TestFlight y a la App Store se hace desde la Mini o la Max** (Jürgen, 10-nov), con el mismo método: firma automática con `-allowProvisioningUpdates` y la llave de `asc`, sin certificado «Apple Distribution» local. El número de build no se escribe en ningún documento: se mira al subir. Archivar y exportar va dentro del tmux de la sesión: por `ssh` directo el llavero no abre y `codesign` falla con `errSecInternalComponent`.
- Modelos SwiftData: la lista es el esquema de `Yala/Utils/SwiftDataConfiguration.swift`, que también crea el ModelContainer. Divisas SSOT en `Yala/Utils/CurrencyUtils.swift` (`CurrencyCode`, 54 divisas).

## Docs (leer cuando sea relevante)

| Archivo | Propósito |
|---------|-----------|
| `/abrir` | Qué está en curso. **No hay fichero de estado** desde el 2026-09-30 (ADR-053 de casa): lo que pasó está en los PRs mergeados, lo que sigue en `tickets/in-progress/` y lo que espera de Jürgen en el tablero (`tablero listar --proyecto yala --asignado jurgen`) |
| `docs/HANDOFF.md` | Traspaso de sesión |
| `docs/DECISIONS.md` | Registro de decisiones |
| `docs/TICKETS.md` | Reglas y schema de tickets. El índice, `docs/TICKETS-INDEX.md`, se genera solo (ignorado por git) |
| `docs/sessions/` | Sesiones vivas; las obsoletas van a `docs/sessions/_archive/` |
| `tickets/` | Tickets vivos (`backlog` · `in-progress` · `qa` · `done` · `blocked` · `discarded`) |
| `qa/README.md` | QA automatizado (suites y scripts) |
| `marketing/` | Árbol vivo de marketing (ficha App Store + screenshots). `Web/` queda en la raíz. |

La SSOT de proceso y tickets es **este repo**. No uses Obsidian / YalaWiki como fuente de verdad. Skills: `/backlog`, `/spec`, `/idea`.

## General Rules

- Hacer SOLO los cambios explícitamente solicitados. No mover UI, refactorizar adyacente, ni añadir mejoras no pedidas.
- Antes de editar, listar archivos a modificar y qué cambia. En sesión interactiva, si son más de 3, esperar aprobación. En **MODO AUTÓNOMO** la lista es una nota y no espera a nadie (ver «Control de Ejecución»).
- Confirmar que rutas referenciadas existen antes de proceder. Si no, preguntar al usuario.
- Evitar refactors grandes innecesarios. No introducir dependencias nuevas sin justificación.
- Mantener separación UI / lógica / SwiftData.

## Reglas inviolables

### Errores y unwraps
- NUNCA `try?` que silencia. Usar `do { try } catch { print("Service: Error: \(error)") }`.
- NUNCA force unwraps sin validación previa (`guard let x = ... else { return }`).
- Logs SIEMPRE dentro de `#if DEBUG` — nunca datos sensibles en producción.
- API keys: NUNCA hardcodear. Usar `Secrets.xcconfig` + `Info.plist` via `Bundle.main.object(forInfoDictionaryKey:)`.


### Cálculos con fechas

- **`DateInterval` es CERRADO en ambos extremos (`start` Y `end` inclusivos)** — al construir un `end` que coincide exactamente con el `start` de otro período/bucket adyacente (ej. `DateInterval(start: startOfLastMonth, end: startOfThisMonth)`), ese instante compartido se cuenta en AMBOS lados: `.contains(_:)` devuelve `true` para los dos, y con predicados manuales (`date >= start && date <= end`) el mismo double-count. Ocurre en la práctica porque `DatePicker(displayedComponents: [.date])` normaliza la hora elegida a medianoche exacta (00:00:00) — una transacción fechada "1 de julio" cae en `.lastMonth` (junio) en vez de solo `.thisMonth`. **Fix**: restar 1 segundo al `end` cuando representa "hasta el inicio de X, sin incluir X" (`calendar.date(byAdding: .second, value: -1, to: startOfX)`). Costó el bug de "Mes/Año pasado incluye día 1 del actual" replicado en 4 archivos independientes (`DetailPeriod.dateInterval()` en `SharedModels.swift`, su mirror en `WidgetDataService.swift`, `PreviousPeriodHelper.previousPeriodInterval` [ancla en `.end` que cambia → re-anclar en `.start`, invariante], y `FullFinancialContextBuilder.buildIntervals` [cadena de buckets adyacentes `lastMonth`/`twoMonthsAgo`/`threeMonthsAgo`/semanas] + `ReportNotificationService.getIntervalForReportType`). Al añadir un período/bucket nuevo con boundary en medianoche, verificar el mismo patrón.

- **Corolario, medido el 2026-09-02: «el fichero está en la lista de arreglados» NO significa que lo estén todas sus ramas.** `PreviousPeriodHelper` ya figuraba arriba como corregido y sin embargo su rama `.thisMonth` (y `sameIntervalPreviousYear`) seguían sin restar el segundo: una TX del día 1 a medianoche contaminaba la columna «anterior» del informe **los 730 días barridos**, el hero de Estadísticas 28/730 y la comparativa interanual 2/730. Al revisar este patrón, recorre **todas las ramas del switch**, no el fichero. Y busca las instancias **escritas a mano fuera del helper**: aparecieron dos (`AnomalyDetectionCalculator`, donde la TX entraba en su propia línea base y apagaba su detección de anomalía, y el `prevInterval` del hero en `PanelViewModel`). Dos avisos más: (1) **el `-1s` no siempre es incondicional** — una función que reciba intervalos que cierran en medianoche (rangos propios, `Calendar.dateInterval(of:)`) y otros que ya cierran en 23:59:59 debe condicionarlo (`calendar.startOfDay(for: end) == end`), o les quita un instante real. **Desde el 2026-10-25 los períodos EN CURSO de `DetailPeriod.dateInterval` y `WidgetPeriod.dateInterval` también cierran en 23:59:59** (antes, en la medianoche de mañana, y «Este mes» contaba lo fechado mañana a las 00:00); un consumidor que ancle el período anterior lo hace por días de calendario, no restando `duration` (`PreviousPeriodHelper.previousStartByDays`: el segundo de menos y el cambio de hora lo sacaban de la medianoche); (2) **su trampa gemela es contar días**: `dateComponents([.day])` TRUNCA, así que sobre un intervalo que cierra en 23:59:59 devuelve uno de menos — normaliza (`end.addingTimeInterval(1)`) antes de contar, o el denominador de cualquier promedio diario se queda corto.

### Documentation & copy
- Describir features desde la perspectiva del USUARIO, no técnica.
- NUNCA fabricar features — solo lo confirmado en scope.
- Copy nuevo: leer `docs/planning/BRAND-VOICE.md`.


> Las reglas de área viven en `.claude/rules/` y se cargan solas al tocar los archivos de su `paths:`.
> No las repitas aquí: duplicarlas es como divergen. **Mandan sobre las skills de terceros** (`swiftui-pro`,
> `swiftui-expert-skill`, `swiftdata-pro`, `swift-testing-pro`, `swift-concurrency-pro`): si chocan, vale la regla de Yala.

## Workflow

```
Captura → Diseño → Construcción → Gate → Commit → QA → Cierre
 /idea     /spec      (sesión)    /gate  /commit-one  /qa   /cerrar
        + Plan Mode
        + /review-plan
```

- **`/spec`** desarrolla el plan dentro del ticket en `tickets/`. Luego **Plan Mode + `/review-plan`** — su sección de "Diferidos" es lo que evita el retrabajo; no la saltes.
- **Construcción**: sesión larga y autónoma. `/verify-ios` para el bucle corto de «¿compila?».
- **Revisión de lógica cara: un solo revisor con la checklist**, en el paso 4 bis de `/gate` (desde el 2026-11-17, en observar). Un script elige los ítems de `qa/checklist-confiabilidad.yaml` que dispara el diff —nube, dinero, migraciones, fechas, formulario de registro— y un agente `revisor-checklist` los repasa en hasta tres rondas; todo se lee de la rama base del lote (`qa/scripts/base-de-la-rama.sh`). Sustituye a la review «con varias lentes»: un revisor bien informado rinde más que varios en paralelo. Para l10n, rebranding o polish visual no aplica.
- **`/gate`** antes de commitear: build ×2, unit, XCUITest de las áreas tocadas, audit y validación del índice. Sella el árbol; el hook de pre-commit comprueba ese sello.
- **`/qa`** es por lotes: una sesión drena varios tickets de `tickets/qa/`, no uno.
- **QA de una versión con Jürgen: dos sesiones, en orden.** `/barrido-qa` prueba en el simulador lo que se pueda y le deja solo lo que pide su iPhone o su aprobación; después `/qa-guiado` lo guía paso a paso en el teléfono.
- **`/cerrar`** al terminar: nada abierto, ticket sincronizado y disco liberado.

### Recarga en caliente (solo simulador, opcional)

Para iterar un ajuste visual sin recompilar: `scripts/hot-reload/hr.sh build`, `launch` y, tras cada
guardado, `hr.sh wait <archivo>` antes de capturar. Solo sirve para **valores dentro de una función**
(espaciado, color o fuente del mismo tipo, texto, lógica). Añadir o quitar un modificador o una vista,
una propiedad guardada, catálogos, assets y archivos de widgets o Share **exigen reconstruir**, y `wait`
lo avisa saliendo con algo distinto de 0. **Cada recarga remonta la pantalla** (`HotReloadRemount`, solo en
DEBUG): se cierra la hoja, el scroll vuelve arriba y la navegación a la raíz; hay que volver a abrirla.
La recarga no sustituye al build: `/gate` antes de commitear, como siempre. Detalle: `docs/hot-reload-swift.md`.

### Dónde se commitea (2026-09-01)

La rama depende de **dónde corre la sesión** —comprobable con un comando— no de quién llegó antes:

| Dónde corre | Cómo entrega |
|---|---|
| **Árbol principal** (`~/Yala`) | Commit directo en `2.4`. Sin rama y sin PR, **también para código**. |
| **Worktree** (`lanzar-sesion`, Grokbot) | Rama + PR, siempre. |

Se comprueba con `git rev-parse --git-common-dir`: si devuelve algo distinto de `.git`, es worktree. «Quién está trabajando primero» NO es comprobable y por eso no es el criterio: dos sesiones que arranquen a la vez se creerían ambas la primera.

Dos condiciones innegociables para commitear directo en `2.4`:

1. **`/gate` en verde.** Sin PR, el gate es la única red que queda. Si no pasa, no hay commit.
2. **El árbol es tuyo.** Si `git status` trae cambios que no son de esta sesión, parar y avisar. Dos sesiones sobre el mismo árbol se arrastran y el aislamiento por hunks no funciona.

**Sin nada que compilar** —diffs que caen ENTEROS en `docs/` · `tickets/` · `marketing/` · `Web/` · `.github/` · `README.md` · `CLAUDE.md` · `LICENSE*`— va directo a `2.4` **desde cualquier sesión**, worktree incluido, y el gate salta a la validación del índice.

Esta lista **ya no es** «la del job `changes` de `.github/workflows/qa.yml` menos `.claude/`». Las dos responden preguntas distintas —«¿hay que compilar antes de commitear?» aquí, «¿puede este diff romper el build?» allí— y divergen en dos sitios, los dos a propósito:

- **`.claude/` está aquí fuera y allí dentro.** Hooks, rules y permisos no rompen el build —por eso el CI los deja pasar— pero cambian cómo trabaja todo el mundo, así que van por PR.
- **`.github/` está aquí dentro y allí fuera** (2026-09-03). En local no hay nada que compilar, así que el gate no aporta; en CI un cambio al workflow **tiene** que disparar la suite, o el CI dejaría de probar sus propios cambios — que es justo lo que hay que evitar después de un día ejecutando cero tests.

**Ramas desde el 9-dic-2026** (antes, desde el 4-dic con 2.3.1 como rama de trabajo): `1.0` es la oficial de la app y de la web —Vercel publica desde ella—, solo admite PR con CI verde y recibe cada versión al publicarse. La 2.3 y la 2.3.1 están publicadas y cerradas en `1.0`; sus ramas se borraron (`2.3.1` el 9-dic, por decisión de Jürgen; su punta es el tag `v2.3.1`). `2.4` es la rama de trabajo: la rama por defecto de GitHub, la de la nocturna, la base de `lanzar-sesion` (`ramas-base.conf` dice `Yala 2.4` en la Mini y en la Max) y la del commit directo del árbol principal. Todo lote parte de `origin/2.4` y abre su PR contra `2.4`; al publicarse, se mergea a `1.0`. Las ramas de integración tienen ruleset con `tests`, `coverage-index` y `gateway`. Un arreglo urgente sobre lo publicado sale de `1.0`, se etiqueta `v2.3.x` y se mergea también a la rama de integración. Un cambio en `Web/` que deba verse ya es un hotfix. Detalle: `docs/FLUJO-RAMAS-Y-HOTFIX.md`.

**El release sigue siendo de Jürgen**, y un PR abierto lo mergea él salvo que pida otra cosa. Un encargo en **MODO AUTÓNOMO ya lo pide**: ahí la sesión deja su propio PR **en cola de auto-merge**, espera como mucho 5 min a saber si choca y cierra sin esperar al CI (ADR-054 y ADR-131 de casa). GitHub lo mergea cuando pasan `tests`, `coverage-index` y `gateway`, que exige el ruleset de la rama de integración (`2.4`). Mergear no es release; subir un build sigue siendo suyo. **Los despliegues que salgan de una sesión (gateway, web u otros) pasan solos a Dan** (Jürgen, 22-dic-2026): la sesión no despliega ni espera la orden de Jürgen, y su cierre dice qué hay que desplegar y qué no funciona hasta entonces. Lo que desaparece es el PR como trámite para el trabajo de una sesión única, no su criterio.

**Documentación: dos superficies, no cinco.** El ticket en `tickets/` (qué y por qué, mientras el trabajo vive) y la regla durable en `.claude/rules/` (lo que el yo-futuro no debe romper). Git y el cuerpo de cada PR ya guardan el qué y el cuándo; `docs/DECISIONS.md` es narrativa de proceso, no bitácora de cada commit.

**Regla QA (contrato anti-drift):** la SSOT de cobertura es `qa/coverage/`: un archivo por área (`qa/coverage/<area>.json`), los fragmentos de cada área (`qa/coverage/<area>/<escenario>.json`) y `qa/coverage/_meta.json` con los baselines; los contadores se calculan, no se guardan (desde el 2026-12-04; validar: `bash qa/validate-coverage.sh`). Al tocar código bajo `Yala/`, en el MISMO commit agregar un fragmento `qa/coverage/<area>/<id-del-escenario>.json` (`scenarioIDs`, `coverage`, `lastVerified` y, si hace falta, `codeGlobs`); **no se edita `<area>.json`**: dos PR de la misma área chocaban siempre ahí, y desde el 19-dic-2026 el validador lo frena. Un área nueva sí se crea como `<area>.json`. Cobertura por clasificación: `deterministic` → XCUITest en `YalaUITests`; `agentic` → `/qa`; `manual` → documentada. El **ratchet** BLOQUEA si el backlog determinista crece respecto a `_meta.backlogBaseline` — escribe el test o baja el baseline conscientemente.

## Corrección de errores

- SIEMPRE buscar TODAS las instancias del mismo patrón antes de declarar un fix completo.
- NO confiar en "BUILD SUCCEEDED" — verificar los casos.
- **Antes de culpar al código, mira el entorno.** Si los XCUITest fallan al lanzar (`RequestDenied`, `xctrunner`), si el simulador se apaga solo o si un build se cuelga: `bash qa/scripts/disk-report.sh`. Con el disco lleno CoreSimulator falla con errores que no mencionan el disco. Ese diagnóstico ya costó 11 días una vez.
- Un «rojo conocido» o una hipótesis descartada **caduca**: si el entorno cambió (versión de Xcode, de macOS, del runtime), vuelve a comprobarla antes de darla por buena.
- **En este repo la documentación envejece más rápido que el código: MIDE antes de obedecerla.** Una coordenada, un conteo, un «rojo conocido, no lo persigas» o un «esto queda inalcanzable» son **afirmaciones verificables**, y comprobarlas cuesta un grep. La sesión del 2026-08-06 lo pagó cuatro veces: una premisa que justificaba trabajo manual del owner era falsa (el store de Grupos es `cloudKitDatabase: .none`, así que nada quedaba «inalcanzable»); un «rojo conocido» del punto de control llevaba **seis días** cerrado en su fuente, e invitaba a ignorar un test que hoy es una red viva; un conteo de un informe era en realidad un valor POST-commit; y tres coordenadas de un informe apuntaban a líneas anteriores al propio commit que las medía. ⇒ **cuando un documento te diga «no mires aquí», mira; y cuando te dé una cifra que vas a reusar, re-mídela.** Corolario al escribir: distingue lo que MEDISTE de lo que INFERISTE, y si citas una línea, cítala del árbol en el que estás.

## Self-Maintenance

Al modificar modelos / servicios / ViewModels: los gotchas nuevos van al fichero de `.claude/rules/` de su área, no a este archivo. Preferencias nuevas (`UserDefaults`): checklist en las rules de área.

## Control de Ejecución

Se bifurca según cómo se abrió la sesión, y eso se lee en el encargo o en el chat: no se adivina.

**Sesión interactiva** (Jürgen delante, sin MODO AUTÓNOMO). Tras implementar: resumen **en lenguaje de usuario** (qué cambia para él), build para confirmar, sugerir el siguiente paso y **detenerse**. No encadenar tests, QA ni commits sin que los pida.

**Diseño visual con Jürgen, en modo manual** (Jürgen, 22-dic-2026). Cuando él lo indique en un trabajo de diseño visual, la sesión queda abierta y no cierra ni mergea sola: le enseña el diseño con referencias de Mobbin y componentes reales de la app, recibe sus comentarios y espera su aprobación final.

**MODO AUTÓNOMO.** Cuenta como tal un encargo con la sección «MODO AUTÓNOMO HASTA TERMINAR», una sesión de la cola en bypass, o Jürgen diciendo «autónomo» o «hasta el final». Ahí se sigue el tren entero sin checkpoints de proceso: implementar → `/gate` → commit → memoria al PR (`python3 scripts/memoria_al_pr.py llevar` antes del push y `limpiar --pr <n>` después; `/cerrar`, bloque 0) → PR → board y el ticket en `tickets/` → `/cerrar-total` en **modo cola** (ADR-054 de casa, §3 bis del skill).

- **Espera corta, no el merge** (Jürgen, 25-nov-2026; ADR-131 de casa, que sustituye a ADR-125). `/cerrar-total` deja el auto-merge puesto (`gh pr merge <n> --auto --merge`) y espera **como mucho 5 min**, solo hasta que GitHub sepa si el PR choca con su base (`esperar_merge.py`, §3 quater del skill). Si choca, la sesión rebasea sobre la base y empuja **una vez**; después cierra sin esperar al CI. Esperar el merge costaba ~70 h de sesión a la semana y en 70 de 74 PR con código acababa en el tope sin verlo. Lo de después lo recoge el vigía de PR de la Mini: un **conflicto de código** encola solo una sesión de arreglo (como mucho 2 por PR; después, card «Espera decisión»), y un **CI rojo propio** no lanza nada: queda en la lista de rojos de PR (`rojos_pr.py leer`), que Frank propone en lotes en sus resúmenes. Nunca `--admin` ni saltarse un check requerido. La espera no cuenta como sesión trabada.
- **En modo cola no se borra la rama remota**: borrarla cierra el PR sin mergear. La borra GitHub al mergear.
- **El parte va en el cuerpo del PR**, que es lo que sobrevive. En modo cola no se escribe estado en la rama principal.
- **No** se pregunta «¿Sigo?» tras listar el plan, toque los ficheros que toque.
- **No** se para tras implementar, ni se deja el PR abierto «para que Jürgen mergee».
- El device-QA de iPhone **no bloquea el merge**: el ticket va a `qa` con su guion y Jürgen lo corre cuando pueda.
- El gate rojo sigue parando: sin gate no hay commit, en ningún modo.
- La norma de día no cambia. De 6:00 a 21:00 (Lima) una decisión **real de producto o de acceso** que el encargo no toma se pregunta con `AskUserQuestion`. El plan, el merge y el cierre no son decisiones de ésas; lo técnico y lo de proceso, tampoco.

**Git:** una escritura a la vez, y no mates una en curso: deja `index.lock` o el índice a medias. Tras cada cambio, vuelve a leer el estado.

**Tags:** semver con prefijo `v` → `v1.0.0`. Nunca sin prefijo ni sin 3 componentes. Única excepción: `v2.1`, que el cierre de 2.1 pidió con ese nombre y convive con `v2.1.0` en el mismo commit.


## Antes de cerrar una release

**Pase de estrés** (ADR-046 de casa): datos de peor caso sembrados por `DevSeed*` / `-uitest-*`,
nunca contra CloudKit de producción. Se miran en el iPhone más pequeño y el más grande, con Dynamic
Type al máximo y en modo oscuro. Lo barato se arregla; lo demás va a `tickets/backlog/`, con
capturas del antes y el después en `qa/evidencia-estres-AAAAMMDD/`. El procedimiento:
`~/Claude/casa/docs/pase-estres.md`.

**Revisión de traducciones** (lote 12.4): `qa/l10n-review/review.py --since <tag anterior>` revisa con Sonnet lo que
cambió en los 16 idiomas, y `apply.py` aplica lo que pasa sus filtros. Cómo y qué no aplica: `qa/l10n-review/README.md`.
