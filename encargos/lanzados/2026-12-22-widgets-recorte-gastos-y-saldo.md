Yala
# Gastos suma lo que entró y el neto, y se oculta «Entradas y salidas» de la pantalla de inicio

---
cierre: cierra-sola
esfuerzo: medium
release: no
card: YAL-692
escrito: 2026-12-22
pruebas-ui: si
toca: YalaWidgets/Widgets/ExpenseWidget.swift, YalaWidgets/Widgets/BalanceWidget.swift, YalaWidgets/Widgets/CashFlowWidget.swift, YalaWidgets/Services/WidgetDataService.swift, YalaWidgets/Intents/WidgetConfigOptions.swift, YalaWidgets/YalaWidgetsBundle.swift, YalaWidgets/Resources/, YalaTests/WidgetGastosYSaldo/, tickets/done/widgets-recorte-gastos-y-saldo.md
depende: Yala/widgets-recorte-en-que-gastas
---

## Contexto

Entradas y salidas repite lo que ya dicen otros y en grande no se lee; lo útil pasa a Gastos. La pantalla bloqueada queda como está, con sus cuatro widgets actuales (opción A de Jürgen).

Sale de la auditoría de los widgets de iOS (card YAL-680, PR #1656): `docs/auditorias/2026-12-21-widgets-widgetkit/README.md` (y `propuesta.html`, con las maquetas de los ocho; versión visual: https://claude.ai/artifact/BB2t3mUn3jgPQs5uuvTap1). Léela antes de tocar nada. Si el PR #1656 todavía no entró en `2.4`, está en la rama `encargo/2026-12-22-auditoria-widgets-widgetkit-propuesta`: léela con `git show`, no esperes el merge.

El 22-dic-2026 Jürgen aprobó en esa card las cinco recomendaciones: 1B, de 15 a 8 widgets con «Registrar» primero; 2A, los de la pantalla bloqueada pasan a ser un tamaño más de su widget; 3A, quitar la tarjeta en vivo de presupuesto y dejar la notificación (sustituye lo aprobado el 8-dic para esa tarjeta); 4A, los widgets obedecen al ojo de ocultar montos; 5A, medir qué widgets hay puestos, en la misma versión del recorte. Condición suya: antes de construir, probar en la pantalla bloqueada y en un iPhone real que un widget oculto de la galería sigue al día.

Decisión posterior (22-dic-2026, opción A de Jürgen): la prueba previa (`prueba-retiro-iphone.md`) dio «NO PASA», porque en iOS los widgets retirados siguen ofreciéndose (en la pantalla de inicio pasan a «Otro», y en la galería de la pantalla bloqueada salen igual que antes). Por eso Jürgen eligió la opción A: recortar solo la pantalla de inicio, de 15 a 8, y dejar intactos los 4 widgets actuales de pantalla bloqueada, sin agregar, duplicar ni ocultar ninguno de ellos. Esto reemplaza la parte 2A; 1B, 3A, 4A y 5A siguen como se aprobaron.

Los ocho que quedan: Registrar, Saldo, Presupuestos, Gastos, En qué gastas, Pagos planificados, Grupos y Resumen del mes. Los retirados de la pantalla de inicio se OCULTAN de esa galería con `disfavoredLocations` (solo en la pantalla de inicio; los de pantalla bloqueada quedan como están); no se borran ni se dejan sin tamaños, porque a quien ya los tiene puestos se le congelarían con una cifra vieja.

## Qué se pide

1. **Puerta de entrada (opción A).** La prueba previa en `docs/auditorias/2026-12-21-widgets-widgetkit/prueba-retiro-iphone.md` dio «NO PASA» porque en iOS los widgets retirados siguen en «Otro» y en la galería de pantalla bloqueada; por eso Jürgen eligió la opción A: recortar solo la pantalla de inicio, de 15 a 8, y dejar intactos los 4 widgets actuales de pantalla bloqueada. No hace falta que diga «PASA»: esta pieza ya tiene luz verde para ejecutarse bajo la opción A. Oculta widgets retirados solo en la galería de la pantalla de inicio; no ocultes, agregues ni cambies ningún widget de la pantalla bloqueada.
2. **Gastos** mediano suma una línea con lo que entró y el neto, según la maqueta. En modo «Solo gastos» esa línea no sale. El pequeño, si no cabe con buena lectura, queda como hoy y se anota.
3. «Entradas y salidas» se oculta de la galería de la pantalla de inicio en todos sus tamaños de inicio y sigue funcionando para quien lo tenga. Si tuviera algún tamaño de pantalla bloqueada, ese no se toca.
4. **Pantalla bloqueada: sin cambios.** No agregues tamaños de pantalla bloqueada a Saldo ni a Gastos, y no ocultes ni cambies los dos widgets aparte de pantalla bloqueada de Saldo y Gastos: los 4 widgets de pantalla bloqueada actuales quedan como hoy (opción A).
5. Lo nuevo en Gastos obedece al ojo de ocultar montos.
6. Antes de diseñar, usa Mobbin como referencia (si el conector pide iniciar sesión, usa las referencias ya recogidas en la auditoría y anótalo) y mira `~/Claude/referencias-ui/README.md`. La guía visual son las maquetas aprobadas de la auditoría.
7. Pruebas en `YalaTests/WidgetGastosYSaldo/` (el neto cuadra con lo que dice la app para el mismo periodo) y capturas antes y después. Si el PR de la pieza anterior sigue abierto y necesitas su código, parte de su rama y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

## Qué NO hay que tocar

- Resumen del mes, que conserva su neto. Todos los widgets de la pantalla bloqueada (los cuatro actuales), incluidos `AccessoryWidgets.swift`: no se tocan.
- No borres el código de los que se ocultan.
- Solo se escriben los archivos de `toca:` y los índices generados que exige el cierre.

## Cómo se sabe que está bien

Gastos mediano muestra lo que entró y el neto y cuadra con la app; «Entradas y salidas» ya no se ofrece en la pantalla de inicio y uno ya puesto sigue al día; la pantalla bloqueada ofrece exactamente los mismos cuatro widgets que antes. Pruebas en verde.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente en el código.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 por Device MCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas.
- Textos nuevos en todos los idiomas de la extensión, en español neutro latinoamericano para es-419.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción (gateway, panel, Supabase, CloudKit, APNs) ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **Base:** `2.4`, no la rama de la pieza anterior: no hace falta su código. Las líneas tocadas se mezclan sin choque con los PR del ojo y de «En qué gastas» (comprobado con `git merge-file`).
- **Ojo:** los dos montos van por `WidgetAmountText`, la pieza que el PR del ojo tapa. Hasta que ese PR entre, ningún widget los oculta.
- **Qué cede sitio en el mediano:** «En setiembre a esta fecha», que la maqueta tampoco dibuja. Con datos de otro día, también la cifra estimada.
- **Signo del neto:** con «+» o «-», como «Entradas y salidas» y Resumen del mes.
- **Pequeño:** sin cambios; no cabe con buena lectura.
- **Saldo:** no se toca (la pantalla bloqueada queda igual por la opción A).
- **Mobbin:** se usan las referencias de la auditoría.
