---
id: 2026-12-07-barrido-qa-2-3-1-final
status: done
priority: medium
area: qa
created: 2026-12-07
updated: 2026-12-07
source: barrido QA profundo final de 2.3.1 (docs/qa/barrido-2-3-1-final/informe.md)
---
# Hallazgos del barrido QA profundo final de 2.3.1

El barrido del 7-dic-2026 encontró tres hallazgos, y ninguno frena la subida definitiva de 2.3.1. El informe entero
está en `docs/qa/barrido-2-3-1-final/informe.md`.

## H1 · «Cerrar sesión» sin iCloud que confirme: la pantalla del cierre pasa de 2,5 min

- **Card:** `tablero-cerrar-sesion-sin-icloud-que-confirme-qu-pwce` (backlog de 2.3.1, cierre autónomo).
- **Gravedad:** media. **Frena la subida: no.** Viene de antes y 2.3.1 lo mejora; en un teléfono con iCloud la subida
  se confirma y el cierre sigue.
- **Qué pasa:** en el simulador (sin iCloud), tras confirmar «Cerrar sesión», la pantalla «Quitando tus datos de este
  dispositivo… Mantén Yala abierta hasta que termine» sigue a los 150 s y no llega el aviso de que la sesión sigue
  abierta. `SignOutProgressScreenUITests` cae dos veces seguidas en la Mini (179 s y 181 s). En la Max la misma prueba
  pasaba en ~76 s (cuerpo del PR del cierre de sesión).
- **Contra la base:** 2.3.1 de antes del lote de cierre de sesión (commit `2a2713cfcc`), misma prueba y mismo
  simulador: la app se congela justo tras confirmar («Timed out while evaluating UI query», 214 s). El lote quitó el
  congelamiento; la espera larga ya estaba.
- **Cómo se vio:** iPhone 17 Pro, iOS 27.2, Yala Dev con `-uitest -uitest-seed minimal -uitest-sign-out-keeps-session`.
- **Captura:** `docs/qa/barrido-2-3-1-final/capturas/21-cerrar-sesion-pantalla-mas-de-3-min.jpg` (fotogramas de 0 a
  175 s).
- **Hecha cuando:** la prueba pasa 2 de 2 en la Mini y en la Max, y sin iCloud que confirme el cierre deja salir (aviso
  con «Cerrar sesión igualmente») en menos de 2 min.

## H2 · Con el texto de accesibilidad máximo, Flujo de caja corta importes y Presupuestos parte palabras

- **Card:** `tablero-con-el-texto-de-accesibilidad-maximo-el-7x57` (backlog de 2.3.1, cierre autónomo).
- **Gravedad:** baja. **Frena la subida: no.** Solo en tamaños de accesibilidad; con XXL se lee bien.
- **Qué pasa:** en Reportes › Flujo de caja, la lista del plan corta los importes por el medio («S/ 11,…62») y deja
  algunos nombres letra por letra. En Planificación › Presupuestos, el aviso «3 presupuestos activos en el plan gratis»
  se parte en sílabas junto a «Ver Pro».
- **Desde cuándo:** 2.3 publicada. `LimitReachedBanner.swift` no cambia desde `1.0`, y `CashFlowSetupView.swift` solo
  tiene un ajuste de rendimiento.
- **Capturas:** `capturas/15-se-ax-max-flujo-cortado.jpg`, `capturas/16-se-ax-max-aviso-presupuestos.jpg`; con XXL,
  `capturas/14-se-xxl-flujo.jpg`.
- **Hecha cuando:** con el tamaño de accesibilidad más grande, en el SE y en el Pro Max, los importes del plan se leen
  enteros y ninguna palabra del aviso se parte; a tamaño normal, igual que hoy.

## H3 · Sin nombre propio, el título del Panel mezcla idiomas

- **Card:** `tablero-sin-nombre-propio-el-titulo-del-panel-me-l6yc` (backlog de 2.3.1, cierre autónomo).
- **Gravedad:** baja. **Frena la subida: no.** Viene de antes.
- **Qué pasa:** sin nombre, `AppPreferences.userName` vale el literal «Usuario», y el título del Panel al bajar sale
  «Usuario's Panel» en inglés y «Usuarioさんの…» en japonés.
- **Captura:** `capturas/17-ingles-panel.jpg`.
- **Hecha cuando:** sin nombre propio, el título del Panel en en, ja y pt-BR no contiene «Usuario».

Cerrado en el barrido de QA 2026-12-07: los tres hallazgos quedan en sus cards.
