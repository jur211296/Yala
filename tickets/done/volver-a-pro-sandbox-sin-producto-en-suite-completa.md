---
id: volver-a-pro-sandbox-sin-producto-en-suite-completa
status: done
priority: low
area: "tests, pro"
created: 2026-12-25
updated: 2026-12-26
card: "YAL-603, YAL-604"
source: "suite completa del lote chico (YAL-722, YAL-127, YAL-703)"
---

# `VolverAProSandboxTests` vuelve a caer en la suite completa: StoreKit no devuelve el producto

Medido el 25-dic-2026 en la Mini (iPhone 17 Pro, iOS 27.2): con `YalaTests` entera, 20.590 casos y 3 rojos, los tres en
`VolverAProSandboxTests.swift:50`, donde `Product.products(for:)` no trae el producto. Sola, sobre el mismo binario, 3 de 3
en verde. No es el fallo que cerró `2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa`: aquel era la transacción que
llegaba tarde; este, el producto que no llega.

**Salida barata, sin medir:** esperar también al producto, con el mismo techo de 30 s que ya esperan las otras señales.

## Resuelto (2026-12-26)

**La salida barata no servía.** Con una sonda dentro de la suite completa, los tres casos agotaron 30 s sin producto. Los
registros de `storekitd` dicen por qué: la primera prueba que toca `StoreKitManager.shared` abre la conexión con StoreKit y,
si el simulador aún no guarda una configuración de prueba para la app, esa conexión queda ligada al Sandbox de Apple hasta
que muere el proceso. `SKTestSession` llega minutos después y ya no la cambia.

- **Por qué parecía inestable:** la configuración sobrevive entre corridas. Con la app recién instalada fallaba; en la
  corrida siguiente, y en la prueba sola que se hacía detrás, pasaba.
- **En el CI fallaba en cada corrida** (simulador nuevo): 3 de 3 en las tres del 26-dic que la ejecutaron. Salía verde
  porque el CI repite los rojos.
- **Arreglo:** `YalaTests/VolverAPro/StoreKitDePruebaAlCargar.m` guarda la configuración al cargar el paquete de pruebas.
- **Otra conexión, mismo motivo:** `isEligibleForIntroOffer` va por la que abre el propio `SKTestSession` antes de guardar
  nada, y con la app recién instalada responde `true` siempre. El caso «Venció la prueba» comprueba ahora que la suscripción
  está vencida. La cuenta del derecho es de Apple; el código de Yala no pasaba por ahí.
