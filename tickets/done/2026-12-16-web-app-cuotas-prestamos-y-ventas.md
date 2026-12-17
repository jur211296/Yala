---
id: 2026-12-16-web-app-cuotas-prestamos-y-ventas
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-16
source: encargo 2026-12-16-web-app-cuotas-prestamos-y-ventas (lote 5 de 23 de la auditoría de Yala web contra la app, YAL-532)
---
# Yala web: Cuotas en Planificación (compras, préstamos del banco y ventas)

Quinto de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`.

## Paso 0

- **Los préstamos van en «Compras · pagas»**, debajo de las tarjetas. En la app son una fila de Planificados; la pantalla de
  Pagos es de otro lote y el encargo los pide aquí.
- **Una sola lectura, `/api/cuotas`**, con los calendarios dentro: abrir un detalle no espera a la red.
- **Compras, préstamos y ventas se leen por separado.** Si a la nube le falta una columna o un permiso, las otras dos salen.
- **El nombre de quien te compró sale de `/api/grupos`**, que ya lo descifra. Solo se pide si hay una venta con persona.
- **Solo se porta lo que la pantalla lee.** Los casos de crear, editar, avisar y facturar la tarjeta no tienen qué probar aquí.
- **El chip de Pagos dice «Planificados»**, como la app desde que tiene tres.
- **El vacío no dice «regístralo aquí»**, porque en la web no se puede: dice que se registra en el iPhone.

## Qué cambia para quien usa la web

- **Planificación tiene un tercer chip, «Cuotas»** (`/cuotas`), también en «Más» y en la búsqueda. `/planificacion` abre
  Presupuestos, como antes.
- **Compras · pagas:** cuánto pagas este mes, las compras de cada tarjeta con su cuota, lo que queda y cuándo termina, los
  préstamos del banco y lo terminado.
- **Ventas · te pagan:** lo que te pagan este mes, qué parte está atrasada, lo que falta cobrar y quién te compró.
- **Cada una abre su detalle** con el calendario completo; en una ventana ancha, a la derecha. Un préstamo enseña cuatro
  cuotas y «Ver las N cuotas», con su capital y su interés.
- Todo en lectura: registrar, cambiar y cobrar sigue en el iPhone, y la pantalla lo dice.

## Diferencias con la app

- Los préstamos salen aquí y no en Planificados.
- Con la tarjeta sin día de corte la app y la web cuentan el mes de hoy. Con él, la lista va por el pago abierto y el
  calendario del detalle marca la cuota del mes: es así en la app y se dejó igual.
- Sin tarjetas de crédito, la app pide agregar una; aquí sale el mismo vacío que sin compras.

## Casos de Swift que no se pasaron

La web no crea, edita, avisa ni factura: fuera la primera cuota según el corte, lo que se guarda de un préstamo, lo que
factura la tarjeta, los avisos, el Flujo de caja y la ficha de una persona. El estado de cuenta de la tarjeta es del lote de
Cuentas.

## Para los demás lotes

- `pagoAbierto` (`lecturas/cuotasCalculo.ts`): el pago abierto de una tarjeta, para el lote de Cuentas.
- `pendientesDelMes` y `faltan` (`lecturas/ventasCuotas.ts`): lo que te deben por ventas, para Personas y el Panel.
- Metas será el cuarto chip: en el celular los chips van sin ícono y pasan a otra línea si no caben (`cuotas.css`).

## Pruebas

- `webapp`: `npm run typecheck`, `npm test` (607) y `npx vite build`.
- Los casos de `CuotasCalculoTests`, `CompraEnCuotasLogicTests`, `PrestamoBancoLogicTests`, `PrestamoTerminarLogicTests` y
  `VentaCuotasLogicTests` que aplican, con los mismos céntimos, y la lectura contra la nube falsa.
- Recorrido en Chromium con el Worker de verdad y datos inventados, y axe (WCAG 2 A y AA) a 390, 820 y 1280 px, claro y
  oscuro, y en siete idiomas más: sin fallos y sin desbordes.
- Sin probar: datos reales y Safari.
