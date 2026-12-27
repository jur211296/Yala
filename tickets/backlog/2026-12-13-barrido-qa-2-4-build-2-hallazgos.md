---
id: 2026-12-13-barrido-qa-2-4-build-2-hallazgos
status: backlog
priority: medium
area: qa
created: 2026-12-13
updated: 2026-12-13
source: Barrido QA de 2.4 antes de la build 2 (card YAL-422). Informe en docs/qa/barrido-2-4-build-2/informe.md
---

# Hallazgos del barrido de 2.4 antes de la build 2

Dos hallazgos, ninguno de la app que frene la subida. Lo demás de lo nuevo desde la build 1 salió bien (informe).

## H1 · El job `gateway` del CI está rojo en 2.4 y frena tres PR de la app — alta, frena que la identidad entre en la build 2

- Card: [YAL-427](https://linear.app/yala-pe/issue/YAL-427/ci-de-24-el-job-gateway-esta-rojo-y-frena-la-identidad-de-la-live).
- Qué pasa: desde los merges de #1463 y #1464 (12-dic), `gateway` cae en 1 de 63 casos de
  `gateway/test/applepay-pendiente.test.ts` (medido en la corrida del push de `0ba37f412`). `gateway` es check
  obligatorio del ruleset de 2.4, así que #1465 (textos y monto de la isla), #1466 (tarjeta índigo) y #1457 (cuotas con
  intereses) siguen abiertos con auto-merge aunque su parte de la app pasa.
- Es del servidor, no de la app. Por encargo no se midió la causa ni se arregló.
- Frena la subida: **no por sí solo**. Si la subida sale sin resolverlo, la build 2 no lleva la identidad de la Live
  Activity, que es lo que Jürgen pidió probar.

## H2 · Panel › Tendencias: la tarjeta «Saldo» no lleva «≈» y el saldo de arriba sí — baja, no frena

- **Hecho el 2026-12-26** (`tickets/done/2026-12-26-lote-nocturno.md`).
- Card: [YAL-426](https://linear.app/yala-pe/issue/YAL-426/panel-tendencias-la-tarjeta-saldo-no-lleva-aunque-el-saldo-de-arriba).
- Medido en el simulador (iPhone 17 Pro, semilla `realista` + `-uitest-seed-foreign-account JPY`): el Panel dice
  «≈ S/ 108,317.95» arriba y la tarjeta «Saldo» de Tendencias, «S/ 108,317.95». En Estadísticas › Tendencias la misma
  tarjeta sí lleva «≈». Captura: `docs/qa/barrido-2-4-build-2/capturas/l19-panel-jpy-1.jpg`.
- Contra lo publicado: viene de antes. `Yala/App/Views/Panel/TrendsCarouselWidget.swift` no cambió desde `v2.3.1`.
- Causa probable (leída, no probada): el `AmountText` del total de la tarjeta (`TrendsCarouselWidget.swift:125`) no
  pasa `isEstimate` cuando la métrica es el saldo.
