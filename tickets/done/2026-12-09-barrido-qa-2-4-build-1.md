---
id: 2026-12-09-barrido-qa-2-4-build-1
status: done
priority: high
area: qa
created: 2026-12-09
updated: 2026-12-11
source: "Pedido de Jürgen (9-dic, t2338u) y partición aprobada el 11-dic (t2359s12957-resp). Card tablero-barrido-qa-profundo-de-2-4-con-todo-lo-e-i09c"
---

# Barrido QA de 2.4 build 1 — parte B: ventas en cuotas

Informe completo: `docs/qa/barrido-2-4-build-1/parte-b/informe.md`. La parte A deja el suyo en
`docs/qa/barrido-2-4-build-1/parte-a/`.

**La subida puede seguir (parte B): no**, por los hallazgos 1 y 2 (dinero ×100 al editar en regiones de punto de
miles). Pasa a «sí» cuando entre su arreglo.

Cerrado en el barrido de QA 2026-12-11: probado en el simulador en cuatro idiomas; los hallazgos siguen en sus cards.

## Hallazgo 1 · Editar una venta en cuotas multiplica el precio por 100

- Gravedad: alta. **Frena la subida: sí.**
- Card: `tablero-al-editar-una-venta-en-cuotas-el-precio-4k4k` (backlog 2.4, cierre autónomo).
- Medido en pt-BR: editar solo el título de una venta de S/ 1.000 la deja en S/ 100.000.
- Causa: `VentaCuotasEditorView` rellena el precio con `%.2f` en `en_US_POSIX` y lo lee con
  `AmountInputHelper.parseDecimal` en la región del teléfono.
- Entra con el PR de ventas en cuotas (https://github.com/jur211296/Yala/pull/1436); no existe en 2.3.1.

## Hallazgo 2 · Editar una compra en cuotas con intereses multiplica la TEA por 100

- Gravedad: alta. **Frena la subida: sí.**
- Card: `tablero-al-editar-una-compra-en-cuotas-con-inter-8pux` (backlog 2.4, cierre autónomo).
- Mismo molde en `CompraEnCuotasEditorView.cargar()`. Inferido del código; el hallazgo 1 mide el mismo camino.
- Entra con Cuotas 2.4 (lote P04); no existe en 2.3.1.

## Hallazgo 3 · La curva proyectada toma la venta como ingreso mensual fijo

- Gravedad: baja. Frena la subida: no.
- Card: `tablero-la-curva-proyectada-del-panel-y-estadist-a5df` (backlog 2.4, cierre autónomo).
- `ProjectedFlowBuilder` no saca las ventas como sí hace el Flujo de caja; tras un cobro parcial proyecta lo que falta
  de la cuota en curso para cada mes. Inferido del código.
