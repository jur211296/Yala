Yala
# Widget «Registrar»: uno en lugar de cuatro, y el primero de la galería

---
cierre: cierra-sola
esfuerzo: medium
release: no
card: YAL-690
escrito: 2026-12-22
pruebas-ui: si
toca: YalaWidgets/Widgets/QuickEntryWidgets.swift, YalaWidgets/Widgets/LatestRecordsWidget.swift, YalaWidgets/Intents/WidgetConfigOptions.swift, YalaWidgets/Services/WidgetDataService.swift, YalaWidgets/YalaWidgetsBundle.swift, YalaWidgets/Resources/, YalaTests/WidgetRegistrar/, tickets/done/widgets-recorte-registrar.md
depende: Yala/widgets-recorte-ojo-y-curva-saldo
---

## Contexto

Hoy hay tres widgets para apuntar un gasto y otro con los últimos registros, y en la galería hay que pasar 22 páginas para llegar al primero. Quedan en uno solo, Registrar, al inicio.

Sale de la auditoría de los widgets de iOS (card YAL-680, PR #1656): `docs/auditorias/2026-12-21-widgets-widgetkit/README.md` (y `propuesta.html`, con las maquetas de los ocho; versión visual: https://claude.ai/artifact/BB2t3mUn3jgPQs5uuvTap1). Léela antes de tocar nada. Si el PR #1656 todavía no entró en `2.4`, está en la rama `encargo/2026-12-22-auditoria-widgets-widgetkit-propuesta`: léela con `git show`, no esperes el merge.

El 22-dic-2026 Jürgen aprobó en esa card las cinco recomendaciones: 1B, de 15 a 8 widgets con «Registrar» primero; 2A, los de la pantalla bloqueada pasan a ser un tamaño más de su widget; 3A, quitar la tarjeta en vivo de presupuesto y dejar la notificación (sustituye lo aprobado el 8-dic para esa tarjeta); 4A, los widgets obedecen al ojo de ocultar montos; 5A, medir qué widgets hay puestos, en la misma versión del recorte. Condición suya: antes de construir, probar en la pantalla bloqueada y en un iPhone real que un widget oculto de la galería sigue al día.

Decisión posterior (22-dic-2026, opción A de Jürgen): la prueba previa (`prueba-retiro-iphone.md`) dio «NO PASA», porque en iOS los widgets retirados siguen ofreciéndose (en la pantalla de inicio pasan a «Otro», y en la galería de la pantalla bloqueada salen igual que antes). Por eso Jürgen eligió la opción A: recortar solo la pantalla de inicio, de 15 a 8, y dejar intactos los 4 widgets actuales de pantalla bloqueada, sin agregar, duplicar ni ocultar ninguno de ellos. Esto reemplaza la parte 2A; 1B, 3A, 4A y 5A siguen como se aprobaron.

Los ocho que quedan: Registrar, Saldo, Presupuestos, Gastos, En qué gastas, Pagos planificados, Grupos y Resumen del mes. Los retirados de la pantalla de inicio se OCULTAN de esa galería con `disfavoredLocations` (solo en la pantalla de inicio; los de pantalla bloqueada quedan como están); no se borran ni se dejan sin tamaños, porque a quien ya los tiene puestos se le congelarían con una cifra vieja.

## Qué se pide

1. **Puerta de entrada (opción A).** La prueba previa en `docs/auditorias/2026-12-21-widgets-widgetkit/prueba-retiro-iphone.md` dio «NO PASA» porque en iOS los widgets retirados siguen en «Otro» y en la galería de pantalla bloqueada; por eso Jürgen eligió la opción A: recortar solo la pantalla de inicio, de 15 a 8, y dejar intactos los 4 widgets actuales de pantalla bloqueada. No hace falta que diga «PASA»: esta pieza ya tiene luz verde para ejecutarse bajo la opción A. Oculta widgets retirados solo en la galería de la pantalla de inicio; no ocultes, agregues ni cambies ningún widget de la pantalla bloqueada.
2. «Nuevo registro» pasa a llamarse **Registrar** en todos sus tamaños y es el primero de la galería. Conserva su `kind` para no perder los que ya están puestos.
3. Pequeño: una opción elige qué abre: a mano (por defecto), voz o foto. Mediano: las tres vías, como hoy. **Grande, nuevo:** las tres vías y debajo lo último que apuntaste, según la maqueta.
4. «Registrar por voz», «Foto o archivo» y «Últimos registros» se ocultan de la galería y siguen funcionando para quien los tenga.
5. Antes de diseñar, usa Mobbin como referencia (si el conector pide iniciar sesión, usa las referencias ya recogidas en la auditoría y anótalo) y mira `~/Claude/referencias-ui/README.md`. La guía visual son las maquetas aprobadas de la auditoría.
6. El grande respeta el ojo de ocultar montos, el modo «Solo gastos», el modo oscuro, el estado sin datos y los textos largos.
7. Pruebas en `YalaTests/WidgetRegistrar/` y capturas antes y después. Si el PR de la pieza anterior sigue abierto y necesitas su código, parte de su rama y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

## Qué NO hay que tocar

- Los tres botones del Centro de Control. Los demás widgets.
- No borres el código de los tres que se ocultan.
- Solo se escriben los archivos de `toca:` y los índices generados que exige el cierre.

## Cómo se sabe que está bien

La galería empieza por Registrar, con pequeño, mediano y grande; voz, foto y Últimos registros ya no se ofrecen y uno ya puesto sigue al día. Pruebas en verde.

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

## Paso 0 — decisiones

> Resueltas en SEMI: todas menores y reversibles.

**D1 · ¿De qué base parte?** → de `origin/2.4`, no de la rama del ojo (YAL-688).
Por qué: las filas pintan el monto con `WidgetAmountText`, que es donde esa pieza tapa la cifra; no hace falta su código para compilar.

**D2 · ¿Dónde se ocultan los tres retirados?** → `disfavoredLocations([.homeScreen], for: <sus tamaños>)`, solo inicio.
Por qué: es la opción A. Pasan a «Otro», al final de la galería, y los ya puestos siguen al día.

**D3 · ¿Quién lleva la opción «qué abre»?** → el intent de siempre (`QuickEntryWidgetIntent`) en Registrar; voz y foto pasan a uno sin opciones.
Por qué: la opción en voz y foto no haría nada, y Registrar es el que más conviene no mover. Se comprueba actualizando la app con los widgets puestos.

**D4 · ¿La opción sale en los tres tamaños?** → solo en el pequeño: los otros ya traen las tres vías.

**D5 · ¿Cuántos registros en el grande?** → tres, como la maqueta, con la fila de Últimos registros (insignia incluida).
Tocar la lista abre Registros; cada botón, su vía.

**D6 · ¿Grande sin datos o en solo grupos?** → los tres botones siguen y debajo se dice que no hay registros. No se cambia por la invitación a abrir Yala: registrar no necesita datos.

**D7 · ¿Dice «gasto o ingreso» la galería?** → no: la descripción nombra las tres vías, y así vale también en «Solo gastos».

**D8 · La guía «Primeros pasos» decía «elige «Nuevo registro»».** → se corrige `pasos23.home.widget.step3` en los 16 idiomas de `Yala/Resources`, fuera de `toca:`.
Autorizado por Frank en la consulta de esta sesión: sin eso la guía manda a un widget que ya no existe. `part.message` se queda, porque nombra la pantalla que se abre.
