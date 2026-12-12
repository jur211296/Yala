Yala
# Maquetas: el préstamo del banco como un pago recurrente más, con su formulario y su pantalla
card: YAL-390
toca: docs/propuestas/2026-12-11-prestamo-como-recurrente/, tickets/backlog/2026-12-11-prestamo-como-recurrente.md, tickets/done/2026-12-11-maquetas-prestamo-como-recurrente.md
cierre: cierra-sola
esfuerzo: high

## Qué pidió Jürgen (11-dic, con captura de Planificación › Planificados en la build 1 de 2.4)
Hoy en Planificados hay una sección «Préstamos» con «Agregar préstamo» arriba, separada de Recurrentes / Suscripciones / Todos. Sus palabras, resumidas:
1. No le gusta el préstamo separado arriba: debería ser un gasto recurrente más.
2. El formulario debería cambiar si elige préstamo. Duda entre el control segmentado de Gasto/Ingreso (le parece poco llamativo) y una casilla «Préstamo» que cambie el formulario al de préstamo, con la fecha en que se paga cada cuota «y todo eso».
3. Al entrar a ver un préstamo, una pantalla «medio especial», no tan parecida a la de recurrentes.

## Qué entregar
- Leer primero el estado real en `origin/2.4`: `Yala/App/Views/Planning/Cuotas24/PrestamosBancoSection.swift`, `PrestamoBancoEditorView.swift`, `Yala/App/Logic/Cuotas24/PrestamoBancoLogic.swift`, el asistente de nuevo pago planificado (`Yala/App/Views/Planning/AsistentePagoPlanificado/`), `ScheduledPaymentDetailView.swift` y la vista de Planificados. Ojo: los préstamos con personas (Compartido) son otra cosa; no los mezcles, pero di si alguna opción los afecta. Captura el estado actual en el simulador (Yala Dev, `test@yala-app.pe`; no pidas ni busques su contraseña).
- Para cada punto, de 2 a 3 opciones con maqueta, pros, contras y la recomendada marcada, en lenguaje de usuario:
  1) dónde vive el préstamo dentro de Planificados (en Recurrentes, en Todos, con distintivo, filtros, qué pasa con la sección de arriba y con los préstamos ya creados);
  2) cómo se marca como préstamo en el formulario (casilla, segmento, chip u otra) y qué campos aparecen: monto, cuotas, TEA, fecha de cada cuota, cuenta, primera cuota, desembolso;
  3) la pantalla de detalle del préstamo (avance, cuotas pagadas y por pagar, próxima cuota, intereses, adelantar o terminar), distinta de la de un recurrente.
- Cubre también: préstamo en otra moneda, préstamo ya empezado (cuotas pagadas antes), editar después, Panel y flujo de caja, y Dynamic Type/VoiceOver.
- Artifact visual de Claude con «hoy vs propuesta» (nunca Markdown ni PDF como entregable), guardado en `docs/propuestas/2026-12-11-prestamo-como-recurrente/`.
- Ticket de implementación en `tickets/backlog/2026-12-11-prestamo-como-recurrente.md` con las opciones recomendadas por defecto, dejando claro que Jürgen elige. La nota de cierre en done va con nombre distinto: `tickets/done/2026-12-11-maquetas-prestamo-como-recurrente.md`. Enlaza la card YAL-390 en ambos.
- No cambiar código de la app. Permiso para un segundo simulador; no uses el iPhone 14 ni el iPhone personal de Jürgen.

## Reglas
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». El diseño final lo decide Jürgen: deja las opciones, no inventes la elección.
- Commits y PR sin firma de IA. Al abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR (rebasa una vez antes de abrirlo).
- Si pasas de 5 compactaciones, cierra con PR parcial y encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

- **Entregable:** artifact HTML en `docs/propuestas/2026-12-11-prestamo-como-recurrente/` con el molde de la propuesta
  hermana de cuotas (mismo estilo, bloque «Elegir» que guarda en la base del artifact). Publicado desde ficheros, con
  las capturas en `img/`.
- **Capturas de hoy:** conductor XCUITest temporal (semilla `tarjeta-limite`, crea el préstamo como el test de
  `Cuotas24UITests`), en el iPhone 17 Pro de la máquina; no se commitea. Ni iPhone 14 ni el personal.
- **Opciones:** tres por punto. Recomendadas: 1A (fila con etiqueta y avance, sin sección arriba), 2A (tarjeta
  «Préstamo del banco» en el asistente + fila «Es un préstamo» en el formulario), 3A (pantalla con «Debes», próxima
  cuota y «Terminar el préstamo»).
- **Nombre:** «Préstamo del banco» en la tarjeta para no chocar con el chip «Préstamo» de Compartido.
- **Fuera:** prepago parcial de capital; ventas en cuotas (mismo patrón arriba, se anota en «Encontrado»).
- **Sin código de la app:** sin cambios en `Yala/`, así que el diff cae en docs/tickets y el gate salta a la validación
  del índice.
