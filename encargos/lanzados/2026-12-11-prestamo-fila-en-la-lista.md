Yala
# Préstamo: una sola fila en Planificados, con etiqueta y avance
card: YAL-392
toca: Yala/App/Views/Planning/ScheduledPaymentsView.swift, Yala/App/Views/Planning/ScheduledPaymentRowView.swift, Yala/App/Views/Planning/Cuotas24/PrestamosBancoSection.swift, Yala/App/ViewModels/ScheduledPaymentsViewModel.swift, Yala/App/Logic/PrestamoFila/, YalaTests/PrestamoFila/, YalaUITests/Cuotas24/Cuotas24UITests.swift, tickets/done/2026-12-11-prestamo-fila-en-la-lista.md, Yala/Utils/L10n+PrestamoFila.swift, Yala/Resources/*.lproj/Localizable.strings
cierre: cierra-sola
esfuerzo: high

## Qué hacer (punto 1 del ticket, opción A)
- Quitar la sección «Préstamos» de arriba de Planificados (y «Agregar préstamo» ahí; la creación pasa al asistente en otra pieza, mientras tanto que no quede sin camino: si el asistente todavía no tiene préstamo en `origin/2.4`, deja un acceso temporal discreto y anótalo).
- El préstamo sale una sola vez, en Todos y Recurrentes, por fecha, con etiqueta «Préstamo», «15 ene · Cuota 9 de 24 · Debes S/ …» y barra fina de avance. Si la lógica del texto crece, va en `Yala/App/Logic/PrestamoFila/` con tests en `YalaTests/PrestamoFila/`.
- Los préstamos ya creados no se migran.
- Reescribir `Cuotas24UITests.test_planificados_prestamoArribaDeLaLista_conSuAvance` para el nuevo comportamiento.
- Nota de cierre: `tickets/done/2026-12-11-prestamo-fila-en-la-lista.md`.

## Contexto común
- Ticket con todo el detalle: `tickets/backlog/2026-12-11-prestamo-como-recurrente.md`. Maquetas aprobadas: `docs/propuestas/2026-12-11-prestamo-como-recurrente/index.html` (artifact https://claude.ai/artifact/GTgKNZA9Wdjk1EXHpGGhMB). Jürgen aprobó el 11-dic las opciones recomendadas (1A, 2A, 3A) y agregó: «más cariño de UI al formulario, que el asistente se adapte según si es préstamo para hacer las preguntas correctas, que tenga logo del banco si es posible (precargado de todo el mundo) o permita subir logo».
- El trabajo va en 4 piezas: fila en la lista, asistente y formulario, pantalla propia, y logo del banco. Esta es una de ellas: no hagas las otras. Si alguna pieza anterior ya está en `origin/2.4`, constrúyete encima; si no, no la esperes.
- No toques el backlog del ticket (lo cierra la pieza del logo). Deja tu nota de cierre en done con el nombre indicado abajo y enlaza tu card.
- Préstamos con personas (Compartido), ventas en cuotas y pagar una parte del capital quedan fuera.
- Si algo de diseño no está en las maquetas, decide lo más cuidado y coherente con el resto de Yala, y muéstralo en el artifact del cierre.

## Reglas
- Textos nuevos en `Yala/Utils/L10n+PrestamoFila.swift` (como los otros L10n+ por lote, sin tocar `L10n.swift`) y sus claves en los Localizable.strings de todos los idiomas.- Base `origin/2.4`. Compila una vez y corre solo los tests filtrados de lo tuyo sin recompilar; lo pesado de pruebas va en la Max si estás ahí.
- Simulador con Yala Dev (`test@yala-app.pe`; no pidas ni busques su contraseña). Permiso para un segundo simulador. No uses el iPhone 14 ni el iPhone personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Revisión con la checklist de confiabilidad (cálculos financieros y formulario de pagos). Accesibilidad: VoiceOver y texto grande según el ticket.
- Commits y PR sin firma de IA. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR.
- Entregable visual: artifact de Claude con capturas antes y después (nunca Markdown ni PDF como entregable).
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

1. **Base:** `origin/2.4` al día (9c4c44b46). El asistente no tiene préstamo en la base (grep de `AsistentePagoPlanificado`: cero) ⇒ hace falta el acceso temporal.
2. **Acceso temporal para crear un préstamo:** un enlace discreto «Agregar préstamo» al pie de Planificados, junto a «Pagos que se repiten», solo en Todos y Recurrentes; abre el formulario de hoy (`PrestamoBancoEditorView`). Reusa el texto y el id `prestamo_add_button`. Se retira cuando la pieza del asistente entre.
3. **Qué dice la fila:** nombre + etiqueta «Préstamo» (a su lado; con texto de accesibilidad, debajo); la línea de estado de siempre (píldora + «15 ene»), porque «Vencido» o «Pagado» importan igual en un préstamo; debajo «Cuota 9 de 24 · Debes S/ …» y la barra fina. Las maquetas juntan fecha y cuota en una línea, pero con la píldora no cabe en un iPhone: se parte en dos.
4. **Qué cuota y qué «Debes»:** la cuota es la de la fecha de la fila; «Debes» y la barra, los de hoy (`nextDueDate`), como la pantalla del préstamo. Lógica en `Yala/App/Logic/PrestamoFila/` con pruebas.
5. **Textos:** solo una clave nueva (`prestamofila.badge`) en `Localizable.strings` de los 16 idiomas; «Cuota k de n», «Debes …» y «Terminado» se reusan de Cuotas 2.4.
6. **`PrestamosBancoSection`:** se borra la vista de la lista; `PrestamoBancoDetailSection` (mismo fichero) queda para el detalle.
7. **Sin migración:** los préstamos ya creados son recurrentes con `loan*`; solo cambia dónde se pintan.
8. **Antes:** las capturas de hoy de las maquetas (simulador, build de 2.4 del 11-dic) sirven como «antes»; no se recompila la base para repetirlas.
