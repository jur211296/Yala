Yala
# Maquetas 2.4: presupuestos y avisos con IA (3 propuestas con variantes)
---
toca: docs/propuestas/presupuestos-ia-2-4/, tickets/backlog/2026-12-07-maquetas-presupuestos-ia-2-4.md, tickets/done/2026-12-07-maquetas-presupuestos-ia-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-p12-presupuestos-y-avisos-con-ia-a1vw
---

Pedido de Jürgen (7-dic, widget t2308s12690, 21:06 Lima): encolar las 8 sesiones de maquetas de los desarrollos grandes de 2.4. Esta es la sesión 6 de 8. **Es una sesión de diseño: no construye nada en la app.** No se toca código de Yala; solo documentos de propuesta, el ticket de implementación y las capturas del estado actual.

Cards del tablero que cubre (enlázalas al PR; ver «Cierre»):
- `tablero-lote-p12-presupuestos-y-avisos-con-ia-a1vw` (paraguas, lote P12)
- `tablero-prediccion-del-gasto-del-mes-en-curso-de-c5dg`
- `tablero-presupuesto-que-se-adapta-a-tus-ingresos-ro56`
- `tablero-presupuestos-recomendados-con-ia-utmy`
- `tablero-notificaciones-inteligentes-con-ia-rfmz`

## Qué hay que diseñar
Diseñar: la predicción del gasto del mes dentro de cada línea del Flujo de caja; el presupuesto que se adapta a lo que ganas o gastas; los presupuestos recomendados con IA; y los avisos inteligentes con IA que llegan cuando de verdad importan.

## Qué se entrega (entregable visual, no Markdown ni PDF)
Un artifact interactivo de Claude, usable en el iPhone de Jürgen y en el escritorio, con:
1. **El estado actual para comparar**, con capturas reales del simulador (Yala Dev, cuentas de staging) o del iPhone 14, incrustadas en el artifact para que funcione solo.
2. **Tres propuestas distintas** (A, B, C), cada una con **variantes** (por ejemplo A1, A2…). Todo se puede tocar: navegación entre pantallas, estados reales (vacío, con datos, error, sin Pro, claro y oscuro) y datos realistas de Perú en soles (S/), con nombres, comercios y montos creíbles. Ningún dato real de nadie.
3. **Cada pregunta abierta resuelta como variantes dentro de las propuestas**, para que Jürgen decida mirando y eligiendo, no leyendo:
   - **¿Cuánto decide la IA sola y cuánto solo sugiere?** Una propuesta por nivel: solo sugiere (el usuario acepta), sugiere y aplica con «deshacer», y ajusta sola avisando. Muestra el mismo presupuesto de ejemplo en cada una.
   - **¿Se muestra la predicción con poco historial?** Variantes: con 1 mes de datos (rango amplio y aviso de poca certeza), con 3 meses y con 12; y la versión sin predicción cuando faltan datos.
   - **¿Qué parte es Pro?** Variantes de qué es gratis (cálculo sin IA) y qué es Pro (recomendaciones con IA), con el estado sin Pro de cada pantalla.
   - **¿Cómo se ven los avisos inteligentes?** Variantes de aviso (a punto de pasarte, ritmo alto, buena racha) en tono consejero, no alarmista, con las mismas tarjetas de avisos de la sesión 1.
4. **Selector de elección** guardado en la base del artifact (colección `decisiones`, un documento por tema, con `opcion` y `nota`), como en las maquetas anteriores (ver `docs/propuestas/deudas-directas-con-personas/NOTA.md`).
5. **Cierre del artifact**: por propuesta, resumen corto de pros, contras y complejidad de construirla (S/M/L, qué archivos o sistemas toca), y la **recomendación de la sesión** con su razón.
6. Un **ticket de implementación listo para encolar** con el diseño recomendado, criterios de aceptación y pruebas previstas, en `tickets/backlog/2026-12-07-maquetas-presupuestos-ia-2-4.md` (pasa a `tickets/done/` al cerrar el diseño). Cada ticket nuevo lleva su card en el tablero, enlazada.

La fuente del artifact vive en `docs/propuestas/presupuestos-ia-2-4/` (`index.html` y las capturas que use). Nada de Markdown como entregable: si hace falta una nota, va dentro del artifact.

## Material que ya existe (reutilízalo, no lo rehagas)
- `~/Claude/entregas/2026-11-20-salud-financiera-tres-secciones-consejero-maquetas/salud-financiera-maquetas.html` (tono consejero, no alarmista, ya pedido por Jürgen), `~/Claude/entregas/2026-11-24-presupuesto-guiado-subcategorias/`, `docs/maquetas/flujo-limites-pagos-y-moneda/index.html`.
- Tickets viejos: `tickets/backlog/ai-recommended-budgets.md`, `tickets/backlog/budget-tied-to-income-or-expense.md`, `tickets/backlog/budget-exceeded-encouragement-reads-as-a-sermon.md`.
- Código para leer (no tocar): `Yala/Models/Budget.swift`, `Yala/App/Views/Planning/`, `Yala/App/Views/Reports/CashFlow/`, `Yala/Services/InsightsLLMService.swift`, `Yala/Services/NotificationService.swift`.
Los caminos con `~/Claude/entregas` viven en la Mini. Si corres en la Max, léelos con `ssh mini cat <ruta>`.


**Coherencia visual.** Los avisos siguen el lenguaje visual de avisos de la sesión 1 (notificaciones desde cero). Si esa sesión aún no cerró, revisa `origin/2.4` en `docs/propuestas/notificaciones-2-4/` o su PR abierto (`gh pr list --search "notificaciones"`); si no hay nada, parte de la estética actual de Yala y anota el supuesto en el artifact.


## Cómo trabajar
- Base: la rama `2.4`. Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI. Commits y PR van sin firma de IA.
- Límite de simuladores: 2 en la Max, 1 en la Mini. Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, capturar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; cualquier dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Para capturar el estado actual basta mirar pantallas sin crear datos. El iPhone 18 Pro Max personal de Jürgen no se usa nunca. Si el iPhone 14 está ocupado, usa el simulador; no reintentes en bucle.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas. Las preguntas de diseño no son vitales: van al artifact como variantes y Jürgen elige al revisar.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. Nada de carpetas enteras fuera de `docs/propuestas/presupuestos-ia-2-4/`.

## Cierre
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con el link del artifact de las propuestas. Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada».
- Las cards de arriba pasan a «in qa» a nombre de Jürgen, con un comentario con el link del artifact: él decide al revisar, porque hace falta su elección. No las pases a done.
- Termina con /cerrar-total.

## Paso 0

Sesión nocturna; ninguna decisión vital. Lo de diseño va al artifact como variantes.

- **Base**: `origin/2.4` (existe de nuevo; las sesiones hermanas de maquetas también la usan), PR contra `2.4`.
- **Propuestas = niveles de autonomía** (A sugiere, B aplica con deshacer, C ajusta sola), como pide el encargo; las
  otras preguntas, como mandos globales (historia, Pro, estado) y por propuesta (dónde va la predicción, a qué sigue el
  límite, qué avisos suenan).
- **Avisos**: lenguaje de la sesión 1 (`docs/propuestas/notificaciones-2-4/`). Su artifact no tiene elección guardada:
  se parte de su recomendada (B1) y se anota en el artifact.
- **Capturas**: simulador (Yala Dev, semilla `rendimiento` + `-uitest-seed-budget-over-history`, sin crear datos en
  ninguna cuenta). El iPhone 14 no hizo falta.
- **Ticket** en `tickets/backlog/` (no pasa a `done/` hasta que Jürgen elija, como las sesiones hermanas). Las cards del
  tablero ya existen: no se crea card nueva, se enlazan las cinco del encargo.
- **Recomendación**: A1 con P1 (regla del dominio: el límite es un dato de la persona; no se cambia sin que lo diga).
