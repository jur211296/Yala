# Maquetas: cuentas en 2.4 — Panel, análisis, lista, formulario y divisa (8-dic-2026)

Artifact para decidir (público): https://claude.ai/artifact/WoToKo1BUuHmNW3pPDvf1P
La elección se guarda en su base: colección `decisiones`, un documento por tema (`propuesta`, `panel`, `analisis`,
`lista`, `lote`, `formulario`, `divisa`, `widgets`, `pro`), cada uno con `opcion`, `nota` y `cuando`. Solo escribe quien
puede editar el artifact.

- `index.html`: la página publicada. Tres propuestas por la forma de dar presencia a las cuentas (A siempre abiertas en
  su sección, B una franja que se desliza, C plegable con un control claro), con dos variantes cada una. Mandos de
  número de cuentas (2, 6, 15), cuenta de ejemplo para el análisis (ahorro, crédito, efectivo), estado (con datos,
  vacío, error), Pro (Pro, gratis con lo nuevo gratis, gratis con comercios y reparto en Pro) y tema. Cinco teléfonos
  por propuesta: Panel, análisis de la cuenta, Ajustes › Cuentas, formulario y cambio de divisa.
- `img/hoy-*.jpg`: capturas reales de Yala Dev en el simulador (8-dic, semilla `realista`, que trae 2 cuentas).

Ticket de implementación: `tickets/backlog/2026-12-07-maquetas-cuentas-2-4.md`.

Recomendación: **B1 con lo nuevo gratis** (franja de fichas bajo el saldo, del mismo alto con 2 o con 15 cuentas; el
análisis de cada cuenta con las piezas del Panel filtradas; lista y desarchivar en lote como el diseño del 3-oct;
conversión de divisa con progreso y Cancelar). Pro sigue siendo más de 4 cuentas.

El diseño aprobado el 3-oct (lienzo «Cuentas del Panel — propuestas») no se pudo abrir desde esta sesión; se
reconstruyó con lo que citan `tickets/backlog/accounts-settings-list-redesign.md` y `account-form-redesign.md`.
