Yala
# Pruebas inestables del CI de 2.3.1: foto del widget por etapas, PanelVueltaSinRecalcular, el loop que muere tarde de GroupsSyncClient y el selector de interfaz de lo tocado
---
toca: YalaTests/CuelguesHeroWidget/FotoWidgetPorEtapasTests.swift, YalaTests/EficienciaVolverSinRecalcular/PanelVueltaSinRecalcularTests.swift, YalaTests/CloudSync/GroupsSyncClientTests.swift, YalaTests/InestablesCI231/, qa/scripts/interfaz-de-lo-tocado.py, qa/scripts/interfaz-de-lo-tocado-test.sh, .claude/rules/ci-qa.md, tickets/backlog/foto-widget-por-etapas-test-falls-under-load.md, tickets/backlog/widget-staged-snapshot-tests-fail-only-in-the-full-suite.md, tickets/backlog/panel-vuelta-sin-recalcular-tests-rescued-daily-in-ci.md, tickets/backlog/groups-sync-client-loop-that-dies-late-test-rescued-in-ci.md, tickets/backlog/2026-12-06-pruebas-inestables-ci-2-3-1.md, tickets/done/
esfuerzo: high
cierre: cierra-sola
---

Pedido de Jürgen (6-dic, 23:04 Lima): «Encolemos todo lo que se necesite para cerrar 2.3.1». Este lote ataca las pruebas unitarias que el CI rescata al repetirlas y el selector del paso 3 de `/gate`, que no es reproducible.

## Contexto
Cards del lote (tablero, versión 2.3.1; léelas con `tablero ver <id>`):
1. «La prueba de la foto del widget por etapas cae en el CI con la máquina cargada»: `FotoWidgetPorEtapasTests`, 11 rescates del 21-nov al 1-dic; el arreglo del 27-nov no bastó. Gemelo: `widget-staged-snapshot-tests-fail-only-in-the-full-suite`. Siguiente paso: contar etapas (o esperar una condición) en vez de vueltas del hilo.
2. «PanelVueltaSinRecalcularTests cae en el CI y pasa al repetirla, todos los días»: 24 rescates del 27-nov al 3-dic en 5 de sus 6 casos. Probable: espera con relojes fijos (250 y 400 ms) en un runner cargado. Que espere a que el recálculo termine (condición con tope), no a un reloj.
3. «Un caso de GroupsSyncClientTests (el loop que muere tarde)…»: `loopThatDiesLate_doesNotStealTheNewLoopsHandle()`, 3 rescates. Leer el mensaje del rojo en el log del job, confirmar si es una carrera de la prueba y que espere a la condición.
4. «El selector de interfaz de lo tocado elige clases distintas en cada corrida sobre el mismo diff»: `qa/scripts/interfaz-de-lo-tocado.py` recorre conjuntos en el orden de hash de Python; con `PYTHONHASHSEED=0` sale estable. Ordenar los recorridos que deciden empates (`sorted`), añadir al banco un caso que corra dos veces con semillas distintas y compare, y corregir en `.claude/rules/ci-qa.md` la cifra del banco (dice ~100 s; medido ~6 s tras el arreglo del 3-dic).
Las tres primeras están en `qa/cuarentena.json` desde el 3-dic (dueño Frank), vencen el 17-dic, y el 8-dic otra sesión mide si la cuarentena pasa a bloquear.

## Qué se pide
1. Arregla las cuatro según su card. Una prueba que espera tiene que esperar a una condición con tope, nunca a un reloj fijo ni a vueltas del hilo.
2. Comprueba cada arreglo con carga: corre la suite afectada al menos 10 veces seguidas (o con la máquina cargada a propósito) y anota cuántas pasan, antes y después.
3. **No saques nada de `qa/cuarentena.json`**: según cada card, una prueba sale de la lista después de una semana de CI sin rescate, y eso lo hace la sesión del 8-dic o la del vencimiento. Deja en cada ticket el PR y la cifra de antes y después.
4. Si una prueba revela un fallo del producto, no lo arregles aquí: ticket y card nuevos.
5. Pruebas nuevas en `YalaTests/InestablesCI231/`.
6. Comenta las cuatro cards: la del selector pasa a done si su criterio se cumple; las otras tres quedan en backlog con «arreglado en PR #N, sale de la cuarentena tras una semana sin rescate».

## Máquina
- Mini. Pruebas unitarias, un solo simulador a la vez.

## Qué NO hay que tocar
- Solo lo de `toca:`. Nada de `qa/cuarentena.json`, `.github/workflows/` ni código de la app.

## Cómo se sabe que está bien
- Cada una de las tres pruebas pasa 10 de 10 seguidas en la Mini y espera a una condición, con la cifra de antes y después en su ticket.
- Dos corridas del selector con `PYTHONHASHSEED` distinto dan la misma salida en los merges reales del banco.
- Un PR contra 2.3.1 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI.

## Cómo trabajar (común a los lotes de cierre de 2.3.1)
- Base y PR a `2.3.1`. Trabaja en tu worktree; no hagas checkout en ~/Yala ni toques sus `.ckdb` sin commitear.
- Pipeline serial: limpiar (simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen) → build con `xcodebuild -jobs 2` sin simulador encendido → encender → probar → apagar y borrar los datos del simulador. Antes de compilar mira la carga: si otra sesión compila en la misma máquina, espera en tramos cortos con aviso.
- DerivedData y cachés: al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar. No toques los de una sesión viva. Si el borrado falla, dilo en el cierre.
- Gate después del CI del PR anterior: justo antes del gate mira si el PR anterior a 2.3.1 sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si 2.3.1 no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.
- Tests nuevos en la subcarpeta propia que dice `toca:`. Cada ticket nuevo es un archivo en `tickets/backlog/` con su nombre, y cada ticket nuevo lleva card en el tablero (crea la card o enlaza la que ya exista; `tablero listar --proyecto Yala --version 2.3.1`).
- Toma el turno de merge con `turno_merge.py`. Commits y PR sin firma de IA. Deja el PR en auto-merge y cierra sin esperar el CI. Nunca «mergea si está verde».
- No te saltes pasos ni inventes accesos o credenciales: si te falta algo, `preguntar-bot`.
- Ningún despliegue desde la sesión (servidor, Supabase, CloudKit, Worker, Sentry, App Store Connect, Vercel). Si un arreglo necesita uno, deja en el cierre una línea «Despliegue para Dan: …» con el comando exacto, y el código que lo necesita queda detrás de lo que ya hay, sin romper nada si no se despliega.
- Entrega: artifact visual de Claude (no Markdown, PDF ni texto plano), con antes y después de cada punto, capturas cuando se ve, y lo que queda para Jürgen. Capturas en `capturas/` del worktree (`antes.png`, `despues.png`) con sus rutas en el resumen.

## Cierre
Cierra sola con `/cerrar-total`. El cierre incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo, o «Nada»), y por cada card del lote: hecha, o qué falta y por qué. Al cerrar, apaga y limpia los simuladores que usaste.

## Paso 0 — decisiones

> Resueltas en autónomo (semi, sin decisión de producto): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Selector: qué orden fija el empate** → todo recorrido que decide un empate va en orden (`sorted`); entre dos prefijos que casan con un token gana el más largo y, a igual largo, el primero alfabético.
Por qué: medido antes del arreglo, 8 semillas de hash daban 8 planes distintos sobre el merge real del banco (#920), con puntos distintos, no solo orden. Alternativa descartada: fijar `PYTHONHASHSEED` en el gate y el CI, que tapa el síntoma y deja el script inestable para quien lo llame a mano.

**D2 · Banco del selector** → caso nuevo sobre el merge real #920: dos corridas con `PYTHONHASHSEED` 1 y 2, sin `-I` (que ignora la variable), y su JSON tiene que ser idéntico byte a byte.

**D3 · Foto del widget: qué condición sustituye a las vueltas medidas con reloj** → las vueltas se cuentan con `Task.yield()` mientras la foto sigue a medias, no con `Task.sleep(1 ms)`; y las esperas de arranque y publicación, con plazo de reloj holgado en vez de un número de vueltas.
Por qué: una vuelta con `yield` solo existe si el hilo quedó libre entre dos etapas, no depende de cuánto tarda un `sleep` en un runner cargado; con la foto de una vez sigue dando cero. Alternativa descartada: contar etapas con un contador nuevo en `WidgetDataCache`, que es código de la app y el encargo no lo deja tocar.

**D4 · Panel: a qué condición espera** → `settle` espera a que el Panel esté listo y todas las esperas abiertas hayan acabado en un cálculo (`debugCalculationRuns >= debugRecalculationWindowsOpened`, sin carga en curso); los casos «recalcula» esperan a que `debugCalculationRuns` suba, con tope; el caso «no recalcula» comprueba que la vuelta no abrió ninguna espera (`debugRecalculationWindowsOpened` sin cambio), que se decide en el acto.
Por qué: los contadores ya existen en DEBUG y no hace falta tocar la app.

**D5 · Grupos, el loop que muere tarde** → el sueño largo deja de ser «el segundo» y pasa a ser el primero que no llega ya cancelado (el del loop nuevo), y dura hasta que lo cortan (tope 30 s), no 400 ms; la prueba espera a que el loop nuevo esté dormido antes de pararlo. Se instala con un ayudante propio para no cambiar los otros casos que usan `installCuttableNap`.
Por qué: el índice dependía de qué loop llegaba antes a dormir, y los 400 ms podían vencer antes de que la prueba parara el loop en un runner cargado.

**D6 · Qué va en `YalaTests/InestablesCI231/`** → la espera con tope compartida (`EsperaConTope`) con sus pruebas propias (cumple, vence el tope sin colgarse, ve un cambio hecho por otra tarea).

**D7 · Cómo se mide antes y después** → misma tanda en la Mini con la máquina cargada a propósito (`yes` en todos los núcleos): 10 iteraciones de cada suite sobre la base y sobre el arreglo, y la cifra en cada ticket. Las tres siguen en `qa/cuarentena.json`.

**D8 · Tickets** → los cuatro del lote quedan en `backlog` con el PR y la cifra (salen tras una semana de CI sin rescate); el del selector, si existe, a `done`. No se tocan `qa/cuarentena.json`, `.github/` ni la app.
