---
id: 2026-12-11-cuotas-fila-detalle-y-primera-cuota
status: done
priority: medium
area: "cuotas, registros"
created: 2026-12-11
updated: 2026-12-11
source: "encargo 2026-12-11-cuotas-fila-detalle-y-primera-cuota · decisiones 1A y 4A de Jürgen sobre las maquetas (https://claude.ai/artifact/1ouYeim6YrBjXRog2MPbFH) · card YAL-385"
---

# Cuotas: la fila «Cuotas» en el detalle del gasto y una primera cuota que dice el corte y el día de pago

Card: [YAL-385](https://linear.app/yala-pe/issue/YAL-385/cuotas-fila-en-el-detalle-y-primera-cuota-con-corte-y-dia-de-pago).
Construye los puntos 1 y 4 de `tickets/backlog/2026-12-11-cuotas-desde-el-registro.md`. Los puntos 2 (2A) y 3 (3B)
van en otra sesión.

## Qué cambia para quien usa la app

**1A · «Pasar a cuotas» es una fila del detalle.** En el detalle de un gasto con tarjeta de crédito, la tarjeta de
detalles tiene una fila **Cuotas** justo debajo de **Cuenta**: «Pasar a cuotas ›» si se pagó al contado, «6 cuotas ·
Cuota 2 de 6 ›» si ya va en cuotas. Tocarla abre el mismo formulario de siempre. La tarjeta suelta de abajo, que
había que buscar desplazando la hoja, ya no está.

**4A · La primera cuota se entiende.** El selector «Primera cuota» dice la fecha del pago («22 ene 2027») y no solo
el mes. Debajo va siempre, también con intereses, en qué corte entra y qué día se paga:

| Caso | Frase (es-419) |
|---|---|
| Con corte y pago | «Entra en tu corte del 10 ene · la pagas el 5 feb.» |
| Con meses de gracia | «Entra en tu corte del 10 ene · con 1 mes de gracia, la pagas el 5 mar.» |
| Pasada a cuotas con el corte de la compra ya cerrado | «La compra del 28 nov entró en tu corte del 1 dic, que ya cerró. Las cuotas empiezan en tu corte del 1 ene · la pagas el 22 ene.» |
| Solo día de pago | «La pagas el 5 ene. Sin día de corte, contamos desde el día siguiente a la compra.» |
| Sin fechas | «Tu tarjeta no tiene fechas. Contamos un mes desde la compra: 11 ene.» + botón «Poner las fechas de la tarjeta», que abre el formulario de la cuenta |

El pie de la TEA pasa a su fila. El cálculo de la primera cuota no cambia: la frase sale del mismo ciclo de
`CreditCardStatementLogic` que ya la calculaba.

## Pruebas

- `YalaTests/Cuotas24/PrimeraCuotaCorte/PrimeraCuotaCorteTests`: los cinco casos de la frase con fechas fijas en Lima
  (con días, el día del corte, con gracia, corte ya cerrado, pasada antes del corte, solo pago, sin días, sin días con
  gracia, solo corte), la paridad de las 14 claves nuevas en los 16 idiomas (mismos huecos `%…`, la clave vieja ya no
  está) y la frase en español contra la del artifact. **Mutante** (el corte del ciclo siguiente en vez del de la
  compra): dos casos en rojo.
- `YalaUITests/Cuotas24/FilaDetalle/CuotasFilaDetalleUITests`: la fila Cuotas se toca sin arrastrar la hoja (su centro
  queda por encima del pie, también en el iPhone SE) y abre «Pasar a cuotas»; la frase del corte sigue al encender
  «Con intereses» y el pie de la TEA sale en su fila.
- Capturas de antes y después en el iPhone SE y el Pro Max, claro y oscuro, texto normal y AX5.

## Fuera del `toca:`

- `Yala/Utils/L10n+Cuotas24.swift`: los textos nuevos se leen por `Cuotas24Text`, así que hizo falta tocarlo.
- `YalaUITests/Cuotas24UITests.swift` conserva `traerSobreElPie` (desplazaba la hoja hasta la tarjeta vieja). Con la
  fila arriba su bucle no corre; quitarlo era salir del `toca:`.

## Encontrado

- **En el iPhone SE, a media altura, la fila Cuotas asoma solo la mitad de arriba bajo el pie** (Duplicar · Recurrente
  · Eliminar). Se toca sin arrastrar, pero el texto queda medio tapado. En el Pro Max se ve entera. Capturas en la
  entrega.
- **«Editar cuotas» de una compra ya en curso corre la primera cuota al guardar** (card YAL-389, por lectura del
  código, sin reproducir): el editor cuenta la primera cuota desde hoy y, al guardar aunque solo cambie la TEA, la
  primera cuota pasa al pago del próximo corte.
