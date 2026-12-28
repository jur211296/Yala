---
id: 2026-12-27-animaciones-resorte-c-guardar-presupuesto-mas
status: done
priority: medium
area: "panel, budgets, transactions, design-system"
created: 2026-12-27
updated: 2026-12-28
card: YAL-29
source: "YAL-29, opción C; segunda de dos piezas"
---

# Animaciones expresivas: guardar un gasto, abrir un presupuesto y tocar el +

## Qué cambia

- **Guardar un gasto:** al tocar «Aceptar», el registro vuela desde la pantalla de éxito hasta su fila en Últimos registros,
  que se ilumina un momento. Vale también para un ingreso y para una transferencia (la pata que sale).
- **Si su fila no se ve entera** (el Panel arriba del todo, otra pantalla, una fecha que no cae entre los cinco últimos), final
  discreto: el registro baja un poco con la hoja y se desvanece. El Panel no se mueve solo.
- **Abrir un presupuesto:** la tarjeta se expande hasta ser el detalle y, al volver, se recoge en su sitio. La barra de
  pestañas sigue ahí. En el iPad y en ventana ancha se abre en su columna, como antes.
- **Tocar el +:** las opciones de la hoja saltan una tras otra. El abanico de mantener pulsado y la mascota escondible no
  cambian.
- **Con Reducir movimiento**, todo queda como antes.

## Lo que hay que saber

- Al abrir Yala, el Panel empieza arriba y Últimos registros queda bajo el pliegue: ahí se ve el final discreto. El vuelo
  entero se ve con la lista a la vista.
- Con «Ocultar montos», lo que vuela también los oculta.
- Lo que se guarda sin pasar por «Gasto guardado» (aprobar en la Bandeja o en Yala IA) no vuela. Si el formulario se abrió
  desde otra hoja, final discreto: al cerrarse no se ve el Panel.
- La vuelta del presupuesto es el zoom del sistema; la ida la anima Yala. El porqué, en la regla.

## Dónde está

`Yala/App/DesignSystem/Movimiento/` (`VueloDelGasto`, `AperturaDePresupuesto`, `SaltoDeOpcion`). Regla:
`.claude/rules/diseno/animacion-y-fluidez.md`, «Movimiento expresivo». Pruebas: `YalaTests/MovimientoAcciones/` y
`YalaUITests/MovimientoAcciones/`. La primera pieza: `2026-12-27-animaciones-resorte-c-panel-y-periodo`.
