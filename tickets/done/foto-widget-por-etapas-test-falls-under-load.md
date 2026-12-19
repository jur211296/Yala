---
id: foto-widget-por-etapas-test-falls-under-load
status: done
priority: high
area: "widgets, pruebas"
created: 2026-11-22
updated: 2026-12-18
source: "gate de `welcome-returns-after-the-account-is-ready` (2026-11-22, Mini)"
---

# `FotoWidgetPorEtapasTests` cae con la máquina cargada

**Lo medido:** en la corrida entera de `YalaTests` (15 790 tests) cayó
`laFotoPedida_cedeElHiloEntreEtapasYQuedaPublicada()` en `FotoWidgetPorEtapasTests.swift:84`:
`Expectation failed: measured.turns >= 8`. En paralelo corría `gate-ci-checks.sh` (bancos de scripts), que carga la
máquina. Sola, con `-test-iterations 3`: 3/3 en verde.

**Inferido, sin medir:** la prueba cuenta vueltas del hilo principal durante la foto del widget, y con la CPU ocupada
caben menos vueltas en el mismo tiempo. Si el CI la tumba, es candidata a la cuarentena o a contar etapas en vez de
vueltas.

## En la cuarentena desde el 2026-12-03 (lote L06 de 2.3.1)

**Lo medido en el CI:** 11 rescates del 21-nov al 1-dic (medición del 1-dic, `docs/verificacion/medicion-2026-12-01/`).
El arreglo del 27-nov (`tickets/done/2026-11-27-foto-widget-por-etapas-rojo-en-la-suite-completa.md`) no bastó:
del 27-nov al 3-dic, 2 rescates más de `laFotoPedida_cedeElHiloEntreEtapasYQuedaPublicada()`, el último el 1-dic.

La suite entera está en `qa/cuarentena.json` desde el 2026-12-03, con dueño Frank (dueño también de este ticket) y este ticket, para que la
promoción a «bloquear» del 8-dic no ponga en rojo PR que no la tocan. **Vence el 2026-12-17**: para entonces,
la prueba cuenta etapas (o espera una condición) en vez de vueltas del hilo, o se borra con su porqué. Sube de
`low` a `high` por esa fecha.

Gemelo sin cerrar: `widget-staged-snapshot-tests-fail-only-in-the-full-suite` (la misma suite, en la corrida
entera de `YalaTests` del 20-nov). Se cierran juntos.

## Arreglado en PR #1365 (2026-12-07)

La prueba ya no cuenta vueltas del hilo en una ventana de reloj (`measured.turns >= 8`). Ahora cuenta cuántas veces el
hilo principal consigue turno **mientras la foto se hace** (`Task.yield` hasta que `debugIsStagedBuildRunning` baja,
tope de 60 s) y exige al menos 3. Una máquina lenta tarda más en hacer la foto, pero no cede menos veces. Las tres
esperas de la suite (que arranque, que se publique, que acabe una foto ajena) esperan a su condición con tope
(`YalaTests/InestablesCI231/EsperaConTope.swift`).

**Cifras en la Mini** (`Yala Dev`, iPhone 17 Pro con iOS 27.2, 10 iteraciones seguidas por caso, `yes` en todos los núcleos):
antes del arreglo, 10/10 con carga ~21 y 10/10 con carga ~44; después, 10/10 con carga ~71. **La Mini no reproduce el
rojo del CI**, así que la prueba que discrimina es el mutante, no la cuenta.

**Mutante:** sin la pausa entre etapas (`WidgetDataCache.swift`, el `Task.sleep(for: stagePause)`) caen 3 de los 4 casos,
2 de 2 veces: `vueltas >= 3` y que la foto llegue a estar en marcha. Con la pausa, verdes.

**Sigue en `qa/cuarentena.json`**: sale tras una semana de CI sin rescate, en un PR propio.

## Medición del 8-dic

Del 3-dic (entrada en la lista) al 8-dic 00:00 Lima: ningún rescate, ni dentro ni fuera de la lista. El arreglo
mergeó el 7-dic a las 12:40, con menos de un día de CI detrás: **sigue en la lista** hasta una semana sin rescate o
hasta el 17-dic. Cifras: `docs/verificacion/medicion-2026-12-01/README.md`, §4.

## Cerrado el 2026-12-18: un rescate más con el arreglo, arreglado y fuera de la cuarentena

**Lo medido:** del 8 al 19-dic, 521 corridas de `qa.yml` y 289 con pruebas unitarias: **un rescate**, el 12-dic
(PR del logo del banco en los préstamos, contra `2.4`, con el arreglo del 7-dic ya dentro). Su log dice
`vueltas → 1` en `laFotoPedida_cedeElHiloEntreEtapasYQuedaPublicada()` y, 1,5 s después, la foto publicada con 33 tramos.

**La causa:** la foto se REINICIÓ a mitad. Un guardado o un aviso remoto tardío de otra suite (el resto (c) de la
cabecera) tira la foto a medias: `debugIsStagedBuildRunning` queda en `false` mientras la siguiente espera su
`rebuildDelay` (1 s), y la cuenta de vueltas paraba ahí. No era la carga.

**El arreglo:** la cuenta sigue mientras la foto siga PEDIDA (`hasPendingUpdate`, que no se apaga en el reinicio) y
suma solo las vueltas con una foto en marcha; las esperas entre fotos duermen 1 ms y no cuentan. Un caso nuevo,
`laCuentaDeVueltas_sobreviveAUnReinicioAMitad()`, provoca el reinicio con un aviso remoto y empieza a contar cuando ya
pasó. **Mutante:** con la cuenta vieja ese caso cae (`vueltas >= 3`, la línea del rojo del CI); con la nueva, los 5 casos
×3 repeticiones en verde en la Max. Sale de `qa/cuarentena.json` (card YAL-342; lote
`tickets/done/2026-12-18-lote-cuarentena-pruebas-rapidas-saldo-inicial.md`).

**Queda abierto, fuera de este lote:** el gemelo `widget-staged-snapshot-tests-fail-only-in-the-full-suite` sigue en
`tickets/backlog/`; este ticket decía que se cerraban juntos y el lote no lo tenía en su alcance.
