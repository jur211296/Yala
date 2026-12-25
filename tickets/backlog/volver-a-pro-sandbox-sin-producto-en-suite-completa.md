---
id: volver-a-pro-sandbox-sin-producto-en-suite-completa
status: backlog
priority: low
area: "tests, pro"
created: 2026-12-25
updated: 2026-12-25
source: "suite completa del lote chico (YAL-722, YAL-127, YAL-703)"
---

# `VolverAProSandboxTests` vuelve a caer en la suite completa: StoreKit no devuelve el producto

Medido el 25-dic-2026 en la Mini (iPhone 17 Pro, iOS 27.2): con `YalaTests` entera, 20.590 casos y 3 rojos, los tres en
`VolverAProSandboxTests.swift:50`, donde `Product.products(for:)` no trae el producto. Sola, sobre el mismo binario, 3 de 3
en verde. No es el fallo que cerró `2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa`: aquel era la transacción que
llegaba tarde; este, el producto que no llega.

**Salida barata, sin medir:** esperar también al producto, con el mismo techo de 30 s que ya esperan las otras señales.
