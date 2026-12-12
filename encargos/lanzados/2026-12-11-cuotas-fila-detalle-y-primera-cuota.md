Yala
# Cuotas: la fila Cuotas en el detalle del gasto y una primera cuota que diga el corte y el día de pago
card: YAL-385
toca: Yala/App/Views/Records/TransactionDetailSheet.swift, Yala/App/Logic/TransactionDetailSheetLogic.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, Yala/App/Logic/Cuotas24/CompraEnCuotasLogic.swift, YalaTests/Cuotas24/PrimeraCuotaCorte/, YalaUITests/Cuotas24/FilaDetalle/, tickets/backlog/2026-12-11-cuotas-desde-el-registro.md, tickets/done/2026-12-11-cuotas-fila-detalle-y-primera-cuota.md, Yala/Resources/de.lproj/Cuotas24.strings, Yala/Resources/en-GB.lproj/Cuotas24.strings, Yala/Resources/en.lproj/Cuotas24.strings, Yala/Resources/es-419.lproj/Cuotas24.strings, Yala/Resources/es-AR.lproj/Cuotas24.strings, Yala/Resources/es-ES.lproj/Cuotas24.strings, Yala/Resources/es.lproj/Cuotas24.strings, Yala/Resources/fr.lproj/Cuotas24.strings, Yala/Resources/it.lproj/Cuotas24.strings, Yala/Resources/ja.lproj/Cuotas24.strings, Yala/Resources/nl.lproj/Cuotas24.strings, Yala/Resources/pl.lproj/Cuotas24.strings, Yala/Resources/pt-BR.lproj/Cuotas24.strings, Yala/Resources/pt-PT.lproj/Cuotas24.strings, Yala/Resources/pt.lproj/Cuotas24.strings, Yala/Resources/zh-Hans.lproj/Cuotas24.strings
cierre: cierra-sola
esfuerzo: high

## Qué decidió Jürgen (11-dic, sobre las maquetas https://claude.ai/artifact/1ouYeim6YrBjXRog2MPbFH)
Eligió 1A, 2A, 3B y 4A. Esta sesión construye **1A y 4A**; 2A y 3B van en otra sesión aparte (no las toques).
El detalle de cada opción está en `tickets/backlog/2026-12-11-cuotas-desde-el-registro.md` y en `docs/propuestas/2026-12-11-cuotas-desde-el-registro/index.html`. Si el artifact y el ticket difieren, manda el artifact.

### 1A · Fila «Cuotas» dentro de la tarjeta de detalles
- Fila Cuotas justo debajo de Cuenta, solo cuando hoy se ofrece (`offersInstallments`). Sin cuotas: «Cuotas · Pasar a cuotas ›». Con cuotas: «6 cuotas · Cuota 2 de 6 ›». Toca y abre el mismo `CompraEnCuotasEditorView` (`.convertir` / `.editar`).
- Se retira la tarjeta suelta de debajo (`installmentsCard`). Va por `AdaptiveRowStack`, como las demás filas.
- El XCUITest debe tocar la fila sin arrastrar la hoja (quitar la necesidad de `traerSobreElPie` para este caso).

### 4A · La primera cuota dice el corte y el día de pago
- El selector «Primera cuota» muestra la fecha del pago («5 feb 2027»), no solo el mes.
- Debajo, SIEMPRE (también con intereses): «Entra en tu corte del 10 ene · la pagas el 5 feb.» El pie de la TEA va aparte, en la fila de la TEA.
- Con meses de gracia: «Entra en tu corte del 10 ene · con 1 mes de gracia, la pagas el 5 mar.»
- Sin día de corte ni de pago: «Tu tarjeta no tiene fechas. Contamos un mes desde la compra: 11 ene.» y un botón «Poner las fechas de la tarjeta» que abre el formulario de la cuenta.
- Solo día de pago: «La pagas el 5 ene. Sin día de corte, contamos desde el día siguiente a la compra.»
- El corte sale del cálculo que ya existe (`CreditCardStatementLogic.cycle` / `nextCycle`); no hay regla nueva. Febrero para una compra del 11-dic con corte 10 y pago 5 es correcto: no cambies el cálculo.

## Cómo se sabe que está bien
- Unitarias de la frase del corte en los cuatro casos (con días, con gracia, solo pago, sin días) y su mutante en rojo.
- XCUITest: la fila Cuotas del detalle se toca sin desplazar la hoja y abre el editor.
- Textos en todos los idiomas de `Cuotas24.strings`.
- Actualiza el ticket de backlog marcando 1A y 4A como hechos (con la elección de Jürgen) y deja la nota de cierre en `tickets/done/2026-12-11-cuotas-fila-detalle-y-primera-cuota.md` enlazando YAL-385.

## Reglas
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». Lo menor y reversible lo decides tú; no inventes accesos, credenciales ni permisos.
- Compila una vez y corre solo los tests filtrados sin recompilar. Permiso para un segundo simulador (Yala Dev, `test@yala-app.pe`; no pidas ni busques su contraseña). No uses el iPhone 14 ni el iPhone personal de Jürgen.
- Si una ruta que necesitas no está en `toca:`, anótala en el cierre; no amplíes a carpetas enteras.
- Commits y PR sin firma de IA. No esperes el CI ni otros PR: sigue sobre `origin/2.4`, rebasa una sola vez antes de abrir el PR, déjalo en auto-merge y cierra apenas quede abierto. Si queda rojo, lo recoge el destrabe nocturno.
- Si pasas de 5 compactaciones, cierra con PR parcial y deja un encargo de continuación.
- Entregable visual: artifact de Claude con capturas antes/después (iPhone SE y Pro Max, claro y oscuro, texto normal y AX5), nunca Markdown ni PDF.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

Ficheros: `TransactionDetailSheet.swift` (fila Cuotas bajo Cuenta, fuera `installmentsCard`), `CompraEnCuotasLogic.swift`
(`primeraCuota` + `Frase`, mismo cálculo), `CompraEnCuotasEditorView.swift` (selector con fecha, frase siempre, TEA en su
fila, botón de fechas), `L10n+Cuotas24.swift` (**fuera del toca**: los accesores de las cadenas viven ahí), los 16
`Cuotas24.strings`, tests nuevos en `YalaTests/Cuotas24/PrimeraCuotaCorte/` y `YalaUITests/Cuotas24/FilaDetalle/`,
tickets.

1. **Casos de la frase: cinco, no cuatro.** El artifact (manda sobre el ticket) incluye en 4A «pasada a cuotas después»
   («La compra del 5 dic entró en tu corte del 10 dic, que ya cerró…»). Se construye.
2. **Gracia en tarjeta sin corte o sin fechas** (el artifact no lo dibuja): se añade una segunda frase «Con 1 mes de
   gracia, la pagas el …». Plural sin `.stringsdict`: gracia es 1…3, así que una clave para 1 y otra para 2–3 (vale
   también en polaco).
3. **Sin fechas o solo pago, pasado a cuotas después:** el cálculo de hoy cuenta desde hoy (`primerPagoAlPasarACuotas`).
   La frase lo dice («un mes desde hoy», «contamos desde mañana») en vez de mentir con «desde la compra». No se toca el
   cálculo.
4. **«6 cuotas» sin plural nuevo:** n ≥ 2 siempre en el editor; una clave `%d cuotas`. En polaco «Raty: %d» para no
   necesitar dos formas.
5. **Pie de la TEA «en la fila de la TEA»:** texto pequeño dentro de la sección, debajo del campo TEA. El pie de la
   sección pasa a ser siempre la frase del corte.
6. **«Poner las fechas de la tarjeta»:** abre `AccountFormView` con la tarjeta, en hoja; al volver, la frase se recalcula
   sola (lee la cuenta viva).
7. **Fila Cuotas:** mismos identificadores de accesibilidad que la tarjeta retirada (`transaction_detail_convert_installments`
   / `transaction_detail_installments`) para no romper los XCUITest existentes; se quita `traerSobreElPie` de ese caso.
8. **Capturas del antes:** las del simulador de hoy en `docs/propuestas/2026-12-11-cuotas-desde-el-registro/img/` (Yala
   Dev, base 2.4), no se recompila la base para repetirlas.
