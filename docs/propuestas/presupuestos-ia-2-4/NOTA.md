# Maquetas: presupuestos y avisos con IA, 2.4 (8-dic-2026)

Artifact para decidir (público): https://claude.ai/artifact/ELMy5zGd1MTxGgDd7GeQoj
La elección se guarda en su base: colección `decisiones`, un documento por tema (`propuesta`, `autonomia`, `historial`,
`pro`, `prediccion`, `adapta`, `avisos`, `umbrales`), cada uno con `opcion`, `nota` y `cuando`. Solo escribe quien puede
editar el artifact.

- `index.html`: la página publicada. Tres propuestas por nivel de autonomía de la IA (A sugiere, B aplica con deshacer,
  C ajusta sola) con dos variantes cada una; mandos de historia (12, 3, 1 mes, menos), estado (datos, vacío, error de la
  IA, sin Pro), corte de Pro (P1, P2, P3) y tema. Cinco teléfonos por propuesta: Flujo de caja, el presupuesto de
  ejemplo, «Presupuestos para ti», el editor y los avisos.
- `img/hoy-*.jpg`: capturas reales de Yala Dev en el simulador (rama 2.4, 8-dic, semilla `rendimiento` +
  `-uitest-seed-budget-over-history`).
- Ticket de implementación: `tickets/backlog/2026-12-07-maquetas-presupuestos-ia-2-4.md`.

Recomendación: **A1 con P1** (la IA sugiere; gratis la predicción, la regla del límite y los avisos calculados; Pro la
IA). Los avisos siguen el lenguaje visual de `docs/propuestas/notificaciones-2-4/`; esa sesión aún no tiene elección y
se parte de su recomendada (B1).
