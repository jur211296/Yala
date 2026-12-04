Yala
# Pulido 2.3: texto grande sin guiones ni cortes, limpieza chica y aviso sin duplicar con otra moneda
---
toca: Yala/App/Views/Panel/Components/,Yala/App/Views/Shared/ContextualGuideBanner.swift,Yala/App/Views/Transactions/Components/DatePickerSheet.swift,Yala/App/Views/Planning/Components/,Yala/App/Logic/AvisoBancoIA/AvisoBancoIALogica.swift,Yala/App/Services/BankEmailDraftService.swift,Yala/App/Views/Compartido/AccesoCompartido/AccesoCompartidoTexto.swift,Yala/Services/ComerciosEnComun/ComerciosEnComunTexto.swift,YalaTests/InsightsBudgetPlanningParityTests.swift,Yala/Utils/AppConstants.swift,Yala/App/Logic/NotificacionSinDuplicar/,YalaNotificacionSinDuplicar/NotificationService.swift,YalaTests/PulidoTextoGrandeLimpiezaOtraMoneda23/,YalaUITests/PulidoTextoGrandeLimpiezaOtraMoneda23/,tickets/backlog/2026-11-30-pulido-2-3-texto-grande-limpieza-y-aviso-otra-moneda.md,tickets/done/2026-11-30-pulido-2-3-texto-grande-limpieza-y-aviso-otra-moneda.md,tickets/backlog/2026-11-29-textos-sin-uso-cupo-correo-banco.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/testflight-2-3-build-13
---

Pedido de Jürgen (30-nov, 06:23 Lima): revisar los hallazgos de las sesiones del 29-nov y encolarlos después de la subida a TestFlight de la build 13. Es un lote de seis arreglos chicos de 2.3 (regla de lotes de Yala: 4 a 6 por sesión). El despliegue del gateway NO va aquí: lo hace Dan.

## Contexto
- La rama base es `origin/2.3`. Cuando arranques, la build 13 ya debería estar en TestFlight y los PR que estaban abiertos el 30-nov (resumen con aproximados, robustez de avisos y correo, estabilidad de pruebas y barrido) ya deberían estar mergeados. Si alguno sigue abierto y toca un archivo de tu `toca:`, espera su merge antes de editar ese archivo y haz lo demás primero.
- Cada punto sale de un «Encontrado» de un cierre del 29-nov y el bot verificó el 30-nov que sigue pendiente en `origin/2.3`. Ninguno tiene card en el tablero: crea una card y un ticket por punto (o un ticket del lote con una sección por punto, más la card), y muévela a done al cerrar.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).

## Qué se pide
1. **Palabras partidas con guion cuando el texto es grande.** «Presu-puestos» en la cabecera de la tarjeta chica del Panel con texto de accesibilidad (lo pinta `Yala/App/Views/Panel/Components/PanelSmallWidgetHeader.swift`; antes salía «Pr e…»); «Planifica-ción» en el título de la sección del Panel con el texto al máximo en el iPhone SE (busca la vista en `Yala/App/Views/Panel/Components/`), y «Tenden-cias» en el título de la guía de primera visita de Tendencias (`Yala/App/Views/Shared/ContextualGuideBanner.swift`). Una palabra no se corta con guion: que baje de letra, se apile o pase a otra línea entera, con el mismo criterio del PR de texto grande del Panel y Nuevo registro (`tickets/done/2026-11-29-textos-grandes-panel-y-registro.md`).
2. **Hoja de fecha de Nuevo registro en el iPhone SE con el texto al máximo:** corta «Hoy» y «Anteayer» («H», «An…»). Archivo probable: `Yala/App/Views/Transactions/Components/DatePickerSheet.swift`. Los dos tienen que leerse enteros.
3. **Comentarios que citan cosas que ya no existen y aviso viejo de compilación.** (a) «solo llega con Pro o el cupo de prueba» en `Yala/App/Logic/AvisoBancoIA/AvisoBancoIALogica.swift` (línea ~65) y `Yala/App/Services/BankEmailDraftService.swift` (línea ~180): el correo del banco es gratis y sin cupo desde el 29-nov. (b) `AccesoCompartidoTexto.swift` y `ComerciosEnComunTexto.swift` citan como molde un accesor que ya se borró. (c) El aviso de compilación de `YalaTests/InsightsBudgetPlanningParityTests.swift` (la prueba de paridad entre Observaciones y Planificación llama a un inicializador del hilo principal desde un contexto que no lo es): arréglalo sin cambiar lo que prueba. Si de paso cierras algo del ticket `tickets/backlog/2026-11-29-textos-sin-uso-cupo-correo-banco.md`, actualízalo; borrar las claves de `Localizable.strings` NO entra en este lote (son 16 archivos que otras sesiones abren).
4. **Contraste de «Mensual» seleccionado en tema claro.** En el selector de periodos de Presupuestos (Semanal / Mensual / Anual, en `Yala/App/Views/Planning/Components/`), la opción seleccionada tiene poco contraste en tema claro. Mídelo (texto contra fondo, objetivo WCAG AA 4,5:1) y súbelo sin cambiar el tema oscuro.
5. **Enlaces de privacidad y términos.** El hallazgo decía que la app enlaza /privacy y /terms sin la barra final y eso suma una redirección. El bot midió el 30-nov y hoy no hay redirección (`https://yala-app.pe/privacy`, `/terms`, `/en/…`, `/pt/…`, `/fr/…`, `/de/…` e `/it/…` responden 200 directo), así que NO cambies la barra. En cambio, `/ja/privacy`, `/ja/terms`, `/zh/privacy` y `/zh/terms` responden 404: revisa `localePath` en `Yala/Utils/AppConstants.swift` y confirma con `curl` que cada idioma de la app abre una página que existe (si un idioma no tiene página, que caiga al inglés). Prueba unitaria del mapeo.
6. **El aviso que evita la notificación doble no usa tasas de cambio.** `Yala/App/Logic/NotificacionSinDuplicar/` (y la extensión `YalaNotificacionSinDuplicar/NotificationService.swift` si hace falta) compara sin convertir monedas, así que si la Bandeja une un cargo en otra moneda, el aviso puede salir igual por separado. Regla ya decidida por Jürgen para la Bandeja (PR del repintado del SE y otra moneda, `tickets/done/2026-11-29-repintado-se-estadisticas-y-moneda-bandeja.md`): se une sola solo con tasa exacta del día, diferencia de 1 % o menos, misma cuenta, misma hora y mismo comercio; si no, se pregunta. El aviso tiene que seguir exactamente la misma regla que la Bandeja (idealmente la misma función, sin copiarla), y si la extensión no puede leer la tasa del día, notifica aparte como hoy (no inventes una tasa). Pruebas unitarias con: tasa exacta y ≤1 % (un aviso), tasa aproximada (dos avisos), >1 % (dos), sin tasa en la extensión (dos).
- Pruebas nuevas en `YalaTests/PulidoTextoGrandeLimpiezaOtraMoneda23/` y `YalaUITests/PulidoTextoGrandeLimpiezaOtraMoneda23/`. Si hace falta tocar un archivo fuera de `toca:`, antes mira con `mirar` y `gh pr list --base 2.3` que ninguna sesión viva ni PR abierto lo toque y pide permiso con `consulta-bot` diciendo qué archivo y por qué.
- **Pruébate sola** según `/barrido-qa`: simulador, pruebas y capturas; solo lo que de verdad pida el iPhone real pasa a «in qa» para Jürgen, con la nota de qué mirar. Capturas `capturas/antes.png` y `capturas/despues.png` de los puntos 1, 2 y 4 (iPhone SE con el texto al máximo para 1 y 2; tema claro para 4).
- Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance.
  - No compiles iOS en paralelo con otra sesión en la misma máquina si la carga pasa los núcleos.
- Pipeline serial: limpiar (sims muertos, DerivedData y cachés de XcodeBuildMCP de worktrees cerrados), build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, pruebas, apagar y borrar ese simulador. En la Mini, un solo simulador. En la Max puedes usar un segundo simulador si otra sesión ya usa uno (tope 2), o el iPhone 14 conectado por DeviceMCP (si sale «el iPhone 14 está ocupado por …», sigue con un simulador, no reintentes en bucle).
- Dependencias: arrancas sobre `origin/2.3` sin esperar CI; justo antes de abrir el PR, `git fetch` y un solo rebase sobre `origin/2.3`, y build y simulador una vez después.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:` (o lo autorizado con `consulta-bot`). Nada de `Localizable.strings` salvo una clave nueva imprescindible con su paridad en los 16 idiomas (`/l10n-check`). Nada de `Web/`, gateway, producción ni TestFlight. No despliegues nada.
- No cambies la regla de la Bandeja para otra moneda: el aviso la sigue, no la redefine.
- Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- Con el texto al máximo en el SE, ni «Presupuestos», ni «Planificación», ni «Tendencias» se parten con guion, y «Hoy» y «Anteayer» se leen enteros (capturas antes y después).
- Los comentarios ya no citan lo que no existe y la prueba de paridad compila sin el aviso.
- «Mensual» seleccionado en tema claro pasa 4,5:1 (medida en el ticket).
- Cada idioma de la app abre una página de privacidad y términos que existe (tabla de `curl` en el ticket).
- Un cargo en otra moneda que la Bandeja une sola da un solo aviso; si la Bandeja pregunta, dos (pruebas en verde).
- Card y ticket por cada punto; todo a done salvo lo que pida el iPhone real.
- Un PR contra 2.3 con auto-merge activado. Regla de Yala: no cierres hasta ver tu PR mergeado en 2.3; si hay conflicto o el CI falla, arréglalo tú (rebase o fix) y vuelve a esperar.
- Cierre por modo (fijo al arrancar, hora Lima: nocturno 20:00–05:30, semiautónomo 05:30–20:00). En semi, lo vital se pregunta a Jürgen con la sesión viva y, si queda completo, cierra sola. En nocturno, lo vital va a checkpoint recuperable con card «Espera decisión» para Jürgen, sin mergear lo incompleto ni `/cerrar-total`. Lo menor y reversible lo decides tú y lo anotas. Si la pregunta bloquea, márcala con `BLOQUEANTE:` en «Necesita de ti».
- Informe de cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que encendiste. Si el trabajo queda completo, termina con `/cerrar-total`.

## Paso 0 (Frank, 30-nov 15:20 Lima, modo semi)

Medido antes de decidir:
- Base: `origin/2.3` al día (0 commits detrás). PR abierto de la build 13: no comparte ficheros. Sin sesiones vivas en `toca:`.
- Punto 5: `localePath` YA manda ja/zh-Hans/nl/pl al inglés; las 404 de ja/zh son de URLs que la app no abre (curl, tabla
  en el ticket). Decisión: sin cambio de comportamiento; se saca a función pura y se fija con prueba.
- Punto 6: `NotificacionSinDuplicar.decidir` ya llama a `InboxMatchLogic.decide` (la misma función de la Bandeja) pero
  sin `rates:`, así que otra moneda siempre daba «original». La extensión no puede abrir SwiftData. Decisión: el resumen
  de la Bandeja que escribe la app lleva una tabla de tasas EXACTAS del día (solo las de calidad exacta, días de los
  pendientes ±1); la extensión arma con ella el `RateConverter` y llama a la misma `decide`. Sin tabla o sin la tasa de
  ese día → `nil` → aviso aparte. Campo opcional: un resumen viejo se sigue leyendo.

Decisiones (menores, asumidas):
1. Palabras sin guion: una pieza común `TextoSinPartirPalabras` (Panel/Components) que usa el texto normal si la palabra
   más larga cabe y, si no, cada palabra en su línea con `lineLimit(1)` y `minimumScaleFactor` (baja de letra). A tamaño
   normal, idéntico.
2. Hoja de fecha: con texto de accesibilidad los atajos van uno debajo del otro, a todo lo ancho y sin recortar.
3. Contraste de «Mensual»: se identifica el control en el simulador antes de tocar.

Resuelto durante la sesión:
- Punto 1: la guía de Tendencias no tenía «Tenden-cias»; venía de los accesos de Estadísticas › Resumen. Jürgen autorizó
  ampliar el toca a `ResumenOpcionBViews.swift` (opción A).
- Punto 4: el «Mensual» con poco contraste era la frase de la opción elegida del asistente de Nuevo presupuesto
  (3,09:1). Jürgen autorizó ampliar el toca a `AsistenteCreacionPiezas.swift`, solo ese contraste.
- El gate pasó del tope de 30 min de interfaz (memoria: el gate completo se corre sin preguntar).
- Rojo previo en `TransactionFormDecided02UITests` (cae igual en origin/2.3): ticket en backlog, no se toca.
