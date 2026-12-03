---
id: 2026-12-03-hallazgos-lote-b-textos-marcas
status: done
priority: medium
area: estadisticas
version: "2.3.1"
created: 2026-12-03
updated: 2026-12-03
card: tablero-hallazgos-de-cierres-lote-b-textos-y-mar-fifv
source: hallazgos aprobados por Jürgen el 3-dic para 2.3.1 (lote B, textos y marcas)
---
# Textos y marcas desfasados con «Solo gastos», la nota de salud y las tasas aproximadas

Lote B de los hallazgos de 2.3.1. Cada punto se confirmó contra `origin/2.3.1` antes de tocarlo.

## Hecho

1. **Ayuda del «Flujo del dinero» con «Solo gastos»** (`h-cca254c542`). Ya no dice «por dónde entra (ingresos)»: con el
   modo dice «El recorrido de tu gasto del período: a dónde va…». Sin el modo, el texto de siempre.
2. **Vistas previas del widget de Flujo de caja** (`h-997f768373`). La de la hoja «?» y la de Configurar panel le
   pasaban `isExpensesOnlyMode: false`: con «Solo gastos» enseñaban «Ingresos» y la barra de gastos a medias. Ahora
   reciben el modo, como el widget del Panel (que ya escalaba bien desde el lote A de Solo gastos).
3. **Hoja de la parte «Presupuestos»** (`h-f0bc22e0f3`). Con presupuestos y sin nota decía «Tu presupuesto empieza a
   contar el mes que viene», falso desde que un presupuesto cuenta desde el período en que se creó. Ahora: «Ninguno de
   tus presupuestos cubre este período, así que esta parte no cuenta.»
4. **«≈» en tres totales** (`h-e2ecc665ae`): el total de «Distribución del flujo» (Sankey), el de «Top categorías» del
   Panel (la marca de la tarta de categorías: mismas filas, misma cifra) y el KPI de ingresos y de gastos de
   Tendencias (por lado, con la regla del flujo de caja: `SideApproximateMark`).
5. **Marca del resumen con IA en Distribución** (`h-a6a1e08c98`). Distribución enseña el mismo texto que Observaciones
   y ahora también «Escrito con tus datos de las… · Actualizar» cuando se escribió con cifras viejas
   (`AIStaleMarkView`, compartida por las dos pantallas).
6. **Vista previa del import** (`h-b24d2c6f5d`). La fila de saldo inicial de una cuenta nueva que no se elige con el
   plan gratuito sale en la lista de las que no entran, en su orden de fila.

Textos nuevos en `HallazgosLoteB.strings`, 16 idiomas.

## Ya resuelto (no se tocó)

- El KPI «Tus ingresos cubren el 457 %» de Tendencias con «Solo gastos»: lo quitó el lote B-C de Solo gastos
  (commit `ef4fd287a`).
- La tarta de Distribución con devoluciones sin «≈» (`h-6335ec648f`): cerrado en `pie-header-total-unmarked`
  (23-nov). La parte «con filtro de categoría» es lo elegido, que por decisión no se mide (`fx-category-totals-unmarked`).
- «Guardar 7 · S/ 248.71» en dos líneas (`h-15cdc498b4`): el botón pasó a una línea que encoge el mismo 22-nov, después
  del hallazgo (commit `83a154dbc`).

## Pruebas

`YalaTests/HallazgosLoteBTextosMarcas/` (textos en 16 idiomas, cableado, «≈» con casos que discriminan e import).
