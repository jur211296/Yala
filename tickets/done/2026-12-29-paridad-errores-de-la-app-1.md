---
id: 2026-12-29-paridad-errores-de-la-app-1
status: done
priority: high
area: "web, app, scheduled-payments, statistics"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/Calculators/SankeyFlowCalculator.swift
  - Yala/App/Logic/Helpers/NeedTrendHelper.swift
  - Yala/App/Views/Statistics/CategoriesTabView.swift
  - Yala/Services/EntityDeletionService.swift
  - webapp/src/client/app/PagoDetalle.tsx
  - webapp/src/worker/escrituraPlanificacion.ts
---
# Paridad app y web: iPhone: cuentas y avisos que hoy fallan en la app (1 de 2)

**Qué gana la persona.** Aquí la web lo hace bien: borrar un pago no debe borrar tus registros, y una devolución debe restar en los gráficos.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-errores-de-la-app-1`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- Al eliminar un pago planificado, ¿qué pasa con sus registros? Recomendación: no borrar registros. Es lo que promete el texto, y borrar un gasto real cambia tu saldo.
- Una devolución, ¿resta o suma en los gráficos por categoría? Recomendación: que reste en los dos lados: es lo que hace la lista que está debajo.

## Arreglos

### Al eliminar un pago, la app borra sus registros de este mes y la web no (PAGO-07, alta)

- **En el iPhone:** Dice «Tus registros no se borran», pero elimina los registros enlazados del mes en curso y futuros, y sus borradores de la Bandeja. Da unos segundos para «Deshacer».
- **En la web:** Solo elimina el pago: los registros y los borradores se quedan. No hay deshacer; pide un segundo toque.
- **Ejemplo, y prueba de cierre:** Alquiler de S/ 1,500 pagado el 5-dic con su registro. Eliminas el pago planificado el 29-dic. App: desaparece el gasto y el saldo de la cuenta sube S/ 1,500. Web: el gasto sigue y el saldo no cambia.
- **Arreglo:** Decidir una regla. La que promete el texto de la app es no borrar registros: la app debería desvincularlos siempre; la web, además, quitar el borrador pendiente y ofrecer deshacer.
- **Nota:** Fallo de la app, no de la web: el texto y lo que hace se contradicen. Los registros de un grupo solo se desvinculan. No comprobé si el iPhone limpia algo más al recibir el borrado hecho en la web.
- **Código iPhone:** `Yala/Services/EntityDeletionService.swift:246-272`, `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:2107-2133`, `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:2437`, `Yala/Resources/es.lproj/Localizable.strings:7441`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:664`, `webapp/src/client/app/PagoDetalle.tsx:246-272`

### Una devolución suma en el flujo de la app y resta en el de la web (EST-07, alta)

- **En el iPhone:** El flujo suma cada movimiento en positivo: una devolución engorda su categoría y no cuadra con el total de arriba.
- **En la web:** Las devoluciones restan; el flujo cuadra con la lista de debajo.
- **Ejemplo, y prueba de cierre:** Ropa: compra de S/ 100 y devolución de S/ 30. En la app el flujo dibuja Ropa S/ 130; en la web, S/ 70. La lista de categorías dice 70 en las dos.
- **Arreglo:** En la app: sumar con signo hacia su lado, como la lista. La web está bien.
- **Nota:** En la app fue a propósito: el 23-dic se dejó este gráfico sumando importes sin signo. Pide tu decisión.
- **Código iPhone:** `Yala/App/Logic/Calculators/SankeyFlowCalculator.swift:104`, `Yala/App/Logic/Calculators/SankeyFlowCalculator.swift:133`
- **Código Web:** `webapp/src/client/app/estadisticas/calculos.ts:94`, `webapp/src/worker/lecturas/estadisticas.ts:138`

### La necesidad de tus gastos suma las devoluciones en vez de restarlas (EST-08, alta)

- **En el iPhone:** «Gastos por necesidad» toma el valor absoluto de cada día (o mes). Una devolución en un día sin otros gastos se suma.
- **En la web:** «Por necesidad» da el neto del período.
- **Ejemplo, y prueba de cierre:** Opcional: gasto de S/ 100 el día 5 y devolución de S/ 50 el día 9. La app dice Opcional S/ 150; la web, S/ 50.
- **Arreglo:** En la app: sumar el período con signo y dejar el valor absoluto solo para la barra de cada día.
- **Código iPhone:** `Yala/App/Logic/Helpers/NeedTrendHelper.swift:83`, `Yala/App/Logic/Helpers/NeedTrendHelper.swift:104-107`
- **Código Web:** `webapp/src/worker/lecturas/estadisticas.ts:263`, `webapp/src/client/app/estadisticas/Distribucion.tsx:223`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-830)

- **PAGO-07.** Eliminar un pago planificado ya no borra registros en la app: se quedan todos, sin el enlace al pago, y solo se van sus borradores pendientes. La web también quita el borrador pendiente (con las funciones de `web9_01`; sin ellas, se queda en la Bandeja) y ofrece «Deshacer» 5 segundos. Un borrador unido a otro aviso se queda en la web.
- **EST-07.** En el flujo de la app una devolución resta: Ropa 70. Lo devuelto de más no se dibuja, como en la web.
- **EST-08.** «Necesidades» suma el neto del período: Opcional 50. La barra de cada día sigue en positivo.

Pruebas: `YalaTests/ParidadIphone/` y `webapp/test/paridad-iphone/`.
