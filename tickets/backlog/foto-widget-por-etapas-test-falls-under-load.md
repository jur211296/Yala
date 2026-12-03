---
id: foto-widget-por-etapas-test-falls-under-load
status: backlog
priority: high
area: "widgets, pruebas"
created: 2026-11-22
updated: 2026-12-03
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
