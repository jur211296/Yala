Yala
# Préstamo: terminar la pantalla propia con lo que debes y Terminar el préstamo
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

## CONTINUACIÓN: sigue sobre la rama ya empujada (léelo primero)
Esta sesión retoma una que se detuvo a mitad de camino (la cuenta de Claude de la Mini llegó a su límite semanal). No rehagas lo hecho.
- Rama ya empujada a origin: `encargo/2026-12-11-prestamo-pantalla-propia`, commit `67f150ce764b1ccc59c1118b454b9734eb9fcab5` (un commit WIP encima de `origin/2.4` en `148fa25d1e`). Es la misma card YAL-394 y el mismo encargo de arriba.
- Trabaja en un worktree de ESTA máquina (la Max) que parta de esa rama: `git fetch origin` y `git worktree add <ruta> -B encargo/2026-12-11-prestamo-pantalla-propia origin/encargo/2026-12-11-prestamo-pantalla-propia`. No crees una rama nueva ni empieces de cero. No abras otro PR para el mismo trabajo: el PR sale de esa rama. El commit WIP se hizo sin pasar /gate y sin compilar: no sabemos si compila, así que compila primero (una vez) y arregla lo que salga.
- Ya está hecho (sin compilar ni probar):
  - `Yala/App/Logic/PrestamoTerminar/PrestamoTerminarLogic.swift` (lógica pura del capital pendiente) y `PrestamoTerminarService.swift` (registra el gasto y termina/apaga el préstamo).
  - `Yala/App/Views/Planning/PrestamoPantalla/PrestamoPantallaView.swift`: cabecera «Debes» con barra de avance, tarjeta de próxima cuota, tres cifras, calendario corto con «Ver las N cuotas» y pie «Terminar el préstamo» con su alerta, más el estado «terminado».
  - `PrestamoCalendarioCompletoView.swift` (hoja con todas las cuotas; escrita al final, revísala).
  - `Yala/Utils/L10n+PrestamoPantalla.swift` y 24 claves nuevas «prestamoPantalla.*» en los 16 `Localizable.strings`. Verifica que estén en los 16 idiomas con la traducción de cada uno (no copias en inglés) y que no falte ninguna clave que las vistas usen.
  - La copia del encargo en `encargos/lanzados/2026-12-11-prestamo-pantalla-propia.md`.
- Falta:
  1. Integrar la pantalla nueva en `ScheduledPaymentDetailView.swift` (rama préstamo, reusando «Ya lo pagué / Saltar este mes» y «Pagar ahora»); hoy no se usa en ningún sitio.
  2. Compilar y arreglar errores (compila una vez con build-for-testing, simulador por id, `-derivedDataPath` propio).
  3. Pruebas en `YalaTests/PrestamoPantalla/` (saldo exacto: 10,000 / 18.5 % / 24 cuotas con 8 pagadas → capital = filas[7].saldo; servicio: gasto exacto, préstamo apagado y terminado, sin borradores pendientes, saldo de la cuenta) y `YalaUITests/PrestamoPantalla/` (abrir un préstamo enseña la pantalla nueva). Corre solo los tests filtrados sobre esa compilación.
  4. Capturas antes y después en el simulador con Yala Dev y el artifact visual de cierre.
  5. Nota de cierre `tickets/done/2026-12-11-prestamo-pantalla-propia.md` con «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección»; `docs/TICKETS.md`.
  6. /gate, revisión con la checklist de confiabilidad, rebase una vez, PR «Part of YAL-394» en auto-merge sin esperar CI ni otros PR, y /cerrar-total.
- Si no cabe todo, cierra con PR parcial de lo estable y deja el resto como encargo de continuación (más de 5 compactaciones).

## Paso 0 — decisiones (resueltas en semi, sin consultar)

- **¿Rama nueva o la empujada?** La empujada (`encargo/2026-12-11-prestamo-pantalla-propia`), rebasada sobre `origin/2.4`; el worktree de esta sesión se pasó a esa rama. Un solo PR.
- **¿Qué hace el contenedor y qué la pantalla?** `ScheduledPaymentDetailView` sigue siendo el contenedor (barra, editor, hojas, alertas) y, con datos de préstamo, pinta `PrestamoPantallaView` con las acciones de la próxima cuota y el historial de siempre.
- **¿Historial en la pantalla del préstamo?** Sí, entre el calendario y «Terminar», y solo desde la primera cuota (más fechas con pago enlazado).
- **¿«Pausar este pago» en un préstamo?** No: no está en la maqueta y «Terminar» lo sustituye.
- **¿Capturas del antes?** Las del 11-dic de la maqueta aprobada (el detalle no cambió desde entonces).
- **`docs/TICKETS.md`**: son las reglas; el índice se genera solo. Sin cambios.
