---
id: 2026-12-27-lote-cifras-aproximadas-y-permisos
status: done
priority: medium
area: "scheduled-payments, panel-dashboard-logic, notifications-permissions-delivery"
created: 2026-12-27
updated: 2026-12-27
card: "YAL-787"
source: "Encargo 2026-12-27-lote-cifras-aproximadas-y-permisos"
---

# Lote 2.4: «≈» en Pagos y en Tendencias del Panel, y «En silencio» en Permisos

## Qué cambia para quien usa Yala

- **Pagos planificados.** «Te falta pagar», «Pagaste X de Y», las cápsulas del mes y la tarjeta pequeña del Panel llevan
  «≈» también cuando el total sale de un tipo de cambio aproximado. Antes solo lo llevaban con montos variables.
- **Panel › Tendencias › Saldo.** Llevan «≈» el saldo con que empieza el período, el del globo al tocar un día, el
  promedio y las cifras de la vista de semana, cada uno solo si ese dato es aproximado. VoiceOver lo dice igual.
- **Panel › Tendencias › Ingresos y Gastos.** El total lleva «≈» como en Estadísticas, cada lado el suyo.
- **Permisos de Yala.** Si las notificaciones están permitidas pero iOS no las muestra en la pantalla bloqueada ni como
  tiras, la fila dice «En silencio», explica por qué y lleva a la configuración de notificaciones de iOS.

Ningún importe cambia. El umbral es el de toda la app: 5 % (`ApproximateMarkThreshold`).

## Qué se tocó

- `ScheduledPaymentStatusViews.swift`: `RatedSum` suma cada importe con la parte que salió de una tasa aproximada; lo
  usan la lista, su cabecera y la tarjeta del Panel.
- `TrendDataProcessor`, `PanelTrendSummaryLogic` y `FlujoMotorMesEntrada`: ya calculaban la duda y la tiraban; ahora la
  devuelven junto al mismo valor.
- `ChartSpokenSummary` y `WidgetInfoSheet` (hallazgos del revisor): la lectura de VoiceOver de la gráfica y el total de la
  ayuda del widget de Pagos.
- `PermissionsSettingsView.swift`: `NotificationQuietDelivery`. Dos textos nuevos en los 16 idiomas.

## Decisiones

- Al recorrer Ingresos o Gastos la cifra de un día va sin marca, como en Estadísticas.
- Con una de las dos salidas de iOS encendida, la fila sigue en «Permitido».

## Fuera

- Estadísticas › Tendencias usa la misma gráfica y no marca los días: `statistics-trend-chart-does-not-mark-approximate-days`.

## Cómo se probó

- `YalaTests/LoteAproximadosYPermisos/`: con tasa aproximada y exacta en cada punto, y por debajo del 5 %.
- Simulador, antes y después con los mismos datos: un pago en yenes, una cuenta en yenes, días sin tasa y los ajustes de
  notificaciones de iOS cambiados a mano.
