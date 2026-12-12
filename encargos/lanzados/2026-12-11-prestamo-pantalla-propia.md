Yala
# Préstamo: pantalla propia con lo que debes y Terminar el préstamo
card: YAL-394
toca: Yala/App/Views/Planning/ScheduledPaymentDetailView.swift, Yala/App/Views/Planning/PrestamoPantalla/, Yala/App/Logic/PrestamoTerminar/, YalaTests/PrestamoPantalla/, YalaUITests/PrestamoPantalla/, tickets/done/2026-12-11-prestamo-pantalla-propia.md, Yala/Utils/L10n+PrestamoPantalla.swift, Yala/Resources/*.lproj/Localizable.strings
cierre: cierra-sola
esfuerzo: high

## Qué hacer (punto 3 del ticket, opción A)
- Abrir un préstamo enseña una pantalla propia (vistas nuevas en `Yala/App/Views/Planning/PrestamoPantalla/`), no el detalle de recurrente: cabecera con «Debes» en grande y barra de avance («8 de 24 cuotas pagadas · Terminas en abr 2028»), tarjeta de la próxima cuota con «Ya lo pagué / Saltar este mes» y «Pagar ahora», tres cifras (pagado, interés que falta, TEA), calendario con las pagadas en gris y «Ver las N cuotas», y al pie «Terminar el préstamo».
- «Terminar el préstamo»: lógica nueva en `Yala/App/Logic/PrestamoTerminar/` que registra un gasto por el capital pendiente, marca el préstamo terminado y lo apaga, con prueba del saldo exacto.
- Si necesitas algo de `PrestamoBancoLogic`, léelo sin modificarlo (lo toca otra pieza); lo nuevo va en tu carpeta.
- Nota de cierre: `tickets/done/2026-12-11-prestamo-pantalla-propia.md`.

## Contexto común
- Ticket con todo el detalle: `tickets/backlog/2026-12-11-prestamo-como-recurrente.md`. Maquetas aprobadas: `docs/propuestas/2026-12-11-prestamo-como-recurrente/index.html` (artifact https://claude.ai/artifact/GTgKNZA9Wdjk1EXHpGGhMB). Jürgen aprobó el 11-dic las opciones recomendadas (1A, 2A, 3A) y agregó: «más cariño de UI al formulario, que el asistente se adapte según si es préstamo para hacer las preguntas correctas, que tenga logo del banco si es posible (precargado de todo el mundo) o permita subir logo».
- El trabajo va en 4 piezas: fila en la lista, asistente y formulario, pantalla propia, y logo del banco. Esta es una de ellas: no hagas las otras. Si alguna pieza anterior ya está en `origin/2.4`, constrúyete encima; si no, no la esperes.
- No toques el backlog del ticket (lo cierra la pieza del logo). Deja tu nota de cierre en done con el nombre indicado abajo y enlaza tu card.
- Préstamos con personas (Compartido), ventas en cuotas y pagar una parte del capital quedan fuera.
- Si algo de diseño no está en las maquetas, decide lo más cuidado y coherente con el resto de Yala, y muéstralo en el artifact del cierre.

## Reglas
- Textos nuevos en `Yala/Utils/L10n+PrestamoPantalla.swift` (como los otros L10n+ por lote, sin tocar `L10n.swift`) y sus claves en los Localizable.strings de todos los idiomas.- Base `origin/2.4`. Compila una vez y corre solo los tests filtrados de lo tuyo sin recompilar; lo pesado de pruebas va en la Max si estás ahí.
- Simulador con Yala Dev (`test@yala-app.pe`; no pidas ni busques su contraseña). Permiso para un segundo simulador. No uses el iPhone 14 ni el iPhone personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Revisión con la checklist de confiabilidad (cálculos financieros y formulario de pagos). Accesibilidad: VoiceOver y texto grande según el ticket.
- Commits y PR sin firma de IA. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR.
- Entregable visual: artifact de Claude con capturas antes y después (nunca Markdown ni PDF como entregable).
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Dónde vive la pantalla.** `ScheduledPaymentDetailView` sigue siendo el contenedor (barra, hojas, «Ya lo pagué», «Saltar», «Pagar ahora», editor). Si el pago es un préstamo, su scroll pinta `PrestamoPantallaView` (carpeta nueva `PrestamoPantalla/`) en vez de la ficha de recurrente. Así las acciones son las de hoy, no una copia.
2. **Ficheros.** Nuevos: `Yala/App/Logic/PrestamoTerminar/PrestamoTerminarLogic.swift` (puro) y `PrestamoTerminarService.swift`; `Yala/App/Views/Planning/PrestamoPantalla/` (pantalla, calendario completo); `Yala/Utils/L10n+PrestamoPantalla.swift`; tests en `YalaTests/PrestamoPantalla/` y `YalaUITests/PrestamoPantalla/`. Tocados: `ScheduledPaymentDetailView.swift` (rama préstamo), `Localizable.strings` ×16, `qa/coverage/<área>.json`, nota en `tickets/done/`. `PrestamoBancoLogic` se lee y no se toca.
3. **Terminar = pagar hoy el capital pendiente.** Gasto por `avance.debes` (el «Debes» de la pantalla), con la cuenta y la categoría del préstamo, fecha de hoy, por el camino de la Bandeja (`DraftService.approveDraft`). El interés de las cuotas que faltan no se paga: se dice «te ahorras».
4. **Cómo queda «terminado».** Como al pagar la última cuota: `nextDueDate` = fecha que seguiría a la última, `isActive = false`. Sin campo nuevo, sin cambio de schema ni CloudKit. El editor no lo reactiva (conserva fecha y estado si el calendario no cambia).
5. **Borradores pendientes del préstamo.** Se retiran tras terminar: sus cuotas ya están cubiertas.
6. **Confirmación.** `.alert` con el monto y «te ahorras X de interés» (mueve dinero: pregunta). Sin «Deshacer» (el registro se puede borrar desde Registros).
7. **Pantalla terminada.** Cabecera «Préstamo terminado», cifras Monto · Cuotas · TEA, calendario en gris, sin tarjeta de próxima cuota ni «Terminar».
8. **Pausado.** La tarjeta enseña «Reanudar» (la acción de hoy). «Terminar» sigue disponible.
9. **Calendario.** En la pantalla, una ventana de 4 filas (2 pagadas, la próxima y la siguiente); «Ver las N cuotas» abre una hoja con todas, capital e interés.
10. **Logo de la maqueta.** Es otra pieza (logo): no se pinta aquí; el nombre va en el título.
11. **Decisiones de Jürgen pendientes (cuotas en la tarjeta 21:06, saldo inicial con cuotas e intereses 22:28):** no aplican a esta pieza; se dice en el cierre y no se borran.
