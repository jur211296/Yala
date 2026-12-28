---
id: 2026-12-27-animaciones-resorte-c-panel-y-periodo
status: done
priority: medium
area: "panel, statistics, design-system"
created: 2026-12-27
updated: 2026-12-28
card: YAL-790
source: "YAL-29, opción C; primera de dos piezas"
---

# Animaciones expresivas: abrir el Panel, cambiar de período y la píldora

## Qué cambia

- **Abrir el Panel:** las tarjetas suben desde abajo, una tras otra, desenfocadas al principio, y sus barras se llenan. Una
  vez por arranque. Ya no queda la pantalla vacía bajo el saldo: el esqueleto aguanta hasta que están las cifras.
- **Cambiar de período:** las cifras ruedan dígito a dígito, las barras cambian de largo con rebote y las donas entran con
  resorte. Una categoría que cambia de puesto se reemplaza, así que sus nombres nunca se pisan.
- **La píldora** (Detalle | Gráficas y las demás): medio segundo, con rebote contra la pared del carril.
- **Con Reducir movimiento**, todo queda como antes.

## Lo que hay que saber

- En Estadísticas, la cifra grande rueda si el último cálculo tardó 0,6 s o menos. Con más datos sale el esqueleto, como
  antes. Resumen lo enseña siempre.
- Registros solo hace rodar su cifra de arriba: es una lista larga.
- Las pruebas de interfaz corren sin este movimiento; `-uitest-movimiento` lo enciende.

## Dónde está

`Yala/App/DesignSystem/Movimiento/`. Regla: `.claude/rules/diseno/animacion-y-fluidez.md`, «Movimiento expresivo». Pruebas:
`YalaTests/MovimientoPanel/`. La segunda pieza (guardar un gasto, abrir un presupuesto y tocar el +) va aparte.
