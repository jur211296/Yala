Yala
# Bandeja: chip «Avisos» entre Pendientes y Archivados con la lista compacta por día y la franja «Por vencer» en Pendientes (pieza 1 de 3)
card: YAL-431
toca: Yala/App/Logic/Avisos24/TipoAviso24.swift, Yala/App/Logic/Avisos24/AvisosGuardados24.swift, Yala/App/ViewModels/InboxViewModel.swift, Yala/App/Views/Inbox/InboxView.swift, Yala/App/Views/Inbox/Avisos24/Avisos24InboxSection.swift, Yala/App/Views/Inbox/Avisos24/Avisos24InboxObservers.swift, Yala/App/Views/Inbox/Avisos24/Avisos24Card.swift, Yala/App/Views/Inbox/Avisos24/Avisos24ChipLista.swift, Yala/Resources/es.lproj/Avisos24.strings, Yala/Resources/en.lproj/Avisos24.strings, YalaTests/Avisos24/ChipAvisos/, YalaUITests/Avisos24/Avisos24UITests.swift, tickets/backlog/2026-12-14-bandeja-chip-avisos.md, tickets/done/2026-12-14-bandeja-chip-avisos-construido.md, capturas/2026-12-14-bandeja-chip-avisos-construido/
esfuerzo: high
cierre: cierra-sola

## Contexto
Maquetas del chip Avisos (YAL-430, PR #1474, ya mergeado): `docs/propuestas/2026-12-14-bandeja-chip-avisos/index.html`, artifact https://claude.ai/artifact/Hf7f7LvEzkVZ74S9J1jBqA. El 14-dic a las 9:05 (Lima) Jürgen comentó en la card de maquetas: «lo recomendado está bien, lancemos». Eligió la **variante B**: lista compacta agrupada por día. Clasificación de las maquetas: 18 tipos van a Avisos, 5 que vencen se quedan en Pendientes (franja «Por vencer») y 5 nunca se guardan como aviso.

Lee entero `tickets/backlog/2026-12-14-bandeja-chip-avisos.md` (qué pasa hoy, qué se pide, la variante B, riesgos y casos) y la sección «Regla» del index.html. Lo que diga el artifact manda sobre el ticket.

Es la pieza 1 de 3. La pieza 3 (card YAL-433, depende de esta) traduce tus textos nuevos a los otros 14 idiomas. La pieza 2 (card YAL-432, otra sesión, no la hagas) pone su tipo a los tres avisos de grupo que piden algo (te toca pagar, quiere unirse, te aprobaron), que hoy llegan sin tipo y se guardan como actividad del grupo, en gris. Las dos se encolan juntas y no se esperan entre sí: aquí no toques `GroupNotificationService` ni `ClasificadorAvisos24`; lo que construyas para Avisos tiene que funcionar con cualquier tipo de `TipoAviso24`, incluidos esos tres.

## Qué se pide
1. **Chip Avisos** entre Pendientes y Archivados (`InboxFilter`), con el número de **no leídos** como Pendientes lleva el suyo. Los avisos de vencimiento no cuentan en ese número. Con «De tu IA» activo son cuatro chips: mide en iPhone SE y con Dynamic Type grande.
2. **Clasificación** en lógica pura: una propiedad nueva de `TipoAviso24` (p. ej. `vaEnPendientes`) que vale `true` para `venceHoy`, `vencido`, `venceProximo`, `resumenPagos` y `tarjeta`. Contrasta con la tabla de las maquetas los 28 tipos.
3. **Pendientes:** desaparece la sección «Avisos · N sin leer» de arriba; la lista de pendientes ya no se empuja. Solo si hay avisos de vencimiento, una franja corta «Por vencer» con esos avisos.
4. **Lista de Avisos (variante B):** filas de una línea y media agrupadas por «Hoy», «Ayer», «Esta semana» y «Antes», con icono del color de su nivel, título y hora relativa. No leído: punto índigo y título en negrita. Leído: título normal y texto secundario. Pasa a leído al tocarlo (abre su destino, como hoy) o al deslizar «Leído»; deslizar del todo lo descarta. Vacío: «Todo al día» con el texto de hoy.
5. **«Guardar los N listos»** solo en Pendientes y De tu IA, como hoy. En Avisos, su sitio lo ocupa «Marcar todo como leído» cuando hay no leídos. En Archivados, nada.
6. La hoja «Ver los N» (`Avisos24ListView`) sobra: quítala. Abrir la Bandeja desde la notificación de un aviso selecciona el chip que le toca (resuélvelo dentro del toca; si de verdad no se puede, deja un ticket con su card).
7. Textos nuevos solo en `es.lproj` y `en.lproj` de `Avisos24.strings`, con comentario de contexto para el traductor. Los otros 14 idiomas los hace la pieza 3: no los toques. Si una prueba de textos completos falla por eso, anótalo en el cierre y sigue.
8. Pruebas: lógica pura de la clasificación y del contador en `YalaTests/Avisos24/ChipAvisos/`; ajusta `Avisos24UITests` a la forma nueva (chip, lista, vacío, vencido en Pendientes).
9. Al terminar, el ticket de backlog se cierra con la nota en `tickets/done/2026-12-14-bandeja-chip-avisos-construido.md`.

## Qué NO hay que tocar
- El número de la pestaña y el badge del mini-hero: siguen contando solo borradores pendientes.
- Cómo se guardan los avisos (JSON del App Group, 30 días, 100 como mucho) ni su sincronización.
- `GroupNotificationService`, `ClasificadorAvisos24` y cualquier pantalla fuera de la Bandeja. Nada fuera del toca.

## Cómo se sabe que está bien
- El chip Avisos existe con su contador de no leídos, los vencimientos siguen en Pendientes (franja «Por vencer») y la sección «Avisos · N sin leer» ya no empuja la lista.
- Pruebas de lógica nuevas y `Avisos24UITests` en verde.
- Capturas antes y después (claro y oscuro, también iPhone SE con texto grande) en el artifact.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing` (simulador por su id y `-derivedDataPath` propio) y corre cada prueba filtrada con `test-without-building -only-testing:...` sobre esa compilación. Recompila solo cuando cambie el código. La suite completa de lo tocado va una sola vez antes del PR.
- Pipeline serial de la Mini: limpiar, compilar con -jobs 2 sin simulador encendido, encender, probar, apagar.
- Tienes permiso explícito para un segundo simulador o para el iPhone 14 de QA por DeviceMCP, solo con la configuración `Debug-Dev` (Yala Dev). Nunca instales una build `Debug` encima de la Yala de TestFlight en el iPhone 14 (comparten bundle id). Nunca uses el iPhone personal de Jürgen. Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Si el iPhone 14 está ocupado (candado), sigue con simulador.
- Al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.

## Reglas de la sesión
- Nadie contesta preguntas: elige lo recomendado.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge de otro PR.
- Entregable: artifact visual de Claude con el antes y el después (capturas claro y oscuro en la carpeta de capturas del toca), nunca Markdown ni PDF.
- Todo ticket nuevo lleva su card creada o enlazada en el tablero.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación.
- El cierre lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (modo semi, «nadie contesta preguntas: elige lo recomendado»): las recomendaciones se dan por
> buenas. Se discuten en el PR. El artifact de maquetas no tiene elección guardada (su base de datos está vacía): manda
> lo recomendado, variante B y la prueba de Pro en Avisos.

**D0 · Tamaño** → cabe en un PR: ~15 ficheros, todos del `toca:` salvo D2.
Por qué: el `toca:` ya está acotado a la Bandeja. Alternativa descartada: partir en lógica y vista (deja el chip a medias).

**D1 · Cómo entra el chip** → un caso nuevo `InboxFilter.avisos` entre `fromAI` y `archived` (el orden de `allCases` da
«Pendientes · De tu IA · Avisos · Archivados»), con `isPendingList` falso y sin borradores.
Por qué: los chips ya salen de `InboxFilter.allCases`; un estado aparte obligaría a apagar a mano cada `isPendingList`.
Alternativa descartada: un `@State` booleano paralelo (error fácil: «Guardar los N listos» saldría en Avisos).

**D2 · Una línea fuera del toca** → `InboxBulkActionsSheet.swift` gana `case .avisos: return []` en su `switch`.
Por qué: es la consecuencia mecánica de D1 (switch exhaustivo); la hoja de lote nunca se abre en Avisos (no hay
selección). Alternativa descartada: no tocar `InboxFilter` (D1).

**D3 · Qué va en «Por vencer»** → los avisos de vencimiento (`vaEnPendientes`) **sin leer**, el más nuevo arriba. Tocar
uno lo abre (como hoy) y lo deja leído, así que sale de la franja; deslizar lo descarta.
Por qué: saber si el pago ya se pagó pide leer los pagos planificados, fuera del toca; «sin leer» es lo que la persona
aún no atendió. Alternativa descartada: todos los de 30 días (la franja crecería con vencimientos ya pasados).

**D4 · «Marcar todo como leído»** → enlace en el sitio de «Guardar los N listos», solo en Avisos y con no leídos; marca
solo los avisos del chip (no los de «Por vencer»).
Por qué: el número del chip no cuenta los vencimientos; marcarlos leídos los sacaría de la franja sin atenderlos.

**D5 · Agrupar por día** → «Hoy», «Ayer», «Esta semana» (de 2 a 7 días atrás) y «Antes», con el calendario del
teléfono; lógica pura en `AvisosGuardados24Logica`.
Por qué: «Esta semana» como semana de calendario dejaría vacía la sección el lunes. Alternativa descartada: semana ISO.

**D6 · Notificación → chip** → `marcarLeidoPorDestino` apunta el chip que le toca al destino tocado si ese destino abre la
Bandeja (`inbox`, `inbox/…`): un borrador (`inbox/draft`, `inbox/mail`) o un vencimiento → Pendientes; otro aviso guardado
→ Avisos. La Bandeja lo consume al abrir y al llegar el aviso con ella abierta.
Por qué: se resuelve dentro del toca (`AvisosGuardados24.swift` + observadores) sin tocar `NotificationService`.

**D7 · La tarjeta de hoy** → `Avisos24Card` y la hoja «Ver los N» se borran; la franja y la lista usan la fila nueva.
Por qué: ya no tienen uso y la variante B pide una fila compacta.

**D8 · Textos nuevos** → solo `es` y `en` de `Avisos24.strings` («Por vencer», «Hoy», «Ayer», «Esta semana», «Antes»,
«Leído»), con comentario; los textos que ya no usa nada («Avisos · %d sin leer», «Ver los %d», «Listo», «Abrir») se
quedan en los 16 idiomas para que la pieza 3 no choque, y se anota.
