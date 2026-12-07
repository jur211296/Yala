---
id: filtros-exportar-y-registros-nombran-subcategoria-mas-n
status: backlog
area: records
priority: low
created: 2026-12-07
updated: 2026-12-07
source: encargo 2026-12-07-pulido-2-3-1
---

# Las cabeceras «Categorías» de Exportar y de Registros dicen «Subcategoría +N»

## Qué pasa

El lote de pulido de 2.3.1 arregló el chip de «¿Qué gastos cuenta?» del presupuesto: con una categoría
entera elegida decía «Delivery +10» (primera subcategoría + el resto) y ahora dice «Comida».

El mismo texto sale de `selectedCategoriesText(selectedSubcategories:)` en dos sitios más, que quedaron
fuera del encargo:

- Exportar: `Yala/App/Views/ExportWizard/ExportRecordsView.swift:524`.
- Filtros de Registros: `Yala/App/Views/Records/RecordsFiltersView.swift:289` (y su `accessibilityValue`, :307).

Allí es una cabecera de filtro, no un chip, así que contar subcategorías puede tener sentido. Hay que decidir
si se alinea con el presupuesto.

## Cómo se arreglaría

Reusar `BudgetWhatCountsChipText.text(for:)` (al final de `BudgetEditorView.swift`), moviéndolo a un sitio
compartido si se adopta en más pantallas.
