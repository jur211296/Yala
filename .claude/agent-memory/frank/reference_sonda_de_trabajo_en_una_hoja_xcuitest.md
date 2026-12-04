---
name: reference-sonda-de-trabajo-en-una-hoja-xcuitest
description: Cómo medir en XCUITest cuánto trabaja una pantalla dentro de una hoja (repartos, filas) sin que la medición toque nada, y tres trampas de conducir esa hoja
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Sonda de trabajo en una hoja (XCUITest)"
---

Medido el 2026-11-29 en «Revisa el reparto» de Dividir una boleta (encargo «Personalizado y voz»).

- **La sonda se lee sola, no se toca.** Un botón oculto de 8 pt en la `.safeAreaBar` caía sobre el botón principal
  («Ver cuánto le toca…») aunque estuviera en su propia fila: el toque navegaba. Lo que funciona: un `Text` casi
  transparente dentro de `TimelineView(.periodic(by: 0.5))` con `accessibilityValue` = contadores acumulados; el test lee
  antes y después y resta (espera dos lecturas iguales). No repinta la pantalla medida. Molde:
  `DividirBoletaRenderProbeView`.
- **En una hoja, nada de `swipeDown(.fast)` para volver arriba**: con la lista arriba del todo, cierra la hoja entera.
  Arrastres cortos (0,35 → 0,6) hasta que el elemento sea tocable.
- **Un `Picker(.inline)` en una `List` no se encontró ni por `buttons[label]` ni por predicado de `label`** (3 corridas).
  Filas propias con `accessibilityIdentifier` y `.isSelected` resolvieron a la primera.
- **El teclado del campo de nombres no tenía salida**: Intro con el campo vacío ahora lo baja; sin eso, la sección de
  debajo nunca era tocable en el test.

Relacionado: [[reference-contar-recalculos-con-latido-y-sonda]], [[feedback-la-sonda-ancha-cuenta-no-dispara]].
