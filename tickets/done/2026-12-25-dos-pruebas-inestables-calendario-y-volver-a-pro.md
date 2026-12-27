---
id: 2026-12-25-dos-pruebas-inestables-calendario-y-volver-a-pro
status: done
priority: low
area: "scheduled-payments, pro-paywall"
created: 2026-12-25
updated: 2026-12-26
card: YAL-784
source: "gate del lote de cinco detalles chicos (YAL-773)"
---

# Dos pruebas caen a ratos: el calendario de pagos y «Volver a Pro»

Medido el 25-dic-2026 en la Max (iPhone 17 Pro, iOS 27.2). Ninguna falla por la app.

- **`CalendarioPagosOpcionAUITests`**: 1 rojo en la tanda del gate (esquema `Yala Dev`) y 3 de 3 verdes al repetirla sola.
  El día 3 empieza en y=660. En la corrida roja hicieron falta tres arrastres y el día salió de la pantalla; en las verdes
  bastó uno. `bringToMiddle` solo sabe arrastrar hacia arriba: si el primero se pasa, los siguientes lo alejan más.
  Qué hacer: arrastrar hacia abajo cuando el día queda por encima de la franja, como `subirSobreLaBarra` en
  `ConciliadorUITests`.
- **`VolverAProSandboxTests`**: 2 de sus 3 casos caen en la suite entera (20.583 casos) y pasan solos. Es lo mismo que
  `tickets/done/2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa.md`, dado por resuelto el 22-dic. Volvió a pasar el
  24-dic (#1709) y hoy, con la espera de 30 s agotada.
  Qué hacer: medir qué ve `Transaction.all` dentro de la suite entera, o llevarla a la cuarentena con dueño y fecha.

## Resuelto (2026-12-26)

- **Calendario:** `bringToMiddle` arrastra lo que falta hasta la franja, hacia arriba o hacia abajo, y suelta con el dedo
  quieto para que la lista no siga sola. Si no llega, la prueba lo dice en vez de tocar fuera.
- **«Volver a Pro»:** causa y arreglo en `volver-a-pro-sandbox-sin-producto-en-suite-completa.md`.
