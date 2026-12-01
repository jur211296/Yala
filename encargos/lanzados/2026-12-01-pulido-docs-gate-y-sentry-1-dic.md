# Pulido chico: regla del teclado del simulador, comentario de gastos de ejemplo, mes del gráfico en inglés, gate que cuenta los rojos de interfaz y Sentry desde un worktree
---
toca: .claude/rules/testing.md,Yala/Seed/DevSeedDrafts.swift,scripts/sentry-subir-dsym.sh,YalaTests/PulidoDocsGateYSentry/,tickets/backlog/2026-12-01-pulido-docs-gate-y-sentry.md,tickets/done/2026-12-01-pulido-docs-gate-y-sentry.md
esfuerzo: medium
cierre: cierra-sola
---

Pedido de Jürgen (1-dic, 9:53): «encola el pulido chico». Base `2.3` (la rama 2.4 aún no existe). Es un lote de cinco arreglos pequeños, un solo PR y un solo cierre.

## Los cinco arreglos
1. La regla sobre el teclado del simulador en `.claude/rules/testing.md` está desactualizada: compárala con cómo funcionan hoy las pruebas de interfaz con teclado (mira las pruebas recientes y el aprendizaje técnico correspondiente) y corrígela.
2. Un comentario desfasado de los gastos de ejemplo (`DevSeedDrafts.swift`): el código ya muestra los textos en el idioma de la app; corrige solo el comentario.
3. El mes del gráfico en inglés sale «oct 2024» en minúscula: ponlo con mayúscula («Oct 2024») sin cambiar los otros idiomas. Busca el formateador del gráfico; añade un test mínimo en la carpeta nueva de `toca:`.
4. El chequeo local de interfaz de lo tocado (el gate que elige las pruebas con un script, PR #1028) sella en verde y no cuenta los rojos que arregló durante la corrida, así que esos rojos no quedan registrados. Haz que los cuente y los deje en el sello. El script vive en el repo o en `~/.claude/scripts`; si es del repo y no está en `toca:`, edita solo ese archivo y anótalo en el cierre. Si es de `~/.claude/scripts` (fuera del repo), no lo cambies: deja la propuesta exacta en el cierre.
5. Asociar los commits a la versión (release) de Sentry falla cuando se hace desde un worktree aparte: arréglalo en `scripts/sentry-subir-dsym.sh` o en el paso que corresponda, y pruébalo desde un worktree.

## Reglas
- Cada arreglo con su card: enlaza o crea la card de todo ticket nuevo y pásala a done con evidencia. Si algo ya está arreglado en 2.3, demuéstralo y no lo dupliques.
- Pruébate solo al máximo con simulador (uno solo en la Mini; en la Max hasta dos, o el iPhone 14 de DeviceMCP), tests y capturas, criterio de /barrido-qa. Si el cambio del punto 3 se ve, guarda `capturas/antes.png` y `capturas/despues.png` en el worktree y lista las rutas en el cierre.
- Nada fuera de `toca:` salvo lo dicho en el punto 4. No toques los `.ckdb`. Sin firma de IA en commits ni PR.
- Informe de cierre como artifact visual de Claude, con una tabla compacta (arreglo, qué se hizo, evidencia).
- PR contra `2.3` en auto-merge; espera como máximo ~5 min. Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar». Español neutro latinoamericano. Apaga y borra los simuladores que usaste.

## Paso 0 — decisiones (semi, Frank, 1-dic)

Medido antes de decidir:

- **Sentry (5).** No es el worktree: el repo de la Mini es un clon parcial sin árboles (`partialclonefilter=tree:0`).
  git los baja a demanda; la librería de git de sentry-cli no. `set-commits --local` falla igual en el árbol principal
  de la Mini y funciona en un worktree de la Max (clon completo). Probado a mano: traer antes los objetos que faltan
  (la orden de fetch que usa git por dentro) y sentry-cli asocia. ⇒ el script lo hace solo si el repo es clon parcial.
  Pruebas con una release desechable `com.jurgenschmidt.yala@0.0.0+prueba-worktree-1dic`, que se borra al terminar.
- **Teclado (1).** La regla de `testing.md` manda cerrar el teclado «con un arrastre hacia abajo y
  `app.keyboards.count == 0`» y cita `BalanceCalculatorReopenUITests`. Ninguna prueba de hoy arrastra para cerrarlo
  (Nuevo registro ya es una hoja, donde ese arrastre pregunta «¿Descartar?»), la prueba citada ya no existe, y las
  pruebas recientes tocan un texto que no es control tras `waitForSettledLayout` y esperan
  `keyboards.firstMatch.waitForNonExistence`. ⇒ se reescribe ese párrafo con el molde actual.
- **Comentario (2).** En `2.3` las notas aún son fijas y el comentario es cierto; queda desfasado con el PR abierto
  «Gastos de ejemplo de la IA en el idioma de la app», que toca las líneas de al lado. ⇒ se corrige cuando ese PR
  entre (rebase), para no chocar. Si no entra antes del cierre, se decide entonces.
- **Mes en inglés (3).** El formateador es el globo de la gráfica de Tendencias por meses (`TrendChartView`), fuera
  del `toca:`. Consultado al bot con la opción mínima (solo esa función). Regla: minúscula salvo en inglés.
- **Rojos en el sello (4).** El sello lo escribe `qa/scripts/verificado-en-commit.sh` (repo). Consultado al bot si
  entran también su banco y la línea del paso 6 de `gate.md`.
- Card por arreglo: la de Sentry ya existe; las demás se crean y pasan a done con evidencia. Ticket único del lote en
  `tickets/done/2026-12-01-pulido-docs-gate-y-sentry.md`.
