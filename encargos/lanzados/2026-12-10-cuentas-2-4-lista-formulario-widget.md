Yala
# Cuentas 2.4: tarjetas que muestran la deuda, widget «Tu gasto del mes», Ajustes › Cuentas más clara y formulario con vista previa
---
toca: Yala/App/Views/Settings/AccountsSettingsListView.swift, Yala/App/Views/Settings/CuentasAjustes24/, Yala/App/Views/Accounts/AccountFormView.swift, Yala/App/Views/Accounts/AccountFormComponents.swift, Yala/App/Views/Accounts/AccountLineBalanceEditor.swift, Yala/App/Views/Accounts/FormularioCuenta24/, Yala/App/Views/Panel/AccountCardView.swift, Yala/App/Views/Panel/TuGastoDelMes/, Yala/App/Views/Panel/Components/PanelWidgetsGrid.swift, Yala/App/Views/Panel/PanelWidgetSection.swift, Yala/App/Logic/GastoDelMes/, Yala/Resources/*.lproj/Cuentas24.strings, YalaTests/Cuentas24/, YalaUITests/Cuentas24/, capturas/2026-12-09-cuentas-2-4-lista-formulario-widget/, tickets/backlog/2026-12-07-maquetas-cuentas-2-4.md, tickets/backlog/accounts-settings-list-redesign.md, tickets/done/accounts-settings-list-redesign.md, tickets/backlog/account-form-redesign.md, tickets/done/account-form-redesign.md, tickets/backlog/accounts-need-more-visibility-in-the-ui.md, tickets/discarded/accounts-need-more-visibility-in-the-ui.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-l12-cuentas-lista-y-formulario-0b85
---

Construcción de 2.4 (un PR), primera de dos sesiones de cuentas. La segunda (`Yala/cuentas-2-4-cambio-de-divisa`) hace el punto 7 y no depende de esta.

Cards (enlaza el PR en todas): `tablero-lote-l12-cuentas-lista-y-formulario-0b85` (paraguas), `tablero-ajustes-cuentas-lista-clara-con-el-nombr-s9eo`, `tablero-formulario-de-cuenta-vista-previa-en-viv-d97y`, `tablero-panel-ranking-de-comercios-y-reparto-del-rbgh` y `tablero-lote-l13-cuentas-analisis-y-presencia-zpfs` (paraguas L13; de él solo entra el widget).

## Decisión citada
Jürgen, 2026-12-09 (widget de las partes de cuentas + t2337u «Y 6 también»): construir de las maquetas de cuentas 2.4 (https://claude.ai/artifact/WoToKo1BUuHmNW3pPDvf1P, fuente `docs/propuestas/cuentas-2-4/index.html`) solo **2** (tarjetas de crédito muestran deuda y % del límite), **3** (widget «Tu gasto del mes»), **5** (Ajustes › Cuentas abre la cuenta, total arriba y desarchivar varias), **6** (formulario con vista previa, color y corregir saldo explicado) y **7** (cambio de divisa con progreso, cancelar y sin red no empieza). **No se hacen** el 1 (franja de cuentas en el Panel: el bloque de cuentas del Panel queda como hoy) ni el 4 (análisis rehecho como Panel de la cuenta: el análisis queda como hoy). Todo lo nuevo es gratis; Pro sigue siendo solo más de 4 cuentas.

El ticket `tickets/backlog/2026-12-07-maquetas-cuentas-2-4.md` (en `origin/2.4`) describe la recomendación B1 completa: tómalo como especificación de las partes elegidas y quita o marca fuera de alcance lo que no se hace. Quita «Espera la elección de Jürgen» y cita esta decisión.

## Qué construir (puntos 2, 3, 5 y 6 del ticket)
- **2 · Tarjetas de crédito dicen lo que se debe:** en la tarjeta de cuenta que ya existe en el Panel (`AccountCardView`) y en la lista de Ajustes, el saldo de una tarjeta se lee como deuda, con «41 % del límite» debajo cuando tiene límite. No cambies el bloque de cuentas del Panel (no hay franja).
- **3 · Widget «Tu gasto del mes»** junto a los demás widgets del Panel, con dos vistas: «Dónde gastas» (ranking de comercios: compras, monto y % del gasto) y «Con qué cuenta» (reparto del gasto por cuenta). Se ordena y oculta como los demás. El cálculo vive en un solo sitio (`Yala/App/Logic/GastoDelMes/`). No se usa en el análisis de la cuenta (el análisis queda como hoy). **Pasa por el revisor con checklist** (dinero: divisas mezcladas, transferencias fuera, registros sin comercio, mes con el `-1s` de `CLAUDE.md`).
- **5 · Ajustes › Cuentas:** total en la divisa preferida y cuántas activas arriba; fila con icono y color, nombre, tipo y saldo (con equivalente si es otra divisa); **tocar abre la cuenta (el análisis de hoy), no el formulario**; Archivadas con «Seleccionar» › «Desarchivar» › «Deshacer»; con el plan gratis, si desarchivar pasa de 4 activas, se dice antes y se ofrece Pro.
- **6 · Formulario:** vista previa de la tarjeta tal como se verá (la que ya existe en el Panel, no la franja) que cambia con cada tecla, tipo y color; el color vuelve al formulario; «Corregir el saldo» explicado como en el ticket.
- Si el orden o la visibilidad de los widgets vive en un archivo fuera del `toca:`, `BLOQUEANTE:` con el archivo.
- Tickets: `accounts-settings-list-redesign` y `account-form-redesign` pasan a done; `accounts-need-more-visibility-in-the-ui` pasa a discarded con una línea: «Jürgen eligió el 2026-12-09 dejar el bloque de cuentas del Panel como está». Reescribe el ticket de maquetas al alcance elegido (deja en backlog la parte de divisa para la otra sesión). Las cards `tablero-redisenar-por-completo-el-analisis-de-ca-453k` y `tablero-las-cuentas-se-ven-poco-darles-mas-prese-6zy9` no se construyen (las cierra Frank).

## Qué NO hay que tocar
- El bloque de cuentas del Panel (salvo el texto de deuda de la tarjeta de crédito) y el análisis de la cuenta.
- El cambio de divisa (otra sesión).
- Ningún despliegue.

## Cómo se sabe que está bien
- Los criterios de aceptación del ticket que aplican a 2, 3, 5 y 6 (lista, desarchivar con Deshacer y límite gratis, vista previa, ranking y reparto que suman el gasto del mes), con unit en `YalaTests/Cuentas24/` (cada prueba con su mutante en rojo) y XCUITest en `YalaUITests/Cuentas24/` con semilla `-uitest-*` (15 cuentas y 4 archivadas).
- Capturas en `capturas/2026-12-09-cuentas-2-4-lista-formulario-widget/`: claro, oscuro y AX5, junto a la maqueta.
- Device-QA en el iPhone 14 solo mirando (sin crear ni archivar cuentas reales); lo que cree datos, en el simulador con Yala Dev.
- Corre `YalaTests` entera una sola vez al final.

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
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices; no conectes ni desconectes integraciones reales; ningún pago real. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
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

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Qué hay ya hecho?** → Nada de 2, 3, 5 ni 6 en `origin/2.4` (git log y PR abiertos medidos). La tarjeta ya rotula «Por pagar» la deuda; falta el «% del límite».

**D2 · El widget necesita un caso nuevo de `WidgetType` y sus switch viven fuera del `toca:`** (`WidgetModels.swift`, `WidgetType+PanelSection.swift`, `PanelDefaults.swift`, tres de `InfoSheets/`) → `BLOQUEANTE:` consultado al bot (guardado para las 05:30, modo nocturno). Mientras tanto se construyen 2, 5, 6 y el cálculo del widget (dentro del `toca:`). Si no llega permiso, el widget queda sin enchufar al orden de widgets y se dice en el cierre.

**D3 · ¿Con qué regla suma «Tu gasto del mes»?** → La del gasto del mes del hero del Panel (`HeroBucketsCalculator`): sin ajustes ni transferencias, solo cuentas con historial y del filtro de cuentas, con signo (una devolución resta), `CashFlowCalculator.resolvedAmount` a la divisa preferida, el toggle de grupos y `statsAdjustment`. Mes = mes natural cerrando en 23:59:59. Por qué: el ranking y el reparto deben sumar la misma cifra que el Panel. Alternativa descartada: sumar `amountInPreferredCurrency` a pelo (regla propia, divergiría).

**D4 · ¿Qué es «comercio»?** → La descripción del registro normalizada con `MerchantCanonicalizer` (la misma clave que los gastos hormiga, sin caer a la subcategoría). Sin descripción, va a la línea «Sin descripción». Top 5 + «Y otros N comercios». Así el ranking suma el gasto del mes.

**D5 · «% del límite» de la tarjeta** → `max(−saldo, 0) / límite` con el saldo de la tarjeta (como la maqueta), solo tarjetas de una divisa con límite guardado y fuera de «Solo gastos». Alternativa descartada: lo facturado + por facturar de la hoja (otra cifra que el saldo que se ve encima).

**D6 · Tocar una cuenta en Ajustes abre «el análisis de hoy»** → `AccountDetailSheet` con un `PanelViewModel` propio de la lista (cargado al abrir). Archivadas: tocar abre el formulario (la hoja de cuenta se cierra sola con una archivada).

**D7 · Total arriba** → Suma de las activas que suman en el saldo (`sumsInBalance`), cada una convertida a la divisa preferida con la última tasa; «≈» con `ApproximateMarkThreshold`.

**D8 · Desarchivar en lote** → En «Archivadas» (pantalla empujada): Seleccionar › marcar › Desarchivar, aviso con «Deshacer» que vuelve a archivar las mismas. Gratis: si activas + seleccionadas > 4, alerta antes con «Ver Yala Pro»; nada se desarchiva.

**D9 · Formulario** → Vista previa con `AccountCardView` (la del Panel) sobre una cuenta de muestra que no se guarda; color montado tras «General»; «Corregir el saldo» suma la frase de la maqueta bajo la diferencia (también en el editor de línea).

**D10 · Textos** → Tabla propia `Cuentas24.strings` en los 16 idiomas.
