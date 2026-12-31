---
id: 2026-12-30-presupuesto-elige-moneda-en-la-app
status: done
priority: medium
area: "budgets"
created: 2026-12-30
updated: 2026-12-31
source: Decisión de Jürgen del 30-dic-2026; corrige PRE-22 de la auditoría de paridad.
toca:
  - Yala/App/Views/Planning/BudgetEditorView.swift
  - Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/
  - webapp/src/client/app/PresupuestoDetalle.tsx
---
# El presupuesto deja elegir su moneda también en el iPhone

**Decidido por Jürgen (30-dic-2026).** La app y la web tienen selector de moneda. Al crear, la moneda propuesta es la principal de la persona, o la de la cuenta si el presupuesto es de una sola cuenta.

**Qué falta.** En el iPhone la moneda sale sola y no se puede cambiar. La web ya tiene el selector (YAL-870): comprueba que propone lo mismo.

**Listo cuando.** Con euros de moneda principal y sin presupuestos, los dos proponen euros; con una sola cuenta en dólares, dólares; y en los dos se puede cambiar. Con una prueba en cada lado.

## Resolución (31-dic-2026, YAL-918)

- **App:** cápsula de moneda junto al monto, en el formulario y en el paso del tope del asistente. Abre el selector de moneda de las cuentas.
- **Al crear:** propone la principal, o la de la cuenta si es una sola. La elegida a mano ya no la pisa ninguna cuenta. Al editar sale la guardada.
- **Al cambiarla:** el límite se convierte al cambio de hoy, como lo gastado; al volver a la primera sale el número escrito.
- **Web:** ya proponía bien. Se corrigió que el límite se quedara con el mismo número en otra moneda, y que una cuenta pisara la moneda dicha en el chat de Yala IA.
- **Pruebas:** `YalaTests/MonedaPresupuesto/`, `YalaUITests/MonedaPresupuesto/` y `webapp/test/moneda-presupuesto-y-sesion-de-prueba/`.
