Yala
# Maquetas 2.4: cuentas, lista, formulario, análisis y presencia en el Panel (3 propuestas con variantes)
---
toca: docs/propuestas/cuentas-2-4/, tickets/backlog/2026-12-07-maquetas-cuentas-2-4.md, tickets/done/2026-12-07-maquetas-cuentas-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-l13-cuentas-analisis-y-presencia-zpfs
---

Pedido de Jürgen (7-dic, widget t2308s12690, 21:06 Lima): encolar las 8 sesiones de maquetas de los desarrollos grandes de 2.4. Esta es la sesión 8 de 8. **Es una sesión de diseño: no construye nada en la app.** No se toca código de Yala; solo documentos de propuesta, el ticket de implementación y las capturas del estado actual.

Cards del tablero que cubre (enlázalas al PR; ver «Cierre»):
- `tablero-lote-l13-cuentas-analisis-y-presencia-zpfs` (paraguas, lote L13)
- `tablero-redisenar-por-completo-el-analisis-de-ca-453k`
- `tablero-panel-ranking-de-comercios-y-reparto-del-rbgh`
- `tablero-las-cuentas-se-ven-poco-darles-mas-prese-6zy9`
- `tablero-lote-l12-cuentas-lista-y-formulario-0b85` (paraguas, lote L12; muévela a mano)
- `tablero-ajustes-cuentas-lista-clara-con-el-nombr-s9eo`
- `tablero-formulario-de-cuenta-vista-previa-en-viv-d97y`
- `tablero-cambiar-la-divisa-de-una-cuenta-con-much-6hkk`

## Qué hay que diseñar
Diseñar las cuentas en 2.4: (L13) el análisis de cada cuenta con las gráficas de los widgets del Panel, el ranking de comercios y el reparto del gasto por cuenta o tarjeta en el Panel, y más presencia de las cuentas en la app; (L12) la lista de Ajustes › Cuentas (nombre claro, tocar abre la cuenta, desarchivar en lote), el formulario con vista previa en vivo, color y saldo bien explicado, y el estado de «cambiar la divisa de una cuenta con mucho histórico» con progreso y forma de cancelar.

## Qué se entrega (entregable visual, no Markdown ni PDF)
Un artifact interactivo de Claude, usable en el iPhone de Jürgen y en el escritorio, con:
1. **El estado actual para comparar**, con capturas reales del simulador (Yala Dev, cuentas de staging) o del iPhone 14, incrustadas en el artifact para que funcione solo.
2. **Tres propuestas distintas** (A, B, C), cada una con **variantes** (por ejemplo A1, A2…). Todo se puede tocar: navegación entre pantallas, estados reales (vacío, con datos, error, sin Pro, claro y oscuro) y datos realistas de Perú en soles (S/), con nombres, comercios y montos creíbles. Ningún dato real de nadie.
3. **Cada pregunta abierta resuelta como variantes dentro de las propuestas**, para que Jürgen decida mirando y eligiendo, no leyendo:
   - **¿Cuánto espacio ocupan las cuentas en el Panel? ¿Siempre visibles o plegables?** Una propuesta por postura: sección propia siempre abierta, franja compacta que se desliza, y plegable con un control más claro que el «+» de hoy; con 2, 6 y 15 cuentas de ejemplo.
   - **¿Qué gráficas lleva el análisis de cada cuenta?** Variantes del análisis (las gráficas de los widgets del Panel, más cifras y ranking de comercios) con una cuenta de ahorro, una de crédito y una de efectivo.
   - **¿Cómo se ve la lista de Ajustes y cómo se desarchiva en lote?** Variantes de lista (nombre y saldo, agrupada por tipo, con buscador) y del modo selección para desarchivar varias.
   - **¿Cómo se ve el formulario y el aviso de cambio de divisa?** Variantes de vista previa en vivo y color, y de la pantalla de cambio de divisa con progreso, tiempo estimado y botón de cancelar.
4. **Selector de elección** guardado en la base del artifact (colección `decisiones`, un documento por tema, con `opcion` y `nota`), como en las maquetas anteriores (ver `docs/propuestas/deudas-directas-con-personas/NOTA.md`).
5. **Cierre del artifact**: por propuesta, resumen corto de pros, contras y complejidad de construirla (S/M/L, qué archivos o sistemas toca), y la **recomendación de la sesión** con su razón.
6. Un **ticket de implementación listo para encolar** con el diseño recomendado, criterios de aceptación y pruebas previstas, en `tickets/backlog/2026-12-07-maquetas-cuentas-2-4.md` (pasa a `tickets/done/` al cerrar el diseño). Cada ticket nuevo lleva su card en el tablero, enlazada.

La fuente del artifact vive en `docs/propuestas/cuentas-2-4/` (`index.html` y las capturas que use). Nada de Markdown como entregable: si hace falta una nota, va dentro del artifact.

## Material que ya existe (reutilízalo, no lo rehagas)
- Decisión de Jürgen (12-oct) en la card «Las cuentas se ven poco»: está de acuerdo con que las cuentas se vean siempre, pero le preocupa que ocupen demasiado y le quiten foco (hay apps que ni las muestran en el Home) y el «+» para expandirlas le parece poco intuitivo. Pidió varias propuestas visuales.
- Tickets: `tickets/backlog/accounts-need-more-visibility-in-the-ui.md`, `account-form-redesign.md`, `accounts-settings-list-redesign.md`, `account-currency-conversion-overlay-has-no-ceiling.md`.
- `~/Claude/entregas/Yala--editar-cuenta-doble-linea/`, `~/Claude/entregas/Yala--auditoria-ux-2-2-lote-1-nueva-propuesta-ui/`, `~/Claude/entregas/S35f-widgets-auditoria-rediseno/` (gráficas de widgets).
- Código para leer (no tocar): `Yala/App/Views/Accounts/AnalisisCuenta/`, `Yala/App/Views/Panel/Sections/`, `Yala/App/Views/Settings/AccountsSettingsListView.swift`, `Yala/App/Views/Accounts/AccountFormView.swift`.
Los caminos con `~/Claude/entregas` viven en la Mini. Si corres en la Max, léelos con `ssh mini cat <ruta>`.



## Cómo trabajar
- Base: la rama `2.4`. Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI. Commits y PR van sin firma de IA.
- Límite de simuladores: 2 en la Max, 1 en la Mini. Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, capturar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; cualquier dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Para capturar el estado actual basta mirar pantallas sin crear datos. El iPhone 18 Pro Max personal de Jürgen no se usa nunca. Si el iPhone 14 está ocupado, usa el simulador; no reintentes en bucle.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas. Las preguntas de diseño no son vitales: van al artifact como variantes y Jürgen elige al revisar.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. Nada de carpetas enteras fuera de `docs/propuestas/cuentas-2-4/`.

## Cierre
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con el link del artifact de las propuestas. Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada».
- Las cards de arriba pasan a «in qa» a nombre de Jürgen, con un comentario con el link del artifact: él decide al revisar, porque hace falta su elección. No las pases a done.
- Termina con /cerrar-total.

## Paso 0

Sesión nocturna (Mini); ninguna decisión vital. Lo de diseño va al artifact como variantes.

- **Base**: `origin/2.4` existe de nuevo (las sesiones hermanas de maquetas la usan); el worktree nace en ella y el PR va contra `2.4`.
- **Propuestas = posturas de las cuentas en el Panel** (A sección propia siempre abierta, B franja que se desliza, C plegable con un control claro), como pide el encargo. Cada propuesta lleva su versión del análisis, de la lista de Ajustes, del formulario y del cambio de divisa, con dos variantes. Mandos globales: número de cuentas (2, 6, 15), cuenta de ejemplo (ahorro, crédito, efectivo), estado (con datos, vacío, error, sin Pro) y tema.
- **Ranking de comercios y reparto por cuenta**: entran como widgets del Panel dentro de cada propuesta (es la misma superficie).
- **Capturas**: simulador en la Mini (Yala Dev, semilla de pruebas, sin cuenta ni datos en ningún servidor). El iPhone 14 no hace falta: basta mirar pantallas.
- **Ticket** en `tickets/backlog/` (no pasa a `done/` hasta que Jürgen elija, como las sesiones hermanas). Las cards ya existen: se enlazan las ocho, sin card nueva.
- **Material previo**: el diseño aprobado el 03-oct (lienzo «Cuentas del Panel — propuestas») no se puede abrir desde aquí (artifact de otra cuenta o borrado); se reconstruye desde lo que citan sus tickets (`accounts-settings-list-redesign`, `account-form-redesign`).
