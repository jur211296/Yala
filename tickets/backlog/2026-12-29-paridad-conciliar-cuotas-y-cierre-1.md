---
id: 2026-12-29-paridad-conciliar-cuotas-y-cierre-1
status: backlog
priority: high
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Conciliador.tsx
  - webapp/src/client/app/conciliadorMotor.ts
  - webapp/src/client/i18n/areas/conciliador.ts
  - webapp/src/worker/conciliador.ts
---
# Paridad app y web: Conciliar: cuotas y cierre (1 de 2)

**Qué gana la persona.** Reconoce una compra en cuotas, deja editar antes de registrar y ajusta el saldo al final.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-conciliar-cuotas-y-cierre-1`: ahí está cada diferencia con su captura.

## Arreglos

### La web no crea ni convierte una compra en cuotas a partir de una cuota del banco (CTA-03, alta)

- **En el iPhone:** Con «cuota 1 de 6» ofrece registrar la compra completa o solo esa cuota. Si ya la tienes como un solo gasto, ofrece «Pasarla a cuotas». También cuenta el interés de la cuota.
- **En la web:** Solo reconoce cuotas de compras que ya están en cuotas. Si no lo están, trata la cuota como un gasto suelto; con la compra entera registrada dice «Monto distinto» (con «Dejar el mío» elegido) y ofrece cambiar el total por el de una cuota. El interés que Yala apuntó aparte sale «Solo en Yala».
- **Ejemplo, y prueba de cierre:** Saga S/ 1,200 en Yala el 9 de noviembre y «CUOTA 01/06» de S/ 200 en el banco el 10. App: propone pasarla a 6 cuotas. Web: Monto distinto, Yala S/ 1,200 · banco S/ 200; con «Usar el del banco» la compra queda en S/ 200. Ejecutado con el motor de la web.
- **Arreglo:** Portar a la web las propuestas de compra en cuotas, la conversión de un gasto y el reconocimiento del interés.
- **Código iPhone:** `Yala/App/Logic/Conciliador/ConciliadorMotor.swift:762`, `Yala/App/Logic/Conciliador/ConciliadorModelo.swift:328`, `Yala/App/Views/Accounts/Conciliador/ConciliadorCuotasView.swift:125`
- **Código Web:** `webapp/src/client/app/conciliadorMotor.ts:240`, `webapp/src/client/app/conciliadorMotor.ts:407`

### No se puede editar un movimiento antes de registrarlo (CTA-05, media)

- **En el iPhone:** Tocar una fila abre su edición: nombre y categoría, y en una compra en cuotas también el total y la fecha.
- **En la web:** Solo se marca o se desmarca.
- **Arreglo:** Hoja de edición de la fila con nombre y categoría.
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorEditarFilaSheet.swift:40`, `Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift:279`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:446`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
