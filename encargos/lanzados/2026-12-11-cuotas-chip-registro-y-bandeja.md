Yala
# Cuotas desde el registro: chip de cuotas junto a «Yo» en Nuevo registro y en la Bandeja
card: YAL-386
toca: Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/Views/Transactions/Components/RecordFormPieces.swift, Yala/App/Views/Inbox/InboxDraftEditSheet.swift, Yala/App/ViewModels/InboxDraftEditViewModel.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, Yala/App/Logic/Cuotas24/CompraEnCuotasService.swift, YalaTests/Cuotas24/ChipRegistro/, YalaUITests/Cuotas24/ChipRegistro/, tickets/backlog/2026-12-11-cuotas-desde-el-registro.md, tickets/done/2026-12-11-cuotas-chip-registro-y-bandeja.md, Yala/Resources/de.lproj/Cuotas24.strings, Yala/Resources/en-GB.lproj/Cuotas24.strings, Yala/Resources/en.lproj/Cuotas24.strings, Yala/Resources/es-419.lproj/Cuotas24.strings, Yala/Resources/es-AR.lproj/Cuotas24.strings, Yala/Resources/es-ES.lproj/Cuotas24.strings, Yala/Resources/es.lproj/Cuotas24.strings, Yala/Resources/fr.lproj/Cuotas24.strings, Yala/Resources/it.lproj/Cuotas24.strings, Yala/Resources/ja.lproj/Cuotas24.strings, Yala/Resources/nl.lproj/Cuotas24.strings, Yala/Resources/pl.lproj/Cuotas24.strings, Yala/Resources/pt-BR.lproj/Cuotas24.strings, Yala/Resources/pt-PT.lproj/Cuotas24.strings, Yala/Resources/pt.lproj/Cuotas24.strings, Yala/Resources/zh-Hans.lproj/Cuotas24.strings
cierre: cierra-sola
esfuerzo: high

## Qué decidió Jürgen (11-dic, sobre las maquetas https://claude.ai/artifact/1ouYeim6YrBjXRog2MPbFH)
Eligió 1A, 2A, 3B y 4A. Esta sesión construye **3B y 2A**; 1A y 4A van en otra sesión (no las rehagas; si al rebasar ya están en `origin/2.4`, intégralas sin pisarlas).
El detalle está en `tickets/backlog/2026-12-11-cuotas-desde-el-registro.md` y en `docs/propuestas/2026-12-11-cuotas-desde-el-registro/index.html`. Si el artifact y el ticket difieren, manda el artifact. El ticket trae 3A como recomendada: **Jürgen eligió 3B**.

### 3B · Chip de cuotas junto a «Yo» en Nuevo registro, que abre el formulario de cuotas ANTES de guardar
- Dónde: en la fila de «Yo» (`sharedButton`), a su derecha. Se ve solo con gasto, cuenta de tarjeta de crédito (`CompraEnCuotasService.esTarjeta`), sin grupo ni persona en «Yo» y sin «Mi parte». Débito, efectivo, ingreso y transferencia: no aparece.
- Toca y abre el formulario completo de cuotas (número, intereses/TEA, primera cuota) antes de guardar, reutilizando `CompraEnCuotasEditorView` en un modo previo al guardado (sin registro todavía). Al confirmar, el chip pasa a «6 cuotas» (relleno como «Yo» con algo elegido) y al guardar el gasto queda ya con esas cuotas.
- Cancelar el formulario deja el chip como estaba. Cambiar a una cuenta que no es de crédito con cuotas elegidas: el chip se va y vuelve a 1, con el aviso «Las cuotas solo van con tarjeta de crédito».
- Editar un registro guardado: el chip muestra sus cuotas y tocarlo abre «Editar cuotas».
- Revisa en el artifact qué dice la opción B; si deja algo abierto, elige lo recomendado y anótalo.

### 2A · El mismo chip en el editor de la Bandeja
- El chip en `InboxDraftEditSheet`, al lado de «Yo» (`groupChip`), con las mismas reglas. Para que sea coherente con 3B, abre el mismo formulario antes de aprobar y el borrador se aprueba ya con esas cuotas (decidido por Frank; anótalo en «Decidido sin consultar»).
- Deslizar para aprobar y aprobar en lote no preguntan: se pasa a cuotas después desde el detalle.

## Accesibilidad
- El chip lleva etiqueta «Cuotas», valor «6 cuotas» y pista «Elige en cuántas cuotas lo pagas»; toque de 44 pt.
- Con texto de accesibilidad, «Yo» y el chip quedan uno debajo del otro (`ViewThatFits`), nunca cortados.

## Cómo se sabe que está bien
- XCUITest: el chip aparece con la Visa y no con débito; elegir 6 en el formulario y guardar deja el registro con 6 cuotas; el editor de la Bandeja tiene el chip con una tarjeta de crédito.
- Unitarias de la lógica de cuándo se ve el chip y del guardado con cuotas, con su mutante en rojo.
- Revisor con el checklist del gate: toca dinero y el formulario de registro.
- Actualiza el ticket de backlog marcando 2A y 3B como hechos y deja la nota de cierre en `tickets/done/2026-12-11-cuotas-chip-registro-y-bandeja.md` enlazando YAL-386.

## Reglas
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». Lo menor y reversible lo decides tú; no inventes accesos, credenciales ni permisos.
- Compila una vez y corre solo los tests filtrados sin recompilar. Permiso para un segundo simulador (Yala Dev, `test@yala-app.pe`; no pidas ni busques su contraseña). No uses el iPhone 14 ni el iPhone personal de Jürgen.
- Si una ruta que necesitas no está en `toca:`, anótala en el cierre; no amplíes a carpetas enteras.
- Commits y PR sin firma de IA. No esperes el CI ni otros PR: sigue sobre `origin/2.4`, rebasa una sola vez antes de abrir el PR, déjalo en auto-merge y cierra apenas quede abierto. Si queda rojo, lo recoge el destrabe nocturno.
- Si pasas de 5 compactaciones, cierra con PR parcial y deja un encargo de continuación.
- Entregable visual: artifact de Claude con capturas antes/después (iPhone SE y Pro Max, claro y oscuro, texto normal y AX5), nunca Markdown ni PDF.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **2A abre el formulario antes de aprobar y aprueba con cuotas.** Lo dice el encargo; mismo modo previo que 3B.
2. **Editar un registro guardado también va por el modo previo**: las cuotas se aplican al guardar el formulario de
   registro, no al tocar «Listo». Así hay un solo «Guardar» y Cancelar no deja nada a medias.
3. **Primer pago:** un gasto nuevo factura desde el corte de la compra; uno ya guardado, también desde hoy. Un solo
   cálculo con el de 4A (`CompraEnCuotasLogic.primeraCuota`), vía `CompraEnCuotasService.primeraCuota`.
4. **Al guardar:** si las cuotas no cambiaron no se reescriben; si el registro deja de ser gasto de tarjeta (débito,
   ingreso, «Mi parte»), se quitan sus cuotas.
5. **«Quitar las cuotas»** en el formulario previo cuando ya hay cuotas elegidas: vuelve el chip a 1.
6. **Sin monto todavía**, el formulario previo deja confirmar; el resumen aparece cuando hay monto.
7. **Aspecto:** chip neutro con 1 cuota y relleno índigo con más; icono `creditcard.and.123`. Sin «Yo» visible (sin
   grupos ni personas), el chip va solo en la fila.
8. **Bandeja:** sin chip en borradores ya aprobados. Deslizar y aprobar en lote no preguntan (del ticket).
9. **Plurales sin `.stringsdict`:** dos claves planas («1 cuota» / «%d cuotas»); en polaco «Raty: %d».
10. **Lo elegido vive en el `@State` de la vista** (`NewRecordDraft` y el ViewModel están fuera del `toca:`): si la
    hoja se rehace o la app se cierra, el chip vuelve a 1.
