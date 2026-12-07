---
id: widget-staged-snapshot-tests-fail-only-in-the-full-suite
status: backlog
priority: medium
area: "tests, widgets"
created: 2026-11-20
updated: 2026-12-07
source: "gate del encargo 2026-11-20-captura-cuenta-automatica-parte-1-implementar"
---

# La foto del widget por etapas falla en `YalaTests` entero y pasa sola

Medido el 2026-11-20 en la Max (iOS 27.2, `Yala Dev`, base `d3759645e` + el cambio de la cuenta sola al leer, que no
toca el widget): en la corrida de `YalaTests` entero (15 448 casos) cayeron tres casos de
`YalaTests/CuelguesHeroWidget/FotoWidgetPorEtapasTests.swift` con 7 expectativas
(`laFotoPedida_cedeElHiloEntreEtapasYQuedaPublicada`, `unCambioDelEspejoAMitad_tiraLaFotoYPideOtra`,
`unGuardadoAMitad_tiraLaFotoYPideOtra`; líneas 81, 84, 87, 103, 110, 126 y 130). Repetida sola, la suite pasa (20/20,
con `SharedStateIsolationTests`).

Las líneas que caen esperan a que la foto arranque y miden el hilo principal (`waitUntilStagedBuildStarts`,
`CuelguesFixture.measureMainThread`, `debugIsStagedBuildRunning`): depende del estado compartido de `WidgetDataCache` o
de la carga de la máquina, sin aislar.

Qué hacer: reproducir con la suite completa (o con las suites que corren antes), mirar qué deja `WidgetDataCache` a
medias, y aislarlo o pasar la prueba a la cuarentena con dueño. Hermano conocido:
`groups-no-session-loss-exit-test-fails-in-the-full-suite` (cayó en la misma corrida).

**Otra vez el 2026-11-22 en la Mini** (gate del encargo del chip de grupo, que no toca el widget): `YalaTests` entero
(15 765 casos) cayó solo en `laFotoPedida_cedeElHiloEntreEtapasYQuedaPublicada` (línea 84, `measured.turns >= 8`). Sola,
la suite pasó 2 de 2.

**Causa medida el 2026-11-23 en la Max** (gate del lote de tasas de cambio, que no toca el widget ni el borrado): en
`YalaTests` entero (15 844 casos) cayeron los mismos tres casos, y antes de cada uno el log dice
`WidgetDataCache: updateCache SUSPENDIDO — wipe armado` (20 veces en la corrida; la primera, a la altura de las suites
de `legacyFootprint_*`). Es decir: **otra suite deja armado el borrado de cierre de sesión** (`WidgetDataCache.isWipeArmed`)
y `updateCache` no arranca la foto. A solas pasa 4/4. Arreglo probable: que `FotoWidgetPorEtapasTests` desarme el
borrado al empezar (y lo restaure), o encontrar la suite que lo arma sin limpiarlo.

- 2026-11-24 (gate del lote de bugs del barrido de la build 8): otra vez solo en la suite entera (16 177 casos), `measured.turns → 1`; sola, 2 de 2 en verde.

## 2026-12-07 · PR #PRNUM

Las esperas de la suite ya no son de vueltas ni de reloj: esperan a una condición con tope, y la medida del hilo cuenta
turnos durante la foto en vez de vueltas en una ventana (detalle en `foto-widget-por-etapas-test-falls-under-load`).
Este PR **no** toca el borrado armado que el 23-nov dejaba la foto sin arrancar en la suite entera: si vuelve, el rojo
ahora sale en la espera de arranque («la foto no arrancó») y no en una cuenta, que es más fácil de leer.

**Cifras en la Mini** (`Yala Dev`, iPhone 17 Pro con iOS 27.2, 10 iteraciones seguidas por caso, `yes` en todos los núcleos):
antes del arreglo, 10/10 con carga ~21 y 10/10 con carga ~44; después, 10/10 con carga ~71. **La Mini no reproduce el
rojo del CI**, así que la prueba que discrimina es el mutante, no la cuenta.

**Sigue en `qa/cuarentena.json`**: sale tras una semana de CI sin rescate, junto con su gemelo.
