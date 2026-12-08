---
id: 2026-12-08-arreglos-chicos-2-4
status: done
priority: medium
area: "planning, reports, insights, ui"
created: 2026-12-08
updated: 2026-12-08
card: tablero-arreglos-chicos-2-4-lote-1-logo-del-pago-1ex5
source: "encargo del 8-dic-2026 (Jürgen autorizó encolar lo que pueda ir)"
---

# Arreglos chicos 2.4 (lote 1)

Cuatro arreglos en un PR contra `2.4`. Cada uno con su card; tres con su ticket propio.

| # | Qué | Ticket | Estado |
|---|-----|--------|--------|
| 1 | Logo en el pago planificado compartido (formulario y asistente) | `2026-12-08-pago-planificado-compartido-sin-logo` | hecho |
| 2 | Flujo de caja con letra XXXL: importes de 4 cifras cortados en el plan | este ticket | hecho |
| 3 | Insights: icono genérico de un presupuesto al abrir en frío | `insights-precomputed-icon-lookup` | hecho |
| 4 | El «+» aparece de golpe | `fab-appears-without-animation` | ya estaba hecho (PR #1289) |

## 2. Flujo de caja con letra XXXL

**Síntoma:** en el iPhone SE con la letra más grande que no es de accesibilidad (XXXL, la que la card llama «XXL»), en
Reportes › Flujo de caja las líneas del plan cortaban los importes de cuatro cifras: «S/ 8,….00», «S/ 3,….62»,
«S/ 2,….00». El barrido final de 2.3.1 (PR #1377) solo había apilado la fila con tamaños de accesibilidad.

**Arreglo:** las líneas del plan se apilan desde XXXL (`CashFlowSetupRowLayout.stacksLine`), con el molde que ya usaban
los tamaños de accesibilidad: marca, icono y chevron arriba; nombre, de dónde sale y el importe debajo a todo lo ancho.
Hasta XXL la fila no cambia. Las cabeceras de categoría («Ingresos S/ 11,719.62») sí cabían con XXXL y no se tocaron.

**Pruebas:** `YalaTests/ArreglosChicos24/FlujoCajaFilasApiladasTests` (la regla por tamaño y su cableado en la vista;
mutante: volver a «solo accesibilidad» lo pone en rojo). Capturas antes y después con
`ArreglosChicos24UITests.test_flujoDeCaja_conLetraXXXL_capturasDelPlan` en el SE.
