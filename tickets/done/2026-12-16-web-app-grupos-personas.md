---
id: 2026-12-16-web-app-grupos-personas
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-grupos-personas (lote 7 de 23 de la auditoría de Yala web contra la app, YAL-534)
---
# Yala web: «Personas» en Grupos, con lo que debes y te deben a cada una

Séptimo de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`.

## Paso 0

- **`/personas` es una sección nueva** y `/personas/<id>`, el detalle, como Presupuestos y Pagos dentro de Planificación. Marca
  Grupos en la barra y en las pestañas, y la ven también las cuentas «solo Grupos».
- **El `<id>` es un resumen de la clave de la persona**, no su cuenta: la dirección no enseña identificadores de otros.
- **Sin ruta nueva en el servidor.** Las personas van en la respuesta de `/api/grupos` (mismos grupos leídos una vez, así la suma
  cuadra siempre con la cabecera) y el detalle, en `/api/grupos/detalle` con el id de la persona.
- **La cabecera sigue contando las personas** (la app también) aunque salgan de la lista de Grupos.
- **Los archivados cuentan en Personas y no en la cabecera**, como en la app. Si alguno tiene deuda contigo, la pantalla lo dice.
- **Saldar es fila a fila**: un botón por grupo y divisa, con la hoja de pago de siempre. Sin «Saldar todo».
- **Préstamos en lectura**: los abiertos, con lo abonado, la fecha acordada y el resto del saldo.

## Qué cambia para quien usa la web

- **Grupos tiene dos mitades, «Grupos | Personas»**, también en las cuentas «solo Grupos». Lo que compartes con alguien fuera de
  un grupo ya no sale como un grupo más.
- **Cada persona sale una vez**, con lo que te debe y lo que le debes por divisa, sumando todos tus grupos. Las liquidadas van
  plegadas debajo, y la que tiene un préstamo abierto lleva su marca.
- **Al abrir una** ves la cifra, de qué grupo sale cada parte, y los gastos y pagos con ella. Se puede mirar un solo grupo.
- **Los préstamos** dicen cuánto falta, cuánto se abonó y la fecha para devolver. Se apuntan en el iPhone.
- **Saldar** va grupo por grupo, con la hoja de siempre y el importe puesto.
- **El ojo tapa también «Tu parte»** en los gastos de un grupo, que se quedaba a la vista.

## Diferencias con la app

- Lo que alguien te debe por una venta en cuotas no entra en su cifra; en la app sí. En la web está en Cuotas.
- Sin «Saldar todo», sin Estadísticas de la persona y sin compartir la imagen del préstamo.
- Quien solo comparte contigo lo de fuera de un grupo dice «Sin grupo», y no «En Sin grupo».
- Dos filas antiguas de la misma persona se juntan por iCloud solo si su clave es un identificador de iCloud de verdad.

## Casos de Swift que no se pasaron

`memberAliases` y `byGroup` (Estadísticas), los avisos y el flujo de caja de los préstamos, leer un monto escrito y
`CompartidoChipLogic`: la web no los tiene.

## Para los demás lotes

- `Grupos.tsx` exporta la lista con su detalle (`ListaYDetalle`), el marco de lo abierto (`Abierto`), sus pestañas y las filas de gasto
  y de pago. El lote del detalle completo de un grupo las usa y mejora las dos pantallas a la vez.
- `/api/grupos` lo guarda `Shell.tsx`: pasar de Grupos a Personas no lo vuelve a pedir.

## Pruebas

- `webapp`: `npm run typecheck`, `npm test` (700) y `npx vite build`.
- Los casos de `CompartidoPersonasLogicTests`, `CompartidoPersonDetailLogicTests` y `PrestamosLogicTests` que aplican, con los mismos
  números, y las dos respuestas del servidor: la suma de las personas es la de la cabecera, y con una persona y dos grupos la
  lista enseña dos.
- Recorrido en Chromium con el Worker de verdad y datos inventados, incluido un pago, y axe (WCAG 2 A y AA) a 390, 820 y
  1280 px, claro y oscuro, y en ocho idiomas más: 213 comprobaciones sin fallos.
- Sin probar: datos reales y Safari.
