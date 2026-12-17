---
id: 2026-12-16-pulido-chico-2-4
status: done
priority: low
area: "planning, accounts, tests, cloud-sync, tooling"
created: 2026-12-16
updated: 2026-12-17
card: YAL-521
source: "encargo «Pulido chico de 2.4» (2026-12-16), relanzado el 2026-12-17"
---
# Pulido chico de 2.4: chips de Planificación, hoja de la cuenta a AX5, prueba de moneda, regla del reloj y gancho

Cards: YAL-521 (lote), YAL-133, YAL-125, YAL-129, YAL-57, YAL-128.

## Qué se hizo

- **YAL-133 · Planificación.** Al elegir un chip, la fila se coloca para dejarlo a la vista. Antes volvía al principio
  porque cambiar de chip rehace la pantalla (`.id(selectedTab)`). Si el borde de la pantalla cae justo entre dos chips
  (iPhone SE o 17 Pro con texto XXL), el hueco entre ellos se mueve lo mínimo para que uno asome cortado.
- **YAL-125 · Hoja de la cuenta a AX5.** Etiquetas e importes ya se leían enteros desde el 15-dic (`b148d567d4`). Se
  arregló lo que quedaba: el «+» de «Entró» se recortaba y se leía «−». A tamaño normal no cambia nada.
- **YAL-129 · Prueba del cambio de moneda con «Solo gastos».** Usa la cuenta sembrada sin transferencias y pasa.
- **YAL-57 · Regla del reloj de la nube.** `swiftdata-cloudkit.md` describe lo que hace el código: se integra sin guarda de
  deriva y `send` mide contra `max(hora de pared, serverReference)`.
- **YAL-128 · Gancho de fin de turno.** Crea `.claude/sessions` con ruta absoluta antes de escribir. Probado en un
  worktree temporal sin la carpeta: antes salía con error, ahora no.

Capturas: `~/Claude/entregas/Yala--pulido-chico-2-4-relanzado/evidencia/` (en la Mini).

## Decidido sin consultar

- **Cómo se nota que hay más chips**: se mueve el hueco entre chips, y solo cuando ninguno asoma cortado. Primero se
  juntan (hasta 4 pt); si no alcanza, se separan. Nombres, orden y forma de los chips no cambian.
- **La fila se coloca sin animación**: cambiar de chip ya llegaba sin animación, para que el título no parpadee.
- **El signo recortado** no estaba en la card; se arregló porque un «+» que se lee «−» cambia el sentido de la fila.
- **Fuera del toca**: `BalanceLiveAnchorEducationSheet.swift` (el mismo signo con ancho fijo) y fragmentos de
  `qa/coverage/`.
