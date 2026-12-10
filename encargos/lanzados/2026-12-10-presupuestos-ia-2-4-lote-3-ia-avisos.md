Yala
# Presupuestos y avisos con IA 2.4, lote 3: sugerencias de la IA, «Presupuestos para ti» y avisos inteligentes de presupuesto
---
toca: gateway/src/ai/tasks.ts, gateway/src/ai/routes.ts, gateway/src/ai/schemas.ts, gateway/test/ai.bench.test.ts, gateway/test/ai.presupuestos-ia.test.ts, Yala/App/Services/ProxyClientFactory.swift, Yala/App/Services/FeatureGateService.swift, Yala/Services/InsightsLLMService.swift, Yala/App/Logic/PresupuestosIA/, Yala/App/Views/Planning/PresupuestosIA/, Yala/App/Views/Planning/BudgetDetailView.swift, Yala/App/Views/Planning/BudgetsListView.swift, Yala/Services/BudgetAlertService.swift, Yala/Services/BudgetAlertTracker.swift, Yala/App/Logic/Avisos24/TipoAviso24.swift, Yala/App/Logic/Avisos24/Ajustes24.swift, Yala/App/Logic/Avisos24/Avisos24Text.swift, Yala/App/Logic/Avisos24/Avisos24Envio.swift, Yala/App/Views/Settings/NotificationsSettingsView.swift, Yala/App/ViewModels/NotificationsSettingsViewModel.swift, Yala/Utils/L10n+PresupuestosIAAvisos.swift, Yala/Resources/*.lproj/PresupuestosIAAvisos.strings, YalaTests/ProxyTaskHeaderTests.swift, YalaTests/FeatureGateTests.swift, YalaTests/BudgetAlertServiceTests.swift, YalaTests/BudgetAlertTrackerTests.swift, YalaTests/Avisos24/Avisos24LogicaTests.swift, YalaTests/PresupuestosIAAvisos/, YalaUITests/PresupuestosIAAvisos/, capturas/2026-12-09-presupuestos-ia-avisos/, tickets/backlog/2026-12-07-maquetas-presupuestos-ia-2-4.md, tickets/done/2026-12-07-maquetas-presupuestos-ia-2-4.md, tickets/backlog/ai-recommended-budgets.md, tickets/done/ai-recommended-budgets.md, tickets/backlog/smart-ai-notifications.md, tickets/done/smart-ai-notifications.md
esfuerzo: high
cierre: cierra-sola
card: tablero-presupuestos-recomendados-con-ia-utmy, tablero-notificaciones-inteligentes-con-ia-rfmz
---

Construcción de 2.4, lote 3 de 3 (un PR, tamaño M). Jürgen eligió el 2026-12-09 (t2331u, «Sobre los presupuestos y avisos con IA vamos con todo lo recomendado») **todo lo recomendado** en las maquetas de «Presupuestos y avisos con IA 2.4»: propuesta **A1 con P1** (la IA solo sugiere, nunca cambia un límite sola; Pro la IA). Este lote es la **IA y los avisos**; la predicción es el lote 1 y la regla del límite es el lote 2.

Cards: `tablero-presupuestos-recomendados-con-ia-utmy` y `tablero-notificaciones-inteligentes-con-ia-rfmz` (construir este lote) y la del lote madre `tablero-lote-p12-presupuestos-y-avisos-con-ia-a1vw`. Enlaza el PR en las tres.

## Qué construir
El ticket `tickets/backlog/2026-12-07-maquetas-presupuestos-ia-2-4.md` (en `origin/2.4`) describe exactamente la recomendación: puntos 6 a 10 de «Qué cambia para la persona», «Lotes» (lote 3), «Criterios de aceptación» y «Pruebas previstas». **Construye tal cual los puntos 6 a 10 y el lote 3.** Maquetas: https://claude.ai/artifact/ELMy5zGd1MTxGgDd7GeQoj (fuente `docs/propuestas/presupuestos-ia-2-4/index.html`) y, para los avisos, el lenguaje de `docs/propuestas/notificaciones-2-4/`.
- **Tarea nueva de IA en el gateway** (escrita, sin desplegar): una entrada nueva en `gateway/src/ai/tasks.ts` y su fila en `routes.ts` (y su esquema en `schemas.ts`), con el mismo nombre que su `ProxyTask` en `Yala/App/Services/ProxyClientFactory.swift` (el test `ProxyTaskHeaderTests.taskNamesMatchTheGateway` lo fija) y su cuota de Pro. Sigue `.claude/rules/ai-gateway.md`: la app dice qué tarea pide; el gateway decide proveedor y modelo. Su prompt vive en `InsightsLLMService`. Prueba nueva en `gateway/test/ai.presupuestos-ia.test.ts`; añade la tarea al mapa de `gateway/test/ai.bench.test.ts` (si otro test de enrutado exige más, `BLOQUEANTE:` con el archivo).
- **Sugerencia en el detalle del presupuesto** (punto 6): tarjeta «Sugerencia de tu IA · Te propongo S/ 1,050.00» con su porqué y «Usar S/ 1,050.00» / «Ahora no» («No te lo vuelvo a proponer hasta enero»). Usarla cambia el límite desde el mes en curso; los meses pasados no cambian. Solo sugiere: nada se aplica sin el toque.
- **«Presupuestos para ti»** (punto 7, Planificación › Presupuestos, entrada en `BudgetsListView`): lista de ajustes y presupuestos nuevos con su porqué y casilla; «Crear 2 y ajustar 1». Con 1 mes de historia, solo presupuestos nuevos; con menos, vacío explicado.
- **Avisos inteligentes** (puntos 8 y 9): «A punto de pasarte» y «Ritmo alto» son *Te conviene saber* (ámbar); «Buena racha», *Para tu registro* (gris, sin sonido). Suena solo «a punto de pasarte» (`avisos`), con botones «Ajustar a S/ 1,050.00» (abre el editor con el monto escrito) y «Ver en qué se fue». Reglas del ticket: a punto, cuando la predicción pasa el límite y quedan ≥ 7 días, uno por presupuesto y período; ritmo alto, +25 % sobre lo normal a esa altura del mes, uno por línea al mes; buena racha, segundo mes seguido dentro, uno al mes. Con 1 mes de historia, solo «a punto» y desde el 90 %; sin historia, solo el aviso del 100 %. Respetan el silencio de la sesión 1 (22:00 a 7:00 por defecto). Umbrales (`umbrales`, recomendado): al encender los avisos inteligentes se quitan los de 50, 75 y 90 %; el de 100 % se queda.
- **Dónde viven:** los tipos nuevos entran en `TipoAviso24` (nivel, si suena, interruptor `presupuesto`) y su texto en `Avisos24Text`; el envío con los botones, en `Avisos24Envio` (que ya registra las categorías); las reglas y el tope por presupuesto y período, en `BudgetAlertService` y `BudgetAlertTracker`; el interruptor «avisos inteligentes» en `NotificationsSettingsView` y su `ViewModel`. Los avisos van también a Bandeja › Avisos (parte 1 de notificaciones 2.4, ya en `origin/2.4`).
- **Pro (P1, punto 10):** gratis los avisos calculados; Pro las sugerencias de la IA, «Presupuestos para ti» y la frase de consejero de la IA en avisos y en la hoja de la línea. Sin Pro, el presupuesto pasado sigue ofreciendo «Ajusta el límite a lo real» (cálculo) y una línea discreta hacia Pro, y **no llama al servidor**. Entra en `ProFeature` de `FeatureGateService` con su prueba en `FeatureGateTests`.
- **Privacidad de la IA** (`.claude/rules/ai-gateway.md`): con la cuenta en iCloud privado manda lo mínimo (categorías, límites y totales por mes); con la cuenta en la nube, lo que haga falta para ser precisa. Usa el permiso de IA de Estadísticas que ya existe; si lo que mandas no lo dice, no inventes un permiso nuevo: `BLOQUEANTE:` con el archivo (`AppPreferences.swift`).

## Ajustes al ticket
- **Sin gateway desplegado, la app se degrada bien:** hasta que Dan despliegue la tarea, la sugerencia, «Presupuestos para ti» y la frase de la IA muestran su estado de error o de «aún no disponible» y no rompen nada; los avisos calculados funcionan sin servidor. Una prueba lo fija con el cliente de IA devolviendo 404/400 de tarea desconocida. Los avisos de presupuesto son locales: no hay nada de ellos que desplegar.
- **Dependencias de otros lotes (no esperes a ninguno):**
  - La **predicción** del lote 1 vive en `Yala/App/Logic/PrediccionGasto/`. Si ya está en `origin/2.4`, úsala; si no, escribe en `Yala/App/Logic/PresupuestosIA/` una interfaz pequeña (`PrediccionDelPresupuesto`) con una implementación mínima sobre `FlujoProyeccionInteligente` y anótalo.
  - El **límite por regla** del lote 2: si el cálculo único del límite ya existe en `origin/2.4`, úsalo; si no, usa `Budget.limitAmount`. Para «Ajustar a S/ X» usa el `prefill` que ya existe en `BudgetEditorView` sin tocar ese archivo; si no alcanza, `BLOQUEANTE:`.
  - La **Bandeja de avisos** de la sesión 1 (partes 1 y 2) ya está en `origin/2.4`; la parte 3 (PR #1416, el reloj de la deuda) no se necesita, no la esperes.
- **Ticket:** el lote 1 quita la línea «Espera la elección de Jürgen» del ticket; si al rebasar sigue ahí, quítala tú. Este lote **pasa el ticket a `tickets/done/`** al cerrar y también absorbe `ai-recommended-budgets.md` y `smart-ai-notifications.md` (abre los dos y confirma que es la misma idea que las cards; si `smart-ai-notifications.md` no lo es, déjalo en `backlog/` y anótalo), cada uno con su card enlazada.
- **Textos:** en su propia tabla `PresupuestosIAAvisos.strings` (16 idiomas, `es-419` neutro) con `L10n+PresupuestosIAAvisos.swift`. No toques `Localizable.strings` ni `Avisos24.strings`. El proyecto sincroniza las carpetas solo: no edites `project.pbxproj`.
- **Semilla de XCUITest:** `-uitest-presupuestos-ia <escenario>` (con IA simulada, sin llamar al servidor) para «sugerencia», «Presupuestos para ti» con 2 nuevos y 1 ajuste, 1 mes de historia, vacío, error de IA y sin Pro. Vive en `Yala/App/Logic/PresupuestosIA/` y la dispara una vista de tu `toca:` (no `AppBootstrapper`). Si no hay forma, `BLOQUEANTE:` con la línea exacta.

## Qué NO hay que tocar
- Ni el modelo `Budget`, ni el editor del presupuesto (lote 2), ni la predicción y sus vistas del Flujo de caja (lote 1).
- Que la IA cambie límites sola (propuestas B y C del artifact), presupuestos de ingresos y mover lo que sobra de una buena racha a ahorros: fuera de alcance.
- Ninguna llamada real al gateway de producción con datos de la cuenta real de Jürgen: las pruebas usan IA simulada; para una llamada de prueba usa solo Yala Dev con `test@yala-app.pe`.
- Ningún despliegue: CloudKit (schema), Supabase, Worker y gateway los despliega solo Dan. Tú dejas el cambio escrito en el repo y lo listas en el cierre bajo «Para Dan» (qué archivo, qué orden de despliegue, cómo se comprueba). Sin migraciones aplicadas.
- Nada de esperar a otro lote: este lote parte de `origin/2.4` y rebasa una sola vez antes de abrir el PR. Los otros dos lotes de «Presupuestos y avisos con IA» se construyen a la vez; **no esperes su PR, su CI ni su merge**. Si falta una pieza de otro lote, construye sobre lo que existe en `origin/2.4`, déjala detrás de una interfaz pequeña en tu carpeta y anótalo en «Decidido sin consultar».
- Archivos compartidos con otro lote (se tocan pocas líneas, en archivos distintos de tu carpeta nueva): si el rebase trae un conflicto en uno de ellos, conserva las dos mitades; no reescribas lo del otro lote.
- Nadie cambia un límite sin que la persona toque «Usar» o «Ajustar», salvo la regla que ella eligió. Nunca rojo en los avisos.
- Dinero y fechas: el mes es un intervalo que cierra en 23:59:59 (`-1s` de `CLAUDE.md`); una cifra que sale por la regla y la que muestra la pantalla salen de la misma función.
- Solo con PDF, datos y cuentas inventados: nada real en capturas ni en pruebas.

## Cómo se sabe que está bien
- Los criterios del ticket que tocan a este lote, cada uno con su prueba:
  - Ningún límite cambia sin que la persona toque «Usar» o «Ajustar».
  - Los avisos respetan uno por presupuesto y período, las horas de silencio y nunca van en rojo.
  - Con menos de 1 mes completo no sale ningún aviso inteligente; con 1 mes, solo «a punto» y desde el 90 %.
  - Sin Pro (P1): predicción y avisos calculados funcionan; la IA muestra su línea hacia Pro y **no llama al servidor** (prueba que cuenta las llamadas).
  - Sin la tarea desplegada en el gateway, la app no se rompe.
- Unit en `YalaTests/PresupuestosIAAvisos/`: reglas de cada aviso y su tope (7 días, +25 %, segunda racha), umbrales al encender los inteligentes, bordes de silencio (21:59, 22:00, 6:59, 7:00), corte de Pro, «No te lo vuelvo a proponer hasta enero», meses pasados que no cambian al usar una sugerencia, el cálculo de «Crear 2 y ajustar 1». Cada prueba nueva con su mutante en rojo. Gateway: `ai.presupuestos-ia.test.ts` y los tests que ya fijan el nombre de la tarea.
- XCUITest en `YalaUITests/PresupuestosIAAvisos/`: la tarjeta con «Usar» y «Ahora no»; «Presupuestos para ti» con «Crear 2 y ajustar 1»; el interruptor de avisos inteligentes en Perfil › Notificaciones; el aviso en Bandeja › Avisos.
- Capturas en `capturas/2026-12-09-presupuestos-ia-avisos/`: la tarjeta, «Presupuestos para ti» (con datos, 1 mes y vacío), el error de la IA, sin Pro con su línea, los ajustes, el aviso en la Bandeja, claro, oscuro y AX5, junto a la maqueta.
- Device-QA en el iPhone 14 (no bloquea el merge): un aviso «a punto de pasarte» real con la app cerrada, con un presupuesto `PRUEBA-…` (ver reglas del iPhone abajo), y la tarea de IA solo después de que Dan la despliegue.
- Los tres tickets antes dichos pasan de `tickets/backlog/` a `tickets/done/` al cerrar, con la card enlazada.
- En el cierre, bajo «Para Dan»: el despliegue de la tarea nueva del gateway (archivos, cuota de Pro y cómo se comprueba con un token de Yala Dev), y que hasta entonces la IA de este lote queda en «aún no disponible».
- Corre `YalaTests` entera una sola vez al final.

## Decisión citada
Jürgen, 2026-12-09, t2331u: «Sobre los presupuestos y avisos con IA vamos con todo lo recomendado», sobre las maquetas de presupuestos y avisos con IA 2.4 (A1 con P1: la IA solo sugiere; gratis predicción, regla y avisos calculados; Pro la IA; al encender los avisos inteligentes se quitan los umbrales de 50, 75 y 90 %). Este lote construye la recomendación del ticket tal como está escrita para el lote 3.

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance; nada de bucles de 10 min ni comandos que queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Rebasa una sola vez sobre `origin/2.4` justo antes de abrir el PR; nunca esperes el CI ni el merge de otro PR. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices; no conectes ni desconectes integraciones reales; ningún pago real (la oferta Pro se mira, no se compra). Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante.
- Textos nuevos en los 16 idiomas, en español neutro latinoamericano el de `es-419`. Fechas: el mes es un intervalo que cierra en 23:59:59 (regla de fechas del `CLAUDE.md`).
- Tickets por archivo. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano, con capturas junto a la maqueta. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Nadie va a contestar preguntas durante la sesión (Jürgen no puede): ante una duda o un menú, elige la opción recomendada, sigue y anótalo en «Decidido sin consultar».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, nocturno)

1. Base: `origin/2.4` al día (599e5757c). Lote 1 (#1420) y lote 2 (#1423) abiertos, sin mergear: no se esperan.
2. Predicción: no existe `Logic/PrediccionGasto/` en 2.4 → `PrediccionDelPresupuesto` mínima en `Logic/PresupuestosIA/`:
   gastado hasta hoy + lo que la persona suele gastar del día siguiente a fin de mes en sus meses completos anteriores,
   sin los meses aislados que ya detecta `FlujoProyeccionInteligente.mesesAislados`.
3. Límite: `Budget.limitAmount` (la regla del lote 2 no está en 2.4).
4. Tarea de IA nueva: `budgets.suggest`, cubo `insights` (Pro, 60/día), fila gpt-6-luna como `insights.ants` (sin banco),
   esquema `BUDGETS_SUGGEST_SCHEMA` estricto. La IA NO inventa cifras: la app calcula ajustes y presupuestos nuevos y la
   IA elige cuáles proponer y escribe el porqué de cada uno; la app descarta ids que no mandó.
5. `ai.bench.test.ts`: el mapa de huellas está tipado por `FINGERPRINTS` (resolve.ts, fuera del toca) y una tarea que
   siempre llega con cabecera no lleva huella (como `insights.ants`). Se añade un caso propio en ese test que fija que el
   prompt de la tarea vive en `InsightsLLMService.swift`.
6. Pro: `ProFeature` gana un alias `budgetSuggestionsAI` = `.smartInsightsAI` (un `case` nuevo rompe dos `switch`
   exhaustivos fuera del toca: `UpgradePromptSheet`, `SubscriptionSuccessView`). Mismo efecto: Pro-only.
7. Permiso: el de Estadísticas ya dice «totales y tendencias por categoría, presupuestos» y la frase de la nube → sin
   permiso nuevo. iCloud privado: categorías, límites y totales por mes. Nube: además los 3 comercios que más pesan por
   categoría.
8. Avisos inteligentes: solo presupuestos mensuales (semanal/anual/único siguen con los umbrales de siempre).
   Interruptor propio «Avisos inteligentes» bajo «Presupuestos» en Perfil › Notificaciones, guardado en el App Group,
   APAGADO de fábrica: encenderlo quita los umbrales de 50/75/90 % y se hace al evaluar, sin reescribir `alertThresholds`
   (apagarlo los devuelve).
9. «Ajustar a S/ X» del aviso: los dos botones abren el presupuesto (el delegado de notificaciones vive en
   `NotificationService.swift`, fuera del toca); el detalle enseña arriba «Ajustar a S/ X», que abre el editor con el monto
   escrito (`BudgetEditorView(budget:proposedLimit:)`, ya existe).
10. «Usar»: cambia `limitAmount`. Los meses pasados no se recalculan con la cifra nueva en lo que este lote calcula
    (racha, historial): el límite anterior se apunta por mes en el App Group. La gráfica de historial
    (`BudgetsViewModel` línea 568, fuera del toca) sigue usando el límite vigente → «Necesita de ti».
11. «Ahora no»: no se vuelve a proponer para ese presupuesto hasta el 1 del mes siguiente.
