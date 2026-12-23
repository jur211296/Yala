Yala
# Presupuestos y Pagos planificados ganan tamaño pequeño, y la galería de la pantalla de inicio queda en 8 widgets

---
cierre: cierra-sola
esfuerzo: medium
release: no
card: YAL-693
escrito: 2026-12-22
pruebas-ui: si
toca: YalaWidgets/Widgets/BudgetsWidget.swift, YalaWidgets/Widgets/ScheduledPaymentsWidget.swift, YalaWidgets/Intents/BudgetEntities.swift, YalaWidgets/Intents/ScheduledPaymentEntities.swift, YalaWidgets/Services/WidgetDataService.swift, YalaWidgets/YalaWidgetsBundle.swift, YalaWidgets/Resources/, YalaTests/WidgetPresupuestosYPagos/, tickets/done/widgets-recorte-presupuestos-pagos-y-galeria.md
depende: Yala/widgets-recorte-gastos-y-saldo
---

## Contexto

Cuánto me queda y qué me toca pagar son las preguntas más útiles de un vistazo y hoy no tienen tamaño pequeño. Con esto la galería queda en los 8 widgets aprobados.

Sale de la auditoría de los widgets de iOS (card YAL-680, PR #1656): `docs/auditorias/2026-12-21-widgets-widgetkit/README.md` (y `propuesta.html`, con las maquetas de los ocho; versión visual: https://claude.ai/artifact/BB2t3mUn3jgPQs5uuvTap1). Léela antes de tocar nada. Si el PR #1656 todavía no entró en `2.4`, está en la rama `encargo/2026-12-22-auditoria-widgets-widgetkit-propuesta`: léela con `git show`, no esperes el merge.

El 22-dic-2026 Jürgen aprobó en esa card las cinco recomendaciones: 1B, de 15 a 8 widgets con «Registrar» primero; 2A, los de la pantalla bloqueada pasan a ser un tamaño más de su widget; 3A, quitar la tarjeta en vivo de presupuesto y dejar la notificación (sustituye lo aprobado el 8-dic para esa tarjeta); 4A, los widgets obedecen al ojo de ocultar montos; 5A, medir qué widgets hay puestos, en la misma versión del recorte. Condición suya: antes de construir, probar en la pantalla bloqueada y en un iPhone real que un widget oculto de la galería sigue al día.

Decisión posterior (22-dic-2026, opción A de Jürgen): la prueba previa (`prueba-retiro-iphone.md`) dio «NO PASA», porque en iOS los widgets retirados siguen ofreciéndose (en la pantalla de inicio pasan a «Otro», y en la galería de la pantalla bloqueada salen igual que antes). Por eso Jürgen eligió la opción A: recortar solo la pantalla de inicio, de 15 a 8, y dejar intactos los 4 widgets actuales de pantalla bloqueada, sin agregar, duplicar ni ocultar ninguno de ellos. Esto reemplaza la parte 2A; 1B, 3A, 4A y 5A siguen como se aprobaron.

Los ocho que quedan: Registrar, Saldo, Presupuestos, Gastos, En qué gastas, Pagos planificados, Grupos y Resumen del mes. Los retirados de la pantalla de inicio se OCULTAN de esa galería con `disfavoredLocations` (solo en la pantalla de inicio; los de pantalla bloqueada quedan como están); no se borran ni se dejan sin tamaños, porque a quien ya los tiene puestos se le congelarían con una cifra vieja.

## Qué se pide

1. **Puerta de entrada (opción A).** La prueba previa en `docs/auditorias/2026-12-21-widgets-widgetkit/prueba-retiro-iphone.md` dio «NO PASA» porque en iOS los widgets retirados siguen en «Otro» y en la galería de pantalla bloqueada; por eso Jürgen eligió la opción A: recortar solo la pantalla de inicio, de 15 a 8, y dejar intactos los 4 widgets actuales de pantalla bloqueada. No hace falta que diga «PASA»: esta pieza ya tiene luz verde para ejecutarse bajo la opción A. Oculta widgets retirados solo en la galería de la pantalla de inicio; no ocultes, agregues ni cambies ningún widget de la pantalla bloqueada.
2. **Presupuestos** pequeño: un solo presupuesto, el que eliges o, si no eliges, el que va más justo. **Pagos planificados** pequeño: el próximo pago. Los dos según la maqueta. Mediano y grande siguen igual, con «Ya lo pagué».
3. **Pantalla bloqueada: sin cambios.** No agregues tamaños de pantalla bloqueada a Presupuestos ni a Pagos planificados, y no ocultes ni cambies «Presupuesto» y «Próximo pago» como widgets aparte de la pantalla bloqueada: los 4 widgets de pantalla bloqueada actuales quedan como hoy (opción A).
4. Cierre de la galería de la pantalla de inicio: quedan ocho widgets y 19 páginas de pantalla de inicio en el orden de las maquetas, con Registrar primero. Los datos de ejemplo cuadran entre sí (hoy el saldo dice 12,500 en uno y 12,480 en otro, y los gastos 3,250 y 4,000) y ningún widget se llama de dos formas.
5. Busca en la app y en sus ayudas (tutoriales, preguntas frecuentes) menciones a widgets retirados o con nombre viejo. Si el arreglo es solo de texto, amplía el `toca:` y corrígelo; si es más, déjalo en «Encontrado».
6. Antes de diseñar, usa Mobbin como referencia (si el conector pide iniciar sesión, usa las referencias ya recogidas en la auditoría y anótalo) y mira `~/Claude/referencias-ui/README.md`. La guía visual son las maquetas aprobadas de la auditoría.
7. Pruebas en `YalaTests/WidgetPresupuestosYPagos/`, incluida una que fije qué ocho widgets se ofrecen en la pantalla de inicio y su orden, y que los widgets de pantalla bloqueada siguen siendo los cuatro de hoy. Capturas de la galería completa, antes y después. Si el PR de la pieza anterior sigue abierto y necesitas su código, parte de su rama y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

## Qué NO hay que tocar

- Grupos y Resumen del mes, salvo su dato de ejemplo. Los tres botones del Centro de Control. Todos los widgets de la pantalla bloqueada (los cuatro actuales), incluidos `AccessoryWidgets.swift`: no se tocan.
- No borres el código de los que se ocultan.
- Solo se escriben los archivos de `toca:` y los índices generados que exige el cierre.

## Cómo se sabe que está bien

La galería de la pantalla de inicio ofrece exactamente ocho widgets, Registrar primero, con los pequeños nuevos; la pantalla bloqueada ofrece exactamente los mismos cuatro widgets que antes; los ejemplos cuadran y los retirados ya puestos siguen al día. Pruebas en verde.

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

> Resueltas en autónomo (semi, sin nadie delante): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: dos vistas, el orden de la galería, textos y pruebas.
Por qué: los tamaños mediano y grande no cambian. Alternativa descartada: partir la galería en otra pieza; dejaría un orden a medias.

**D2 · ¿Cómo se elige el del pequeño?** → En «Personalizado», el pequeño ofrece un solo presupuesto o pago; los demás siguen con su lista.
Por qué: elegir varios donde cabe uno no haría nada. Alternativa descartada: usar el primero de la lista, que no se explica solo.

**D3 · ¿Qué pasa si lo elegido se borró?** → Vuelve a lo automático, como en mediano y grande.
Por qué: es la regla que ya existe. Alternativa descartada: un aviso de «ya no existe».

**D4 · ¿Qué pago es «el próximo»?** → El primero que no se haya marcado ya con «Ya lo pagué» desde otro widget; si todos lo están, el primero con «Pagado».
Por qué: el pequeño solo tiene un sitio. Alternativa descartada: dejar ahí el ya pagado hasta que se abra la app.

**D5 · ¿Lleva «Ya lo pagué» el pequeño?** → No; al tocarlo abre Pagos planificados.
Por qué: la maqueta no lo dibuja y el encargo lo menciona solo para mediano y grande. Alternativa descartada: apretar el botón en el pequeño.

**D6 · ¿Qué se tiñe en modo tintado?** → En Presupuestos, la barra; en Pagos, la cifra.
Por qué: una sola cosa por widget (`widgets.md`). Alternativa descartada: teñir cifra y barra.

**D7 · ¿Cuáles son las cifras de ejemplo?** → Las de Gastos y En qué gastas (3,250 gastados, 5,000 ingresos, neto 1,750); Saldo, Presupuestos, Resumen y Registrar se ajustan a ellas.
Por qué: ya están en dos piezas aprobadas. Alternativa descartada: inventar un juego nuevo. Obliga a tocar los ejemplos de BalanceWidget, MonthSummaryWidget y LatestRecordsWidget, fuera de `toca:` pero pedido en el punto 4.

**D8 · ¿La ayuda «¿Cómo pongo un widget?»?** → Se corrige en los 16 idiomas: nombraba «últimos registros».
Por qué: es solo texto, y el encargo lo permite. Alternativa descartada: dejarlo en «Encontrado».

**D9 · ¿El banco de capturas?** → Se usa una copia fuera del repo con los tamaños nuevos.
Por qué: `qa/widget-render/` no está en `toca:`. Alternativa descartada: ampliar el del repo aquí; va a «Encontrado».
