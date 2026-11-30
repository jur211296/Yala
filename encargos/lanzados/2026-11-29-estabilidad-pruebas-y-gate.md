Yala
# Pruebas que no se ensucian entre corridas: «Comercios en común» que no deja «Aportar» apagado, gate que no recrea vacíos los archivos borrados, App Group limpio entre corridas, centinela que vigila corridas con timeout y selector de moneda que espera a la pantalla quieta
---
toca: Yala/App/AppBootstrapper.swift,Yala/Services/ComerciosEnComun/ComerciosEnComun.swift,Yala/App/UITestHooks.swift,YalaUITests/ComerciosEnComun/ComerciosEnComunUITests.swift,.claude/commands/gate.md,qa/scripts/sim-libre.sh,qa/scripts/sim-libre-test.sh,YalaTests/TestSimulatorJanitor.swift,YalaTests/EstabilidadPruebasYGate/,YalaUITests/Support/XCUIApplication+Yala.swift,YalaUITests/EstabilidadPruebasYGate/,tickets/backlog/2026-11-29-comercios-en-comun-uitest-ensucia-el-simulador.md,tickets/done/2026-11-29-comercios-en-comun-uitest-ensucia-el-simulador.md,tickets/backlog/2026-11-29-estabilidad-pruebas-y-gate.md,tickets/done/2026-11-29-estabilidad-pruebas-y-gate.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/textos-grandes-panel-y-registro
---

## Contexto

Cinco fallos de la infraestructura de pruebas que salieron en cierres del 23 al 29-nov-2026 (PR #1144 «selector de cuenta y moneda», #1204 «deuda de gate y docs», #1225 «correo del banco gratis», #1232 «Compartido estándar» y #1233 «calendario de Pagos planificados»). Hacen que corridas sanas salgan rojas o que una sesión le deje basura a la siguiente. Jürgen autorizó encolarlo el 29-nov-2026 a las 14:05 Lima («Encola todo lo que haya»). Son independientes: haz uno por commit. No cambian nada que vea el usuario.

Esperas a `Yala/textos-grandes-panel-y-registro` porque toca `YalaUITests/Support/XCUIApplication+Yala.swift`: arrancas sobre `2.3` con esa sesión ya mergeada.

Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Que se pide

1. **«Comercios en común» ensucia el simulador.** Diagnóstico completo en `tickets/backlog/2026-11-29-comercios-en-comun-uitest-ensucia-el-simulador.md`: la siembra de la prueba (`ComerciosEnComun.prepararParaUITest`, que también apaga la escritura a disco) solo corre en `AppBootstrapper.handleBecameActive`; si llega tarde, el caso de Perfil guarda `aporta = false` en `comercios-en-comun.json` y `-uitest-reset` no lo borra, así que la corrida siguiente de cualquier sesión hereda «Aportar» apagado. Mide primero por qué `handleBecameActive` llega tarde. Arreglo: sembrar también en `bootstrap()` cuando `UITestHooks.isActive` y que `-uitest-reset` borre ese fichero. `ComerciosEnComunUITests` tiene que pasar 3 de 3 seguidas, y dos corridas seguidas no deben dejar «Aportar» apagado. Mueve ese ticket a `tickets/done/`.
2. **El gate recrea vacíos los archivos borrados.** En `.claude/commands/gate.md`, el alcance del `touch` sale de `git status --porcelain | grep -v '^D '`, que filtra los borrados ya en el índice pero no los borrados sin indexar (` D`), así que el `touch` los recrea vacíos (en «Compartido estándar» mordió una prueba de escaneo). Cambia las tres líneas del alcance por una forma que excluya todo borrado (por ejemplo `git diff --name-only --diff-filter=d HEAD` más los sin trackear), y pruébala con un borrado indexado, uno sin indexar y un renombrado. Ver también la nota de memoria `feedback_el_touch_del_gate_tras_un_merge_resucita_borrados.md`.
3. **Estado del App Group que pasa de una corrida a otra.** En la segunda corrida entera de `YalaTests` del 27-nov cayeron 5 casos ajenos de estado del App Group y de `UserDefaults` (idioma, restauración de activación, borrado remoto, aislamiento); solos pasan. Identifica qué claves o ficheros quedan y límpialos al empezar y al terminar la corrida en `YalaTests/TestSimulatorJanitor.swift`. No toques los ficheros de esos 5 casos: si el arreglo los necesita, anótalo como pendiente con el nombre de cada uno. Criterio: dos corridas enteras seguidas en el mismo simulador sin esos 5 rojos.
4. **El centinela no vigila corridas con timeout.** `qa/scripts/sim-libre.sh --vigilar PID` no reconoce una corrida que va envuelta en `timeout` (el PID es el de `timeout`, no el de `xcodebuild`). Que el centinela siga también a los hijos de ese PID. Agrega `qa/scripts/sim-libre-test.sh` con un caso con `timeout` y uno sin él.
5. **El selector de moneda se toca antes de tiempo.** El ayudante `chooseNewTransactionCurrency` de `XCUIApplication+Yala.swift` toca la cápsula de moneda antes de que Nuevo registro termine de moverse (lo sugirió el revisor del PR #1144). Que espere a que la cápsula esté quieta y se pueda tocar, con un tope corto, sin cambiar su firma. Corre las clases que lo usan (`AccountCardPickersUITests`, `FormClarity23UITests`, `TransactionFormDecided02BUITests`) una vez cada una.

Pruebas unitarias nuevas en `YalaTests/EstabilidadPruebasYGate/` y de interfaz en `YalaUITests/EstabilidadPruebasYGate/`, si hacen falta.

Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
  - Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

Dispositivos: tienes permiso para usar un segundo simulador si corres en la Max, o el iPhone 14 por Device MCP (candado de flota: si dice que está ocupado, sigue con el simulador y no reintentes en bucle). Las dos corridas enteras seguidas del punto 3 van en un simulador propio que borras al final. Pipeline serial en la Mini: limpiar → build con `xcodebuild -jobs 2` sin simulador booteado → bootear uno → tests → apagarlo.

Gate: arrancas sobre `origin/2.3`. Justo antes del gate, mira si el PR anterior sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si `2.3` no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.

DerivedData y cachés: al arrancar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen. No toques las de otra sesión viva.

Capturas: sin cambio visible no hacen falta.

Ticket: crea `tickets/backlog/2026-11-29-estabilidad-pruebas-y-gate.md` al empezar y muévelo a `tickets/done/` al terminar.

Cierre: commits y PR sin firma de IA (sin «Co-Authored-By», sin «Generated with»). PR contra `2.3` en auto-merge. Espera como mucho unos 5 minutos por si hay choques, y cierra sin esperar el CI ni el merge. Cierra sola con `/cerrar-total`: apaga y borra los simuladores que usaste, suelta el iPhone 14 si lo tomaste y no dejes basura de build. Si algo necesita a Jürgen para seguir, márcalo con `BLOQUEANTE:` en «Necesita de ti». El cierre lleva «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con motivo o «Nada».

## Que NO hay que tocar

- Nada fuera del `toca:`. Ni `Yala/Resources/` ni carpetas enteras de `Yala/`, `YalaTests/`, `YalaUITests/` o `tickets/`.
- La lógica de «Comercios en común» para el usuario: solo la siembra de la prueba y el borrado con `-uitest-reset`.
- Los ficheros de los 5 casos del punto 3 y los otros pasos del gate.
- `qa/scripts/sim-lock.sh` (la cola del simulador): solo el centinela.

## Como se sabe que esta bien

- `ComerciosEnComunUITests` 3 de 3 y «Aportar» encendido tras dos corridas seguidas.
- El `touch` del gate no recrea ningún borrado (indexado o no) y sí toca los renombrados.
- Dos corridas enteras de `YalaTests` seguidas en el mismo simulador sin los 5 rojos del App Group.
- `sim-libre-test.sh` en verde, con el caso de `timeout`.
- Las tres clases que usan `chooseNewTransactionCurrency` en verde.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Dónde se siembra «Comercios en común» además de `handleBecameActive`?** → Al principio de `bootstrap()`, con `UITestHooks.isActive`, antes de cualquier paso que pueda leer `ComerciosEnComun.shared`; y `-uitest-reset` borra `comercios-en-comun.json` en `applyUITestHooksEarly`.
Por qué: `bootstrap()` corre siempre antes de `uitest_ready`, así que ninguna prueba llega a Perfil con el disco encendido. Alternativa descartada: solo borrar el fichero; si la siembra sigue llegando tarde, el caso de Perfil volvería a escribirlo.

**D2 · ¿Se mantiene la siembra en `handleBecameActive`?** → Sí, sin tocarla.
Por qué: el encargo pide «también»; quitarla cambiaría el estado que ven las pruebas que vuelven a primer plano. Alternativa descartada: moverla, que es un cambio de comportamiento no pedido.

**D3 · Forma del alcance del `touch` del gate** → `{ git diff --name-only --diff-filter=d HEAD; git ls-files --others --exclude-standard; } | sort -u`, y `tr '\n' '\0' | xargs -0 touch`.
Por qué: es la que propone el encargo y quita todo borrado, indexado o no; `-0` aguanta espacios en rutas. Probada en un repo de juguete con borrado indexado, sin indexar, renombrado, modificado y sin trackear.

**D4 · Cómo sigue el centinela a una corrida con `timeout`** → La corrida vigilada es el PID más todos sus descendientes (`pgrep -P` recursivo); cuenta como «ejecutando» si cualquiera de ellos es un `xcodebuild … test`, y ninguno cuenta como intruso.
Por qué: cubre `timeout`, `timeout … sim-lock.sh` y cualquier envoltorio sin listar binarios. Alternativa descartada: reconocer solo `timeout` por nombre (se rompe con `gtimeout` o un `bash -c`).

**D5 · ¿El banco del centinela es fichero nuevo o casos en `sim-lock-test.sh`?** → Fichero nuevo `qa/scripts/sim-libre-test.sh`, como pide el encargo, con la misma cola y el mismo `xcodebuild` de mentira que `sim-lock-test.sh`.

**D6 · Punto 3: qué se limpia en el conserje** → Solo lo que se mida que queda entre corridas (claves de `UserDefaults` del host de tests y ficheros del App Group), al empezar y al terminar la corrida, en `TestSimulatorJanitor.swift`. Si un caso necesita tocar su propio fichero, se anota como pendiente con su nombre.
Por qué: el encargo prohíbe tocar los ficheros de esos 5 casos.

**D7 · Punto 5: cómo espera el ayudante de moneda** → Espera a que la cápsula exista, sea tocable y su marco no cambie entre dos lecturas seguidas, con tope corto (~3 s) y sin cambiar la firma; si el tope vence, toca igual (el comportamiento de antes) para no convertir una espera en un rojo nuevo.
Por qué: el revisor del PR del selector de cuenta y moneda pidió esperar a la pantalla quieta; un rojo por el tope sería peor que el de antes.

**D8 · Commits** → Uno por punto, más uno de ticket y memoria; un solo PR.
