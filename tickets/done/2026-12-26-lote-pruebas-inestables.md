---
id: 2026-12-26-lote-pruebas-inestables
status: done
priority: low
area: "tests, qa"
created: 2026-12-26
updated: 2026-12-26
card: "YAL-784, YAL-603, YAL-604, YAL-553, YAL-669"
source: "Lote nocturno del 26-dic-2026 (encargo 2026-12-26-lote-pruebas-inestables-2026-12-26)"
---

# Pruebas automáticas que fallaban sin que fallara la app

Nada cambia para quien usa Yala: solo pruebas y un script de QA.

- **«Volver a Pro» (YAL-603, YAL-604).** Fallaba siempre con la app recién instalada, también en el primer intento de cada
  corrida del CI. Causa y arreglo en `volver-a-pro-sandbox-sin-producto-en-suite-completa.md`.
- **Cursor del monto (YAL-553).** La suite corre en el hilo principal (`@MainActor`), como el teclado.
- **Calendario de pagos.** El arrastre va en los dos sentidos y suelta sin inercia.
- **Comprobador de la tanda de QA (YAL-669).** `qa/scripts/guion-tanda-check.py --tablero` leía los campos del tablero
  anterior a Linear y contaba 0. Ahora cuenta las cards en QA (25 el 26-dic) y sale con error si la lectura falla, si el
  JSON cambia de forma o si viene vacía sin que el proyecto lo explique. Una card se nombra por su id (`YAL-406`).

## A tener en cuenta

Toda corrida de `YalaTests` deja precios de prueba en el simulador, como antes la suite completa.
`ProConversionUpsellsUITests.test_paywallWithoutPrices_saysSoAndOffersRetry` necesita que no los haya: si corre detrás, en
el mismo simulador, desinstala antes la app (`xcrun simctl uninstall <udid> com.jurgenschmidt.yala.dev`). En el CI van en
máquinas distintas.
