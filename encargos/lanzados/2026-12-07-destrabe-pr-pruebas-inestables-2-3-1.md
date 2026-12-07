Yala
# Destrabe del PR de pruebas inestables del CI de 2.3.1: la tanda 2 de unit tests se corta por tiempo
---
toca: YalaTests/CloudSync/GroupsSyncClientTests.swift, YalaTests/CuelguesHeroWidget/FotoWidgetPorEtapasTests.swift, YalaTests/EficienciaVolverSinRecalcular/PanelVueltaSinRecalcularTests.swift, YalaTests/InestablesCI231/, qa/cuarentena.json, .github/workflows/qa.yml, tickets/backlog/2026-12-07-tanda-2-unit-se-corta-por-tiempo.md, tickets/done/2026-12-07-tanda-2-unit-se-corta-por-tiempo.md
esfuerzo: high
cierre: cierra-sola
card: tablero-pr-de-pruebas-inestables-del-ci-de-2-3-1-kbbo
---

OK de Jürgen (7-dic, 10:54 Lima): destrabar hoy, delante del barrido final, porque el PR frena el barrido y el TestFlight definitivo de 2.3.1 (excepción al destrabe nocturno).

## Contexto
- PR #1365 «Pruebas inestables del CI de 2.3.1: esperan a una condición, y el selector del gate es reproducible», rama `encargo/2026-12-07-pruebas-inestables-ci-2-3-1`, base `2.3.1`, auto-merge, commit `e9ad7931`.
- Run 47820456963: build y tandas 1 y 3 de unit tests en verde; **tanda 2 cancelada a los ~16 min dos veces** (intento 1 y reintento de las 09:07), así que `tests` sale en rojo y las UI quedan en skipped. Un tercer reintento a ciegas no sirve.
- Sospecha a comprobar, no a dar por hecha: alguna de las pruebas que este PR cambió (GroupsSyncClientTests, FotoWidgetPorEtapasTests, PanelVueltaSinRecalcularTests, la espera con tope de `YalaTests/InestablesCI231/`) cae en la tanda 2 y espera sin salir, o la tanda 2 quedó más pesada que el tope del job.

## Qué se pide
1. Worktree sobre la rama del PR (no `~/Yala`, no rama nueva, no PR nuevo). Lee los logs de los dos intentos de la tanda 2 (`gh run view 47820456963 --attempt 1 --log` y `--attempt 2`, job «Unit tests (tanda 2)») y ubica la última prueba que arrancó sin terminar y qué tardó cada clase.
2. Reprodúcelo local con esa tanda (mismo reparto que el CI) y arregla la causa raíz: una espera sin tope o una condición que nunca llega se arregla en la prueba (con la espera con tope del propio PR); una tanda descompensada se reparte mejor. Subir el tope de tiempo del job solo si medís que la tanda es legítimamente más larga, y dilo con números.
3. Si una prueba no se puede arreglar sin tocar código de la app, mándala a `qa/cuarentena.json` con su porqué y ticket propio; nada de la app se toca aquí.
4. La tanda 2 completa debe pasar local en menos de la mitad del tope. Push a la misma rama; el PR sigue en auto-merge. Cierra apenas el CI arranca, sin esperarlo.
5. Ticket `tickets/backlog/2026-12-07-tanda-2-unit-se-corta-por-tiempo.md` (pasa a done al cerrar) con causa, medición antes y después y lo hecho.

## Reglas
- Solo lo de `toca:`. Sin firma de IA. Pipeline serial: `xcodebuild -jobs 2`, un simulador como mucho, solo si una prueba lo pide; nada en el iPhone 14. Borra tu DerivedData al arrancar y al cerrar. Toma el turno de merge con `turno_merge.py`. Antes de compilar mira la carga.
- Si la causa está fuera del `toca:`, no amplíes: checkpoint y `BLOQUEANTE:` con lo visto.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo o «Nada»).

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **¿Prueba colgada o tanda pesada?** Ninguna: medido en la API, los dos jobs cancelados no consiguieron máquina («was not acquired by Runner»). → No se tocan pruebas, cuarentena ni topes.
2. **¿Reintento?** Sí, solo los jobs fallidos: ya no es a ciegas, la causa es la cola de máquinas.
3. **¿Dónde va el ticket?** En PR aparte solo de documentación: un push a la rama del #1365 cancelaba el reintento en cola y pedía 4 máquinas macOS en vez de 1. `2.3.1` no admite commit directo (checks requeridos).
4. **¿Arreglo de fondo del relanzado?** No: ya lo trae el PR #1366.
