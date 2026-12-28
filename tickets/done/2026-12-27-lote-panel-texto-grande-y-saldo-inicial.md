---
id: 2026-12-27-lote-panel-texto-grande-y-saldo-inicial
status: done
priority: medium
area: "panel, groups"
created: 2026-12-27
updated: 2026-12-28
card: YAL-791
source: "hallazgos pendientes de 2.4"
---

# Lote: Panel con texto grande, signo en cero y saldo inicial de Grupos

Cuatro arreglos en un PR:

1. Las tarjetas pequeñas del Panel crecen con su contenido y a la par de su pareja; el chip de la ayuda ya no se corta
   (YAL-686, `2026-12-22-widgets-pequenos-se-salen-de-192-pt`).
2. Las fechas del pie de la gráfica del saldo se leen con texto de accesibilidad: se mide la letra de verdad, se quitan las
   de en medio que no caben y la primera y la última bajan de letra solo si no caben juntas (YAL-466).
3. «Entradas y salidas» ya no pinta «+0» ni «-0» (`2026-12-04-cashflow-widget-signo-con-cero`).
4. El saldo inicial de Grupos vuelve a mirar qué reemplaza al confirmar
   (`2026-12-04-saldo-inicial-grupos-reemplazo-al-guardar`).
