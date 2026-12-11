Yala
# Script de pruebas rápidas que compila una vez y reusa la compilación para las pruebas filtradas
---
toca: qa/scripts/pruebas-rapidas.sh, qa/scripts/pruebas-rapidas-test.sh, .claude/rules/testing.md, tickets/backlog/2026-12-11-pruebas-rapidas-reusan-compilacion.md, tickets/done/2026-12-11-pruebas-rapidas-reusan-compilacion.md
esfuerzo: medium
cierre: cierra-sola
card: tablero-pruebas-filtradas-que-reusan-la-compilac-s6no
---

## Contexto
El 11-dic Jürgen aprobó una mejora de velocidad (decisión `t2359s12957-resp`): compilar una vez y reusar esa compilación para las pruebas. Datos de la semana medidos en los transcripts de las sesiones de Yala: una corrida filtrada que recompila (`xcodebuild test -only-testing:…`) tarda 7,5 min de media; una que reusa la compilación (`xcodebuild test-without-building`) tarda 1,9 min; hubo 281 corridas filtradas en la semana. La suite unitaria completa tarda 20,7 min en la Mini y 9,7 min en la Max.

Hoy el repo **no** tiene un script para esto: cada sesión arma los comandos a mano y casi siempre recompila. La memoria del repo ya guarda lo aprendido (léelo antes de escribir, no lo repitas): `.claude/agent-memory/frank/feedback_build_for_testing_generico_duplica_el_disco.md` (destino con id de simulador, no genérico), `feedback_mutantes_compilan_solo_yalatests.md` (`-only-testing:YalaTests` también en el build), `feedback_las_pruebas_de_cableado_leen_el_arbol.md` (el binario tiene que ser del mismo HEAD), `feedback_el_oraculo_de_bisect_exige_su_build.md` (un build fallido deja correr el binario anterior), `feedback_corrida_pegada_sale_busy.md` y `feedback_la_build_cortada_deja_un_app_sin_info_plist.md`. También `qa/scripts/sim-lock.sh` (turno del simulador) y las reglas L257–L298 de `.claude/rules/testing.md`.

Una sesión de casa encolada hoy (`casa/encargos-chicos-y-pruebas-que-reusan-build`) va a nombrar este script en las reglas de todas las sesiones de Yala. El nombre `qa/scripts/pruebas-rapidas.sh` es fijo.

## Qué se pide
1. **`qa/scripts/pruebas-rapidas.sh`**:
   - `compilar`: `xcodebuild build-for-testing` con `-jobs 2`, scheme `Yala Dev`, `-destination 'platform=iOS Simulator,id=<udid>'` (nunca genérico) y `-derivedDataPath` propio del worktree. Guarda una huella de lo compilado (HEAD más el diff de `Yala/`, `YalaTests/` y del proyecto) y el `.xctestrun`.
   - `probar -only-testing:… [más filtros]`: si la huella actual coincide con la compilada, corre `test-without-building -xctestrun …` sin recompilar; si el código cambió, recompila primero y lo dice en una línea. Si el build falla, sale con error claro y **nunca** corre el binario viejo.
   - Usa el turno del simulador de `sim-lock.sh` como el resto de corridas. Sin simulador booteado durante el build (pipeline serial de la flota).
   - `--solo-unitarias` para compilar solo `YalaTests` cuando no hacen falta las de interfaz.
   - Salida corta: tiempo de compilación, tiempo de la corrida, casos ejecutados y resultado; clasifica por exit code como manda `testing.md` y detecta «Executed 0 tests».
2. **`qa/scripts/pruebas-rapidas-test.sh`**: prueba del script sin `xcodebuild` real (con un `xcodebuild` falso en el PATH): reusa cuando la huella coincide, recompila cuando cambia un `.swift`, no corre si el build falla, rechaza el destino genérico. Si el CI exige registrar las pruebas nuevas de `qa/scripts/` en algún índice, regístrala y dilo en el cierre.
3. **`.claude/rules/testing.md`**: una regla corta nueva arriba de las de XCUITest: «Pruebas filtradas: `qa/scripts/pruebas-rapidas.sh compilar` una vez y `probar` las veces que haga falta; recompila solo si cambió el código. La suite completa, una sola vez antes del PR.» Regenera el índice con `python3 scripts/indexar_doc.py .claude/rules/testing.md --apply`. No toques `CLAUDE.md` (lo tiene otra sesión viva).
4. **Medición**: en la máquina donde corras, mide una corrida filtrada real de una suite chica de `YalaTests` de las dos formas (recompilando con `xcodebuild test -only-testing` y con el script reusando) y pon los dos tiempos en el PR y en el cierre.

## Qué NO hay que tocar
- Solo lo de `toca:`. Nada de `Yala/`, `YalaTests/`, `YalaUITests/`, `CLAUDE.md`, `.github/` ni del proyecto de Xcode. Nada de producción ni despliegues.

## Cómo se sabe que está bien
- `bash qa/scripts/pruebas-rapidas-test.sh` en verde, con cada caso comprobado con su mutante.
- Una corrida real `compilar` + dos `probar` seguidas: la segunda no recompila y tarda claramente menos; los tiempos van en el PR.
- La regla nueva aparece en el índice de `testing.md`.

## Cómo trabajar
- La máquina la asigna el coordinador. Tienes permiso para un segundo simulador o para el iPhone 14 por DeviceMCP, pero aquí no hace falta: usa un solo simulador y apágalo al terminar. Pipeline serial: `xcodebuild -jobs 2` sin simulador encendido, luego encender, probar y apagar. Borra tu DerivedData al arrancar y al cerrar, y las cachés de XcodeBuildMCP de worktrees que ya no existen. Sin preguntar.
- Si usas el iPhone 14: tiene la cuenta REAL de Jürgen con TestFlight. No modifiques sus datos; datos de prueba solo como `PRUEBA-…` y bórralos antes de cerrar; nada en Compartido ni en grupos; nunca cierres sesión, reinstales ni actualices TestFlight. Yala Dev solo con `test@yala-app.pe`; si no tienes su contraseña, no la pidas ni la busques.
- Parte de `origin/2.4` al día; justo antes de abrir el PR, `git fetch` y un solo rebase. Toma el turno de merge con `turno_merge.py`. PR contra `2.4` en auto-merge y **cierra sin esperar el CI** ni ningún otro PR. Commits y PR sin firma de IA. No toques los `.ckdb` sin commitear de ~/Yala.
- Nadie contesta preguntas: elige lo recomendado, sigue y anótalo en «Decidido sin consultar». Si algo necesario queda fuera del `toca:`, sigue con lo demás y avisa con `BLOQUEANTE:` diciendo qué archivo es.
- Entrega final: artifact visual de Claude que facilite decidir (no Markdown, PDF ni documento de puro texto), en lenguaje de persona: cuánto tardaba antes, cuánto tarda ahora y cómo se usa.
- El cierre lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con contenido o «Nada».

## Cierre
Cierra sola con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, modo semi, sin preguntas vitales)

1. **Dónde vive la compilación:** `-derivedDataPath .deriveddata/pruebas-rapidas` del árbol (ya ignorado por git, muere con el worktree). Sobrescribible con `PRUEBAS_RAPIDAS_DD`.
2. **Qué entra en la huella:** HEAD + `git diff HEAD --binary` + ficheros nuevos sin trackear, de todo el árbol menos lo que no entra en el binario (docs, tickets, encargos, marketing, Web, qa, scripts, .claude, capturas, ficha-app-store, gateway, webapp, panel, tools, mcp, `*.md`). Más ancho que «Yala/, YalaTests/ y proyecto» a propósito: los widgets, la extensión Share y las notificaciones también van en el `.app`.
3. **Turno del simulador:** la compilación va FUERA del turno y sin simulador encendido (si está encendido y nadie tiene el turno, se apaga; si otra sesión lo tiene, no se toca). La corrida va DENTRO de `sim-lock.sh`, arranque del simulador incluido. El simulador queda encendido entre `probar` (testing.md: no apagar entre corridas); `apagar` es un subcomando aparte.
4. **Pausa de 60 s** entre dos corridas pegadas (memoria «corrida pegada sale Busy»), configurable con `PRUEBAS_RAPIDAS_PAUSA`.
5. **Modo al recompilar desde `probar`:** conserva el de la última compilación; si no la hay, solo `YalaTests` salvo que algún filtro pida `YalaUITests`.
6. **Exit codes:** 0 verde · 65 fallo de test · 70 infraestructura · 3 cero casos · 4 build fallido · 2 uso.
7. **Registro en CI:** los bancos de `qa/scripts/` se registran como pasos de `.github/workflows/qa.yml`, no en un índice; `.github/` está fuera del `toca:` y no lo exige nada. No se registra: queda anotado en el cierre como pendiente opcional. `bash-variable-pegada-test.sh` ya barre la sintaxis de los dos scripts nuevos.
8. **Medición:** en la Mini, una suite chica de `YalaTests`, recompilando vs reusando.
