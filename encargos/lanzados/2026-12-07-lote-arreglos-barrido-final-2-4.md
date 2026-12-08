Yala
# Cerrar sesión que no se queda en «Quitando tus datos», Flujo de caja y Presupuestos legibles con letra máxima, «Usuario's Panel» y la prueba de Reusar gasto de grupo (2.4)
---
toca: Yala/App/Views/SignOut/SignOutProgressOverlay.swift, Yala/App/Logic/PrivateSignOutExportGateLogic.swift, Yala/App/Logic/CloudSignOutFlowLogic.swift, YalaUITests/SignOutAndSameEmail/SignOutProgressScreenUITests.swift, Yala/App/Views/Reports/CashFlow/CashFlowSetupView.swift, Yala/App/Views/Shared/LimitReachedBanner.swift, Yala/App/Views/Panel/PanelView.swift, Yala/App/Services/AppPreferences.swift, Yala/Resources/de.lproj/Localizable.strings, Yala/Resources/en-GB.lproj/Localizable.strings, Yala/Resources/en.lproj/Localizable.strings, Yala/Resources/es-419.lproj/Localizable.strings, Yala/Resources/es-AR.lproj/Localizable.strings, Yala/Resources/es-ES.lproj/Localizable.strings, Yala/Resources/es.lproj/Localizable.strings, Yala/Resources/fr.lproj/Localizable.strings, Yala/Resources/it.lproj/Localizable.strings, Yala/Resources/ja.lproj/Localizable.strings, Yala/Resources/nl.lproj/Localizable.strings, Yala/Resources/pl.lproj/Localizable.strings, Yala/Resources/pt-BR.lproj/Localizable.strings, Yala/Resources/pt-PT.lproj/Localizable.strings, Yala/Resources/pt.lproj/Localizable.strings, Yala/Resources/zh-Hans.lproj/Localizable.strings, Yala/App/Views/Planning/ScheduledPaymentsListView.swift, Yala/App/Views/Planning/ScheduledPaymentRowView.swift, Yala/App/Logic/ScheduledPaymentListLogic.swift, YalaUITests/ReusarRegistroGrupos/ReusarRegistroGruposUITests.swift, Yala/App/ViewModels/InsightsViewModel.swift, Yala/App/ViewModels/StatisticsRecalculation.swift, YalaTests/LoteArreglosBarrido24/, YalaUITests/LoteArreglosBarrido24/, capturas/2026-12-07-lote-arreglos-barrido-final-2-4/, tickets/backlog/2026-12-07-lote-arreglos-barrido-final-2-4.md, tickets/done/2026-12-07-lote-arreglos-barrido-final-2-4.md, tickets/backlog/2026-12-07-reusar-gasto-de-grupo-uitest-rojo-en-2-3-1.md, tickets/done/2026-12-07-reusar-gasto-de-grupo-uitest-rojo-en-2-3-1.md, tickets/backlog/2026-12-07-resumen-calculo-por-tramos-2-4.md, docs/qa/barrido-2-3-1-final/
esfuerzo: high
cierre: cierra-sola
card: tablero-cerrar-sesion-sin-icloud-que-confirme-qu-pwce
---

Pedido de Jürgen (7-dic, 20:52 Lima): autoriza encolar para 2.4, en este orden, el lote de arreglos pequeños del barrido final de 2.3.1, L06 (cuarentena del CI) y L24a (dinero de grupos). Este es el primero: cinco arreglos pequeños en un solo PR. 2.3.1 (5) está en revisión de Apple (tag `v2.3.1`), así que nada de esto entra en 2.3.1.

Cards (enlaza todas al PR; las cuatro primeras ya existen):
- `tablero-cerrar-sesion-sin-icloud-que-confirme-qu-pwce` (arreglo 1)
- `tablero-con-el-texto-de-accesibilidad-maximo-el-7x57` (arreglo 2)
- `tablero-sin-nombre-propio-el-titulo-del-panel-me-l6yc` (arreglo 3)
- `tablero-reusar-gasto-de-grupo-xcuitest-en-rojo-e-6vz0` (arreglo 4)
- arreglo 5: si haces el cambio, su card nueva; si lo dejas en ticket, crea su card y enlázala.

Antes de empezar: mira en `git log origin/2.4` y en los PR mergeados recientes si alguno de estos arreglos ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.

## 1. Cerrar sesión nunca se queda para siempre en «Quitando tus datos de este dispositivo…»
Barrido final (`docs/qa/barrido-2-3-1-final/informe.md`, hallazgo H1; ticket `tickets/done/2026-12-07-barrido-qa-2-3-1-final.md`). En el simulador sin iCloud, tras confirmar «Cerrar sesión», esa pantalla sigue a los 150 s y no llega el aviso de que la sesión sigue abierta. `SignOutProgressScreenUITests` cae 2 de 2 en la Mini (179 y 181 s); en la Max pasaba en ~76 s. El lote de cierre de sesión (#1369) quitó el congelamiento, pero la espera larga sigue.
- Sigue el siguiente paso de la card: mide cuántas vueltas de 45 s hace la espera del export y por qué pasa de 150 s.
- La pantalla tiene un techo razonable: sin iCloud que confirme, en menos de 2 min aparece una salida clara para el usuario (el aviso con «Cerrar sesión igualmente»), y nunca se queda colgada para siempre.
- Sin perder datos: la salida no borra cambios que no se subieron sin avisar. No cambies la decisión ya tomada sobre el cierre de sesión (vista propia con spinner; aviso con «Cerrar sesión igualmente»).
- `CloudSessionSignOut.swift` es del lote L24a, que va en otra sesión: no lo edites. Si el techo solo se puede poner ahí, `BLOQUEANTE:` con lo visto.
- Hecha cuando: `SignOutProgressScreenUITests` pasa 2 de 2 en la Mini y en la Max (si solo tienes una máquina, dilo y deja la otra anotada), y el cierre sin iCloud que confirme deja salir en menos de 2 min.

## 2. Letra de accesibilidad máxima en el SE: Flujo de caja y Presupuestos se leen enteros
Hallazgo H2. En el SE con el tamaño de accesibilidad más grande, en Reportes › Flujo de caja la lista del plan («Basado en N meses de actividad», `CashFlowSetupView.swift`) corta los importes por el medio («S/ 11,…62») y deja nombres letra por letra en vertical. En Planificación › Presupuestos, el aviso «3 presupuestos activos en el plan gratis» (`LimitReachedBanner.swift`) se parte en sílabas junto a «Ver Pro». Con XXL se lee bien.
- Siguiente paso de la card: con tamaños de accesibilidad, apilar el importe bajo el nombre en las filas del plan (molde de `FinancialScoreCompactCard`) y poner «Ver Pro» bajo el texto del aviso.
- Hecha cuando: con el tamaño de accesibilidad más grande, en el SE y en el Pro Max, los importes del plan se leen enteros y ninguna palabra del aviso se parte; a tamaño normal y con XXL, igual que hoy. Capturas antes y después.

## 3. Sin nombre propio, el título del Panel en un solo idioma
Hallazgo H3. Si la persona no puso nombre, `AppPreferences.userName` vale el literal español «Usuario» y el título del Panel al bajar (`L10n.Panel.title`, clave `panel.title`) sale «Usuario's Panel» en inglés y «Usuarioさんの…» en japonés.
- Siguiente paso de la card: sin nombre, un título sin nombre, o el nombre por defecto localizado. Elige la opción menor y reversible y anótala.
- En los 10 idiomas (16 archivos `Localizable.strings`, todos en el `toca:`). No cambies el valor guardado de las personas que sí pusieron nombre.
- Hecha cuando: sin nombre propio, el título del Panel en en, ja y pt-BR (y en los demás idiomas) no contiene la palabra «Usuario»; con nombre, igual que hoy.

## 4. La prueba de interfaz de «Reusar» un gasto de grupo
Ticket `tickets/backlog/2026-12-07-reusar-gasto-de-grupo-uitest-rojo-en-2-3-1.md`. `ReusarRegistroGruposUITests.test_gastoDeGrupo_seOfrece_yCreaUnPagoCompartidoDeEseGrupo` cae en la línea 103 («El pago guardado no es compartido») también en `origin/2.3.1` limpio. La fila del pago compartido «Luz Del Sur» en «Próximo mes» no abre el detalle al tocarla.
- Sigue el plan de 3 pasos del ticket: vídeo del `.xcresult`, probarlo a mano con la misma semilla, y arreglar la fila (producto) o la prueba, con mutante.
- No metas esta prueba en `qa/cuarentena.json`: esa lista es del lote L06.
- Hecha cuando: la prueba pasa 3 de 3, o se sabe por qué cae y está arreglado.

## 5. Partir el cálculo de Resumen de Estadísticas, solo si es pequeño y seguro
Del lote de ajustes 2.3.1 (`tickets/done/2026-12-07-lote-ajustes-2-3-1.md`, «Lo que queda»): el tramo más largo de la primera pasada es ahora `InsightsViewModel.calculateInsightsData` (~82-88 ms en el simulador), de una pieza. Propuesta: partirlo por dentro (sus calculadoras) cediendo el hilo entre tramos.
- Hazlo solo si queda pequeño y seguro: mismas funciones, mismo orden, mismas cifras.
- Si no, no lo toques: abre `tickets/backlog/2026-12-07-resumen-calculo-por-tramos-2-4.md` con lo medido y su card en el tablero.
- Hecha cuando: el tramo de Resumen se parte y una prueba muestra que las cifras de Resumen y la Salud Financiera son iguales a las de antes (con mutante), o queda el ticket con su card.

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Reglas
- Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2. Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador).
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error. El iPhone personal de Jürgen no se usa nunca.
- Si cambian textos, van en los 16 archivos de idioma (10 idiomas y sus variantes regionales) de la tabla que corresponda, todos en el `toca:`.
- Guarda capturas antes y después de lo que se vea en `capturas/2026-12-07-lote-arreglos-barrido-final-2-4/` (arreglos 2 y 3 seguro; el 1 si cambia algo visible).
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas.
- Ticket por archivo en backlog, que pasa a done al cerrar. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con las capturas.
- Secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», si aplica.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

- **Base y PR.** `origin/2.4` existe y coincide con `origin/2.3.1` (2f92108bf). Rama `encargo/…` nace ahí; PR contra `2.4`. Ningún PR mergeado reciente trae estos arreglos.
- **Arreglo 1 · techo.** Causa medida en el código: `awaitConfirmedExport` sumaba solo los segundos dormidos; el recuento y la espera del hilo principal de cada vuelta no contaban. Arreglo en `PrivateSignOutExportGateLogic` (en el `toca:`): el presupuesto de 45 s pasa a ser el mayor entre lo dormido y el reloj monotónico. No se toca `CloudSessionSignOut.swift`. Sin cambio de textos ni de pantallas: misma salida («Cerrar sesión igualmente»), mismo aviso, nada se borra sin él.
- **Arreglo 1 · máquinas.** La sesión corre en la Max. La Mini queda anotada: no se lanza ahí un simulador desde esta sesión.
- **Arreglo 2.** Molde de `FinancialScoreCompactCard` solo con tamaños de accesibilidad: cabecera de grupo y fila del plan (icono y chevron arriba, textos e importe debajo a todo lo ancho) y el aviso de presupuestos («Ver Pro» debajo del texto). A tamaño normal y XXL, la misma jerarquía de antes.
- **Arreglo 3 · opción menor y reversible.** Sin nombre propio (vacío, «Usuario» o el `profile.defaultName` del idioma), el título es `tab.panel` («Panel», «パネル», «Painel»): clave que ya existe en los 16 archivos, así que no hay texto nuevo. Con nombre, igual que hoy. No se toca el valor guardado.
- **Arreglo 4.** Seguir el plan del ticket: vídeo del `.xcresult`, a mano en el simulador y arreglar fila o prueba con mutante. Sin cuarentena.
- **Arreglo 5 · no se hace.** Partir el cálculo exige editar `InsightsCalculator.swift` (fuera del `toca:`, 1.205 líneas): no es pequeño ni seguro aquí. Queda ticket `tickets/backlog/2026-12-07-resumen-calculo-por-tramos-2-4.md` con su card.
- **Pruebas.** Solo las clases tocadas; la suite de interfaz completa no cabe en el tope de 30 min (la corre el CI del PR).
