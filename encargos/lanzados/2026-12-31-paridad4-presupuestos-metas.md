Yala
# Presupuestos y metas de la web: qué llevar al iPhone
---
card: YAL-889
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/Views/Planning/BudgetChartsView.swift, Yala/App/Views/Planning/BudgetDetailView.swift, Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/Planning/Metas24/MetaDetailView.swift, Yala/App/Views/Planning/Metas24/MetaEditorView.swift, Yala/App/Views/Planning/Metas24/MetasListView.swift, YalaTests/Paridad4PresupuestosMetas/, tickets/backlog/2026-12-29-paridad-a-la-app-cuentas-y-planes-2.md, tickets/done/2026-12-29-paridad-a-la-app-cuentas-y-planes-2.md
---

## Contexto

Escrito el 2026-12-29 19:05 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas, también cosas que hoy solo se pueden hacer en la web. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la cuarta ola: lo que pasa de la web al iPhone. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Revisa en el iPhone cada diferencia de estos tickets, con el ejemplo y la prueba de cierre de cada una:

   - `tickets/backlog/2026-12-29-paridad-a-la-app-cuentas-y-planes-2.md` — **¿Lo llevamos al iPhone? Cuentas y planificación (2 de 3)**. Hoy solo en la web: el total de tus presupuestos, el costo de tus suscripciones, abrir los registros de una cuenta. (PRE-20, PRE-21, PRE-34, PRE-45, PRE-46, PRE-50)

   Antes de editar, comprueba en el código actual si alguna ya quedó hecha por otro cambio; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

   - Jürgen decidió que a la app pasan primero importar eligiendo columnas y el gasto por comercio; esas dos van en otras sesiones de esta ola. Para las diferencias de este encargo todavía no decidió cuáles lleva al iPhone.
   - **Implementa** solo las diferencias que sean un dato o una acción que falta y que se puedan añadir siguiendo el diseño que ya tiene esa pantalla del iPhone, sin cambiar su estructura.
   - **Propón, no implementes** las que pidan una pantalla, vista o flujo nuevo en el iPhone, o que el ticket marque como decisión de producto. Para cada una deja 2 o 3 opciones con Mobbin como referencia y tu recomendación, incluida la de no llevarla si no aporta.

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

6. **Pruebas.** Escribe las pruebas nuevas del iPhone en `YalaTests/Paridad4PresupuestosMetas/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve a `tickets/done/` con `git mv` solo los tickets de esta lista cuyas diferencias quedaron todas implementadas o descartadas por una decisión ya tomada, pon `status: done` y agrega una breve resolución; si alguna diferencia queda como propuesta para que Jürgen elija, deja ese ticket en `tickets/backlog/` y anota en él qué se implementó y qué quedó propuesto. Abre un solo PR hacia `2.4` con `Part of YAL-889` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada diferencia implementada da en el iPhone el mismo resultado que en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos que cambian.
- Cada diferencia no decidida tiene su propuesta en el artifact visual, con opciones y recomendación, y no se implementó.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo quedaron en `tickets/done/` o, si tienen propuestas pendientes, en `tickets/backlog/` con su nota, y el PR hacia `2.4` quedó abierto. La card es YAL-889.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe todo en un PR?** → Sí: PRE-20, PRE-21, PRE-34 y PRE-45 implementados; PRE-46 y PRE-50 solo como propuesta visual.
Por qué: son un dato o un toque que falta en pantallas que ya existen. Alternativa descartada: partirlo; las cuatro piezas son pequeñas y comparten área.

**D2 · ¿Dónde van los registros que cuentan (PRE-20)?** → En Gráficas del presupuesto, debajo de «Por categoría».
Por qué: ahí ya se elige el período y la categoría, que son sus filtros, y la web los pone en ese orden. Alternativa descartada: el detalle, que no tiene ni período ni categorías que tocar.

**D3 · ¿Cuándo sale el total (PRE-21)?** → Con las condiciones de la web: dos o más presupuestos con límite, misma divisa, mismo período y todos con categorías elegidas.
Por qué: un presupuesto que cuenta todo el gasto repetiría lo de los demás. Alternativa descartada: sumar siempre; daría una cifra falsa.

**D4 · ¿Las filas pierden los días cuando sale el total?** → No.
Por qué: la web los quita al rediseñar su fila; aquí cambiaría filas que nadie pidió tocar. Alternativa descartada: igualarlas.

**D5 · ¿Qué hace tocar una barra del historial (PRE-34)?** → Cambia el período de Gráficas, sin mover el de la lista, y las seis barras no se desplazan.
Por qué: el historial del iPhone termina en el período de la lista; si se moviera al tocar, la barra se iría de debajo del dedo. Alternativa descartada: terminar en el período elegido, como la web.

**D6 · ¿Qué entra en «Movimientos» de una meta (PRE-45)?** → Agregar, retirar, usar, intereses, lo que salió de la cuenta y lo que entró cada mes.
Por qué: es la lista de la web. Alternativa descartada: solo lo que hizo la persona; la cifra de la meta no se explicaría.

**D7 · ¿PRE-46 (color) y PRE-50 (aviso y «Agregar»)?** → Un artifact con opciones, referencias y recomendación. Sin código.
Por qué: el ticket dice «decidir» y «valorar». El círculo de la meta ya enseña el color en el iPhone; falta en la barra y poder elegirlo.

**D8 · ¿Y si la subcategoría elegida no existe en el período que tocas?** → No filtra: salen todos los registros.
Por qué: una lista vacía parecería que no hubo gasto. Alternativa descartada: quitar la elección; al volver al período anterior habría que elegirla otra vez.

**D9 · ¿El ojo de «Ocultar montos»?** → Tapa también lo nuevo (total, registros y movimientos), por la decisión 9.
Por qué: entró en 2.4 mientras se hacía este encargo. Alternativa descartada: ninguna; la regla ya manda.
