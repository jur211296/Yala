---
id: 2026-12-18-cuotas-adelanto-parcial-web
status: done
priority: medium
area: webapp
created: 2026-12-18
updated: 2026-12-18
card: YAL-606
source: encargo 2026-12-18-cuotas-adelanto-parcial-web (parte 2 de 2; el iPhone es YAL-598). Autorizado por Jürgen el 18-dic, decisión t2471u.
---

# Cuotas web: adelantar N cuotas (pago parcial anticipado)

## Qué cambia para quien usa Yala web

- En el detalle de una compra en cuotas con tarjeta (Planificación → Cuotas) aparece **«Adelantar cuotas»**, junto a
  «Editar cuotas» y «Quitar las cuotas», mientras queden cuotas por adelantar. Una parte del saldo inicial no lo ofrece,
  como en el iPhone.
- La hoja pregunta **cuántas** adelantar, con − y + (de 1 a las que quedan, y dice hasta cuántas), y antes de confirmar
  enseña cuánto pagas ahora, el interés que te ahorras (si la compra tiene interés), cuántas cuotas quedan y la nueva
  última cuota. Al adelantar todas dice que con eso terminas de pagar la compra.
- Adelantar paga las **últimas** cuotas: el plan termina antes y la cuota de cada mes no cambia. En el calendario las
  adelantadas salen como **«Adelantada»**, y arriba «Ya adelantaste S/ X». «En cuotas, por venir» baja en lo adelantado.
- «Quitar las cuotas» de una compra con adelanto también borra el adelanto, como en el iPhone.
- Los textos son los del iPhone en los 16 idiomas, más cinco propios de la web (los botones − y +, «hasta cuántas»,
  «Adelantando…» y el aviso «Adelantaste N cuotas»).

## Qué se tocó

- `webapp/src/worker/lecturas/cuotasCalculo.ts`: port de `CompraEnCuotasLogic` de YAL-598 al céntimo: `terminos` con
  las adelantadas (acotadas a 0…cuotas; sin adelanto, las condiciones de siempre), `ultimaCuota`, `esAdelantada`,
  `cuotasFacturadas` (cuentan las adelantadas), `capitalFacturado`, `pendientes` (desde el pago abierto de la tarjeta),
  `montoAdelantado` y `adelanto` (la simulación). El estado, la cuota del mes y lo que falta ya no cuentan las
  adelantadas. Cada compra de la lectura trae `adelantadas`, `monto_adelantado` y una opción de adelanto por número.
- `webapp/src/worker/lecturas/cuotas.ts`: lee `installment_prepaid_count`; si la nube aún no tiene la columna, relee
  sin ella y todo sale como antes. Exporta `pagosAbiertos` para la escritura.
- `webapp/src/worker/escrituraCuotas.ts` y `rutasEscritura.ts`: `POST /api/cuotas/adelantar` valida 1…pendientes
  contra el pago abierto y llama a `web_adelantar_cuotas` (web8_02) con el TOTAL adelantado. «Quitar» manda
  `installment_prepaid_count: null` solo si había adelanto. Editar y quitar leen la columna con la misma relectura.
- Fuera del `toca:` y necesarios: `escrituraPersonal.ts` (la función en la lista cerrada de salida),
  `lecturas/tarjeta.ts` (lo «por facturar» usa `capitalFacturado`: con una cuota adelantada el corte sumaba la primera
  en vez de la última; mismo resultado sin adelanto) y `test/escritura-personal/base.test.ts` (la lista de rutas).
- `webapp/src/client/app/api.ts`, `Cuotas.tsx`, `cuotas.css` y `i18n/areas/cuotas.ts`: la hoja, el botón, el estado
  «Adelantada» en el calendario y los textos.

## Pruebas

- `test/cuotas.test.ts`: los casos de `AdelantoParcialLogicTests` (YAL-598) con sus mismas cifras, incluido el estado
  de cuenta de la tarjeta (S/ 833.25 → 1,899.75 de «Pagas en el corte» al adelantar 2 de 533.25; lo que debes no cambia).
- `test/paridad/cuotas-escritura.test.ts`: la ruta de punta a punta (total acumulado, rango, 403/404, errores de la base
  y web8_02 sin aplicar → 409 `escritura_apagada`), quitar con adelanto, la lectura (calendario, termina, opciones, por
  venir), la lectura sin la columna, el detalle y la hoja pintados, y los textos en los 16 idiomas.
- `npm run typecheck` limpio y `npx vitest run` 1919/1919 (sobre la rama de YAL-598, que trae el manifiesto v19).

## Lo que queda fuera

- Cuentas (estado de cuenta de la tarjeta), el detalle del registro y el conciliador todavía no leen las adelantadas:
  card YAL-615.
- Desplegar: requiere `webapp/supabase/web8_02_cuotas_adelanto.sql` aplicada antes del Worker (lo hace Dan). Sin ella
  la web sigue igual y «Adelantar» contesta 409 `escritura_apagada`.
- Deshacer un adelanto: el iPhone tiene la lógica pero no la ofrece en pantalla; la web tampoco.

## Diseño

Mobbin sin sesión en el Chrome de la sesión: la referencia fue la hoja del iPhone de YAL-598 (`AdelantarCuotasSheet`),
llevada a las piezas de la web (`Hoja`, `Datos`, botones redondos como el Stepper). Capturas de antes y después en
`~/Claude/entregas/Yala-2026-12-18-cuotas-adelanto-parcial-web/evidencia/`.
