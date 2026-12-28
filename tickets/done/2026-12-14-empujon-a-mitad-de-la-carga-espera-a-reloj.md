---
id: 2026-12-14-empujon-a-mitad-de-la-carga-espera-a-reloj
status: done
priority: low
area: "pruebas, panel"
created: 2026-12-14
updated: 2026-12-28
source: "lote «Pruebas viejas en rojo de 2.4» (card YAL-413), hallazgo de paso"
---

# La prueba del empujón a mitad de la carga todavía espera a reloj

`YalaTests/EficienciaFotoWidgetsArranque/EmpujonFinDeArranqueTests.swift`, prueba «Llegado a mitad de la carga por
tramos, el arranque hace UN cálculo» (`aMitadDeLaCarga`): tras cada carga espera 250 ms fijos, y tras el empujón 500 ms
fijos, antes de afirmar. Es el mismo patrón que tumbaba a ratos `panelCargado_elEmpujonNoRecalcula` (YAL-52), que el
lote del 14-dic pasó a esperar condiciones con tope.

Qué hacer: cambiar esas dos esperas por `EsperaConTope.hasta { … }` con la condición que de verdad se espera (el
proceso deja de guardar; el Panel asentado, `isSettled`), como ya hace el resto del fichero, y probarlo con el mutante
«el empujón recalcula» (`PanelViewModel.dataVersionDidChange` → `reloadAndRecalculate()`), que hoy la tumba.

No ha caído en ninguna corrida medida; es prevención.

## Resuelto (2026-12-28, lote YAL-789)

Las dos esperas fijas son ahora `EsperaConTope.hasta` con el Panel asentado. Con el mutante «el empujón recalcula», el caso
cae como antes.
