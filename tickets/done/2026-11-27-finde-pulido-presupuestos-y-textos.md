---
id: 2026-11-27-finde-pulido-presupuestos-y-textos
status: done
priority: medium
area: "panel, budgets, new-transaction, primeros-pasos"
created: 2026-11-27
updated: 2026-11-29
source: "decisión de Jürgen del 27-nov-2026 (t2026u): lotes del fin de semana para lanzar 2.3; punto 8 del 28-nov (t2056u)"
---

# Pulido 2.3: tarjeta de Presupuestos, saludo con texto grande, «≈ S/», cursor del monto y regla de SwiftUI

## Qué se pidió y qué quedó

1. **Tarjeta pequeña de Presupuestos del Panel** — borde superior cortado y «Elegir cuáles» al ras del fondo. Causa:
   la tarjeta medía 192 pt fijos y su contenido pedía ~30 más (dos huecos de más del `Spacer`); lo que sobraba se
   repartía arriba y abajo y el par del Panel lo recortaba (`.clipped()`). Ahora mide como mínimo 192 y crece si el
   contenido lo pide (`SmallCardMinHeightLayout`), y con el enlace los huecos van más justos. Con texto normal y dos
   filas de una línea queda del alto de su pareja.
2. **«Te pasaste por S/ 846....»** — era la fila de esa misma tarjeta del Panel (el widget de inicio no tiene tamaño
   pequeño y su cifra va con `.fixedSize()`). Ahora elige la forma que cabe midiendo el ancho
   (`BudgetSmallRemainingFit`): entera en una línea; si no, sin decimales; si tampoco, rótulo arriba y cifra entera
   abajo. VoiceOver lee siempre la cifra entera. Sin textos nuevos: no se tocaron los `.strings` del widget.
3. **Saludo del paso 1 con texto al máximo** — se topa en el mayor tamaño normal (`.dynamicTypeSize(...xxxLarge)`). En
   el iPhone SE (3.ª gen) a AX5 pasó de 393 pt (59 % de la pantalla) a menos de un cuarto, y el mazo empieza en la
   mitad de arriba. A tamaño normal no cambia.
4. **«≈ S/» junto al monto** — mirado con USD, EUR y CHF («Fr.»), normal y grande: va en la línea de base del monto y,
   con texto grande, baja debajo. Se deja como está, con capturas.
5. **Regla de SwiftUI** — en `.claude/rules/swiftui-ds.md` (Gotchas de vistas): un modificador que se pone o se quita
   según un estado rehace la vista y borra lo escrito; modificador fijo con valor condicional o `if` fuera del
   contenedor. En los ficheros del encargo no apareció ningún caso así.
6. **Cursor del monto al llegar a miles** — teclear 1, 0, 4, 9, 5, 0, 0 daba «1,045,009». `AmountInputHelper
   .caretOffset(afterReformatting:…)` cuenta lo que queda detrás del cursor sin separadores de miles y lo deja con lo
   mismo detrás tras reformatear; `NewTransactionView` lo aplica a la selección del campo.

## Pruebas

- Unitarias: `YalaTests/Finde23PulidoPresupuestosYTextos/` (cursor: teclear, borrar, decimales, en medio, otro
  separador; forma del «Te pasaste por»).
- XCUITest: `YalaUITests/Finde23PulidoPresupuestosYTextos/Finde23PulidoUITests` (cursor en PEN y USD, tarjeta normal y
  grande, saludo normal y AX5, «≈» en USD/EUR/CHF). Rojos en la base por el motivo esperado (cursor «1,045,009»; saludo
  393 pt; tarjeta sin su identificador) y verdes con el cambio.

## Fuera

- El mismo patrón del cursor en los demás campos de monto con separadores de miles (transferencias y su destino,
  Bandeja, favoritos y su asistente, Grupos, liquidaciones, presupuestos, pagos planificados, edición en bloque, la
  calculadora de partes): fuera del `toca:`.
- Con texto grande, la tarjeta de Presupuestos crece y su pareja (Pagos planificados) se queda en 192 pt: la fila del
  par no iguala altos (`PanelThematicSection`, fuera del `toca:`).
