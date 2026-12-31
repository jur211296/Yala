Yala
# Llevar al iPhone el gasto por comercio y por cuenta en Distribución
---
card: YAL-886
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-estadisticas-reportes
toca: Yala/App/Views/Statistics/CategoriesTabView.swift, Yala/App/Views/Statistics/TrendsTabView.swift, YalaTests/Paridad4GastoComercio/, tickets/backlog/2026-12-29-paridad-a-la-app-estadisticas-panel-y-grupos-1.md, tickets/done/2026-12-29-paridad-a-la-app-estadisticas-panel-y-grupos-1.md
---

## Contexto

Escrito el 2026-12-29 19:05 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas, también cosas que hoy solo se pueden hacer en la web. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la cuarta ola: lo que pasa de la web al iPhone. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Estadísticas y Reportes: filtros de la Comparativa y detalles en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

### Ajuste del 29-dic-2026, 19:50 (hora de Lima): tocar gráficas queda pendiente

Jürgen todavía no eligió cómo se exploran los gastos tocando las gráficas. El comportamiento al tocar una gráfica, entre **resaltar, filtrar y bajar de nivel**, **NO se implementa ni se cambia en este encargo**, ni en la web ni en el iPhone: queda para la implementación de la propuesta que Jürgen elija entre A, B y D. Esto incluye las filas y leyendas equivalentes de esas gráficas en Panel, Distribución y Estadísticas. Conserva lo que existe hoy.

**Este encargo hace todo lo demás.** Este ajuste manda sobre cualquier indicación distinta de los tickets de este encargo.

- EST-43: sí puedes añadir el reparto por comercio y por cuenta a Distribución del iPhone. No añadas a ese reparto una acción nueva al tocar, aunque en la web tocar un comercio o una cuenta abra sus registros.
- EST-44 y EST-45 siguen siendo solo propuestas. Si describes en ellas qué pasa al tocar, déjalo subordinado a la propuesta que Jürgen elija.

Los puntos aplazados por este ajuste no requieren preguntar ni frenan la entrega, y no se les escriben pruebas que fijen un comportamiento nuevo. Anota en la resolución de tu ticket, en el PR y en el resumen de cierre qué partes quedaron aplazadas para la implementación de la propuesta elegida; el resto de los criterios de cierre sigue igual.


1. Revisa en el iPhone cada diferencia de estos tickets, con el ejemplo y la prueba de cierre de cada una:

   - `tickets/backlog/2026-12-29-paridad-a-la-app-estadisticas-panel-y-grupos-1.md` — **¿Lo llevamos al iPhone? Estadísticas, Panel y grupos (1 de 4)**. Hoy solo en la web: qué movió tu gasto, seis meses por fila, «Recordar» y anular invitaciones. (EST-43, EST-44, EST-45)

   Antes de editar, comprueba en el código actual si alguna ya quedó hecha por otro cambio; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

   - **Implementa** EST-43 (repartir por comercio y por cuenta en Distribución): Jürgen aprobó que el gasto por comercio pase primero al iPhone. Lleva también el reparto por cuenta, que va en la misma lista.
   - **Propón, no implementes** EST-44 (ver ingresos y gastos juntos) y EST-45 (calendario «Día a día»): Jürgen todavía no decidió llevarlos al iPhone, y el ticket dice que mezclar ingresos y gastos puede confundir. Para cada una deja 2 o 3 opciones con Mobbin como referencia y tu recomendación, o la recomendación de no llevarla.

   - Entrega final de las propuestas: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. Enlázalo en el PR y en el cierre.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden a tus arreglos y no contradigas ninguna:

   1. La web pide permiso antes de usar Yala IA, con el mismo permiso guardado en la cuenta.
   2. Los límites del plan gratis (cuentas y presupuestos) son iguales en la web que en el iPhone.
   3. La prueba gratis sigue una sola regla, contada en la cuenta y no en cada aparato: la de la web.
   4. La Comparativa corta en hoy en todas partes.
   5. Las devoluciones restan en los gráficos por categoría, en los dos lados.
   6. Eliminar un pago planificado no borra sus registros.
   7. En la conciliación viene elegido el monto del banco, en los dos lados.
   8. «Tu gasto del mes» cuenta hasta hoy.
   9. El ojo tapa todos los montos.
   10. Con «Solo gastos», la tarjeta de saldo se oculta en los dos lados.
   11. ⌘K abre la búsqueda en los dos lados.
   12. A la app pasan primero importar eligiendo columnas y el gasto por comercio.


3. **Preguntar, no saltar.** No te saltes ninguna diferencia ni ticket. Si algo no queda claro entre implementar y proponer, trátalo como propuesta y déjalo en el artifact. Si hace falta una decisión de producto fuera de eso, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Si hace falta SQL, escríbelo con su rollback y su prueba, con un nombre libre desde `web9_10` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos, y que no lo use otra sesión de estas olas. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción. La app no debe romperse si el SQL todavía no está aplicado.
   - No cambies la web salvo que una diferencia lo pida expresamente.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas del iPhone en `YalaTests/Paridad4GastoComercio/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve a `tickets/done/` con `git mv` solo los tickets de esta lista cuyas diferencias quedaron todas implementadas o descartadas por una decisión ya tomada, pon `status: done` y agrega una breve resolución; si alguna diferencia queda como propuesta para que Jürgen elija, deja ese ticket en `tickets/backlog/` y anota en él qué se implementó y qué quedó propuesto. Abre un solo PR hacia `2.4` con `Part of YAL-886` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada diferencia implementada da en el iPhone el mismo resultado que en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos que cambian.
- Cada diferencia no decidida tiene su propuesta en el artifact visual, con opciones y recomendación, y no se implementó.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo quedaron en `tickets/done/` o, si tienen propuestas pendientes, en `tickets/backlog/` con su nota, y el PR hacia `2.4` quedó abierto. La card es YAL-886.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe todo en un PR?** → Sí: EST-43 implementado, y EST-44 y EST-45 solo como propuesta visual.
Por qué: el código es un cálculo, una lista y un selector. Alternativa descartada: partirlo en dos encargos; las propuestas no tocan código.

**D2 · ¿Qué filtros respeta el reparto por comercio y por cuenta?** → Todos, también lo elegido en categoría y subcategoría.
Por qué: es lo que hace la web. Alternativa descartada: el criterio de las tartas del iPhone (ven todo y atenúan); en una fila de comercio no hay nada que atenuar por categoría.

**D3 · ¿Una tarjeta con varias divisas es una fila o varias?** → Una, la de su cuenta principal.
Por qué: así suma la web. Alternativa descartada: una fila por línea, como «Tu gasto del mes» del iPhone; daría cifras distintas a las de la web.

**D4 · ¿Qué hace tocar una fila?** → Nada, y no lleva flecha ni aspecto de botón.
Por qué: el toque espera la propuesta A, B o D que elija Jürgen. Alternativa descartada: abrir Registros, como la web.

**D5 · ¿Cómo se elige entre cuatro listas?** → Chips con icono y nombre, en su línea bajo el título, que se desplazan si no caben.
Por qué: cuatro círculos sin nombre no se distinguen y le quitan sitio al título en un iPhone SE. Alternativa descartada: conservar los círculos y sumar dos.

**D6 · ¿Qué pasa con el bloqueo de «Categorías» al filtrar una categoría o ver ingresos?** → Sigue, y solo saca de «Categorías»; Comercio y Cuenta quedan disponibles.
Por qué: «qué comercios hay dentro de Comida» es justo la pregunta útil. Alternativa descartada: devolver siempre a Subcategorías.

**D7 · ¿Qué se lee bajo una fila en negativo?** → «Devoluciones» en vez del porcentaje, como en la web.
Por qué: es el mismo resultado; «0 % del gasto» no explica un importe negativo. Las listas de Categorías y Subcategorías no cambian.

**D8 · ¿EST-44 y EST-45?** → Un artifact con 3 opciones de cada una, referencias y recomendación. Sin código.
Por qué: lo pide el encargo.
