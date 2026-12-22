Yala
# Widget «En qué gastas»: uno en lugar de cuatro

---
cierre: cierra-sola
esfuerzo: medium
release: no
card: YAL-691
escrito: 2026-12-22
pruebas-ui: si
toca: YalaWidgets/Widgets/TopCategoriesWidget.swift, YalaWidgets/Widgets/TopSubcategoriesWidget.swift, YalaWidgets/Widgets/CategoriesPieWidget.swift, YalaWidgets/Widgets/SubcategoriesPieWidget.swift, YalaWidgets/Widgets/EnQueGastasWidget.swift, YalaWidgets/Views/WidgetCategoryBreakdown.swift, YalaWidgets/Intents/WidgetConfigOptions.swift, YalaWidgets/YalaWidgetsBundle.swift, YalaWidgets/Resources/, YalaTests/WidgetEnQueGastas/, tickets/done/widgets-recorte-en-que-gastas.md
depende: Yala/widgets-recorte-registrar
---

## Contexto

Hay cuatro widgets que contestan lo mismo, en qué se va el dinero: categorías y subcategorías, en lista y en círculo. Quedan en uno.

Sale de la auditoría de los widgets de iOS (card YAL-680, PR #1656): `docs/auditorias/2026-12-21-widgets-widgetkit/README.md` (y `propuesta.html`, con las maquetas de los ocho; versión visual: https://claude.ai/artifact/BB2t3mUn3jgPQs5uuvTap1). Léela antes de tocar nada. Si el PR #1656 todavía no entró en `2.4`, está en la rama `encargo/2026-12-22-auditoria-widgets-widgetkit-propuesta`: léela con `git show`, no esperes el merge.

El 22-dic-2026 Jürgen aprobó en esa card las cinco recomendaciones: 1B, de 15 a 8 widgets con «Registrar» primero; 2A, los de la pantalla bloqueada pasan a ser un tamaño más de su widget; 3A, quitar la tarjeta en vivo de presupuesto y dejar la notificación (sustituye lo aprobado el 8-dic para esa tarjeta); 4A, los widgets obedecen al ojo de ocultar montos; 5A, medir qué widgets hay puestos, en la misma versión del recorte. Condición suya: antes de construir, probar en la pantalla bloqueada y en un iPhone real que un widget oculto de la galería sigue al día.

Decisión posterior (22-dic-2026, opción A de Jürgen): la prueba previa (`prueba-retiro-iphone.md`) dio «NO PASA», porque en iOS los widgets retirados siguen ofreciéndose (en la pantalla de inicio pasan a «Otro», y en la galería de la pantalla bloqueada salen igual que antes). Por eso Jürgen eligió la opción A: recortar solo la pantalla de inicio, de 15 a 8, y dejar intactos los 4 widgets actuales de pantalla bloqueada, sin agregar, duplicar ni ocultar ninguno de ellos. Esto reemplaza la parte 2A; 1B, 3A, 4A y 5A siguen como se aprobaron.

Los ocho que quedan: Registrar, Saldo, Presupuestos, Gastos, En qué gastas, Pagos planificados, Grupos y Resumen del mes. Los retirados de la pantalla de inicio se OCULTAN de esa galería con `disfavoredLocations` (solo en la pantalla de inicio; los de pantalla bloqueada quedan como están); no se borran ni se dejan sin tamaños, porque a quien ya los tiene puestos se le congelarían con una cifra vieja.

## Qué se pide

1. **Puerta de entrada (opción A).** La prueba previa en `docs/auditorias/2026-12-21-widgets-widgetkit/prueba-retiro-iphone.md` dio «NO PASA» porque en iOS los widgets retirados siguen en «Otro» y en la galería de pantalla bloqueada; por eso Jürgen eligió la opción A: recortar solo la pantalla de inicio, de 15 a 8, y dejar intactos los 4 widgets actuales de pantalla bloqueada. No hace falta que diga «PASA»: esta pieza ya tiene luz verde para ejecutarse bajo la opción A. Oculta widgets retirados solo en la galería de la pantalla de inicio; no ocultes, agregues ni cambies ningún widget de la pantalla bloqueada.
2. Widget **En qué gastas**: mediano en lista y grande en círculo. Una opción cambia de categorías (por defecto) a subcategorías.
3. La lista suma «Otros», para que cuadre con el total.
4. Los cuatro actuales se ocultan de la galería y siguen funcionando para quien los tenga.
5. Conserva las opciones que hoy tengan (periodo, moneda) y a dónde lleva cada toque. Respeta el ojo, el modo oscuro, el estado sin datos y los nombres largos.
6. Antes de diseñar, usa Mobbin como referencia (si el conector pide iniciar sesión, usa las referencias ya recogidas en la auditoría y anótalo) y mira `~/Claude/referencias-ui/README.md`. La guía visual son las maquetas aprobadas de la auditoría.
7. Pruebas en `YalaTests/WidgetEnQueGastas/`, incluida que las filas más «Otros» suman el total, y capturas antes y después. Si el PR de la pieza anterior sigue abierto y necesitas su código, parte de su rama y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

## Qué NO hay que tocar

- Los widgets del Panel dentro de la app, que se llaman parecido (`Yala/App/Views/Panel/`).
- No borres el código de los cuatro que se ocultan.
- Solo se escriben los archivos de `toca:` y los índices generados que exige el cierre.

## Cómo se sabe que está bien

La galería ofrece uno en vez de cuatro, en mediano y grande, con la opción de subcategorías; la lista cuadra con el total y uno viejo ya puesto sigue al día. Pruebas en verde.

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

- **Widget nuevo o reutilizar uno.** Nuevo (`EnQueGastasWidget`): el encargo pide ocultar los cuatro, y reutilizar uno cambiaría el que ya está puesto.
- **Filas de la lista.** Tres y «Otros», como la maqueta aprobada. Sin insignias: con ellas no caben cuatro.
- **Cuando no caben cuatro** (iPhone SE, texto grande): baja la letra y, si hace falta, junta una fila más en «Otros». No recorta.
- **Total.** El del desglose elegido, no el gasto con signo: con devoluciones, las filas no cuadrarían.
- **Todo el gasto sin subcategoría.** Sale «Otros 100 %», no «Sin gastos».
- **Moneda.** Los cuatro no tienen opción de moneda: usan la de la app. El nuevo, igual.
- **Base.** La rama de «Registrar» (misma lista de la galería y mismo fichero de opciones); un solo rebase antes del PR.
- **Mobbin.** Pide iniciar sesión en este Mac: se usan las referencias de la auditoría.
- **Fuera del `toca:`.** `YalaTests/WidgetDesignSystemParityTests.swift`, solo el conteo de fondos y la lista: autorizado durante la sesión (opción A).
