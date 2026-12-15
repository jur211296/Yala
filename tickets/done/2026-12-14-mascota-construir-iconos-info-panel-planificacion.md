---
id: 2026-12-14-mascota-construir-iconos-info-panel-planificacion
status: done
priority: medium
area: design-system
created: 2026-12-15
updated: 2026-12-15
card: YAL-455
source: Pieza 9 de 11 de la construcción de la mascota (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Card YAL-455 (https://linear.app/yala-pe/issue/YAL-455).
---
# (i) con mascota en Panel, Planificación, Reportes y formularios

Card: [YAL-455](https://linear.app/yala-pe/issue/YAL-455). Pieza 9 de 11 de [YAL-439](https://linear.app/yala-pe/issue/YAL-439).

## Paso 0 · decisiones antes de escribir

- **Un (i) que es botón o que acompaña a un texto que explica algo lleva la Gota**; un símbolo de estado, no.
- **Con la mascota apagada vuelve el (i) exacto de cada pantalla**, que es distinto en cada una: lo pasa quien llama
  (`InfoConMascota`). Los botones que hoy pintan el «?» usan `InfoAyudaEtiqueta`, de la pieza base.
- **El componente base no se toca.** El tamaño es el suyo (22 pt); donde no cabe, se queda el (i) de hoy.

## Qué cambia para quien usa la app

Los (i) y los «?» de ayuda del Panel, Estadísticas, Planificación, Reportes y los formularios llevan la Gota de Yala IA
dentro del círculo. Tocan y explican lo mismo que antes. Con la mascota apagada vuelve el ícono que tenía cada pantalla.

## La lista, archivo por archivo

| Archivo | Qué había | Qué pasó |
|---|---|---|
| `PanelSectionPreferencesSheet` | Botón (i) junto a cada widget | Cambiado |
| `NeedTrendWidget` | (i) sobre «no aplica a ingresos» | Cambiado (sin captura) |
| `BudgetDetailView` | (i) del título «Detalles» | Cambiado |
| `RecurringFromRecordSheet` | (i) de por qué un registro no se puede usar | Cambiado |
| `CashFlowCellDetailSheet` | Dos (i): lo anotado en la categoría madre y el pago borrado | Cambiados (sin captura) |
| `NewTransactionView` | (i) del aviso «se sincroniza con un grupo» | Cambiado |
| `ExportRecordsView` | (i) de la nota de «Solo gastos» | Cambiado |
| `FilterComponents` | (i) de «selecciona una única moneda» | Cambiado (sin captura) |
| `DividirBoletaSteps` | (i) de «Es opcional» | Cambiado |
| `AccountRemovalSheet` | (i) de cada aviso al quitar una cuenta | Cambiado |
| `WidgetInfoButton` (fuera del toca) | «?» de las tarjetas del Panel y Estadísticas | Cambiado |
| `HeroMonthView`, `HeroHeader` (fuera del toca) | «?» junto al número grande | Cambiados |
| `TodayHintGlassPill` | (i) de 11 pt dentro de la cápsula «Hoy» de la gráfica | **No**: el círculo de 22 pt no cabe sin agrandar la cápsula sobre la gráfica |
| `Avisos24AprobarVista` | (i) del motivo cuando falta un dato | **No**: la vista también se compila en la extensión del aviso, que no tiene el componente ni ve si la mascota está apagada |
| `WidgetInfoPreviewFactory` | Solo un comentario | Comentario al día |
| `FinancialScoreView` (fuera del toca) | «?» propio | **No**: la vista no se usa en ninguna pantalla |

## Capturas

Yala Dev, simulador iPhone 17 Pro: ocho pantallas en claro, oscuro, texto grande de accesibilidad y mascota apagada.
En `~/Claude/entregas/2026-12-15-mascota-construir-iconos-info-panel-planificacion/evidencia/`.

## Pruebas

Build de los dos schemes sin avisos nuevos en lo tocado, suite unitaria completa (19.325 casos) y 15 casos de interfaz de
Panel, Distribución, Reusar, Exportar, pasar a un grupo, quitar cuenta y presupuesto. Todo en verde.

## Decidido sin consultar

- **«Detalles» del presupuesto cuenta como (i)**, aunque encabeza una sección: Jürgen pidió el (i) del título y todos los
  (i), y al lado de los demás se vería como un olvido.
- **Tres «?» fuera del toca** (tarjetas, saldo del Panel y número de Estadísticas): no estaban en la pieza 9 ni en la 10.
- **Los (i) de 12 pt junto a notas chicas sí cambian**: el círculo de 22 pt cabe en la línea, visto en captura.
- **`InfoConMascota`**, vista chica nueva que recibe el (i) de cada pantalla para cuando la mascota está apagada. La
  pieza 10 puede usarla.

## Saltado o asumido sin preguntar

- Sin captura: los dos avisos de Flujo de caja, el de «no aplica a ingresos» y el de la moneda única. Usan la misma vista.

## Lección

Buscar solo `info.circle` dejaba fuera los (i) más vistos de la app: los botones del Panel pintan un «?».
