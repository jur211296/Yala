---
id: 2026-12-06-barrido-qa-2-3-1-logo-y-flujo
status: done
priority: low
area: panel
created: 2026-12-06
updated: 2026-12-06
source: barrido de QA de 2.3.1 con el logo y Flujo de caja (docs/qa/barrido-2-3-1-logo-y-flujo/informe.md)
---
# Hallazgos del barrido de QA de 2.3.1 con el logo y Flujo de caja

El barrido del 6-dic-2026 encontró un solo hallazgo, y no frena la subida de 2.3.1. El informe entero está en
`docs/qa/barrido-2-3-1-logo-y-flujo/informe.md`.

## H1 · Con texto al máximo, la tarjeta «Tu salud financiera» del Panel parte la palabra

- **Card:** `tablero-con-texto-al-maximo-la-tarjeta-tu-salud-a00s` (backlog de 2.3.1, cierre autónomo).
- **Gravedad:** baja. **Frena la subida: no.** Es de tamaños de texto, no pierde datos y no bloquea ningún flujo.
- **Qué pasa:** en el Panel, con el tamaño de texto de accesibilidad más grande, la tarjeta compacta de la nota de
  salud deja el texto en una columna estrecha junto al anillo y lo corta en sílabas: «Tu / salud / finan- / ciera».
  La hoja que abre la tarjeta se lee bien.
- **Dónde:** `Yala/App/Views/Panel/FinancialScoreCompactCard.swift`.
- **Desde cuándo:** no viene de 2.3.1. El fichero no cambia desde antes del 20-nov (`git log --since=2026-11-20`
  vacío sobre la base del barrido).
- **Cómo se vio:** simulador iPhone 17 Pro, iOS 27.2, Yala Dev con `-uitest -uitest-reset -uitest-skip-onboarding
  -uitest-pro -uitest-seed realista`, `simctl ui content_size accessibility-extra-extra-extra-large` y modo oscuro.
- **Captura:** `docs/qa/barrido-2-3-1-logo-y-flujo/capturas/estres-01-panel-ax-max-oscuro.jpg`.
- **Hecha cuando:** con el texto de accesibilidad más grande, el título de la tarjeta se lee sin cortes de palabra en
  el iPhone más pequeño y en el más grande.

## Cierre de H1 (6-dic-2026, lote «fallas visibles de 2.3.1»)

Con tamaños de accesibilidad, la tarjeta pone el anillo arriba (con la flecha a la derecha) y el texto debajo a todo el
ancho (`FinancialScoreCompactCard.cardContent`). A tamaño normal, la fila de siempre, sin cambios. Capturas antes y
después con el texto más grande y en oscuro, en el iPhone SE (3.ª gen.) y el 18 Pro Max, en `capturas/` del PR.
