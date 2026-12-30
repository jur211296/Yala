---
id: 2026-12-29-eliminar-subcategoria-suelta-pagos-y-presupuestos
status: backlog
priority: medium
area: "app, web, budgets"
created: 2026-12-29
updated: 2026-12-29
source: Paridad de categorías (YAL-848).
toca:
  - Yala/App/ViewModels/SubcategoryTransferViewModel.swift
  - webapp/supabase/web9_08_paridad_categorias.sql
---
# Al eliminar una subcategoría moviendo sus registros, sus pagos y presupuestos no la siguen

**Qué le pasa a la persona.** Mueve los registros de Café a Restaurantes y elimina Café. Sus pagos planificados, favoritos y pendientes se quedan sin subcategoría, y un presupuesto que solo contaba Café pasa a contar todos los gastos. Con una categoría entera no pasa: ahí todo pasa al destino (`CategoryRecordsMoveService`).

**Dónde.** `SubcategoryTransferViewModel.transferTransactions` solo mueve registros. La web hace lo mismo a propósito, por paridad, y avisa antes de confirmar.

**Decisión pendiente.** Recomendado: que todo siga a los registros en los dos lados, como con una categoría.

## Cómo se sabe que está listo

El ejemplo de Café da lo mismo en la app y en la web, con el presupuesto contando Restaurantes.
