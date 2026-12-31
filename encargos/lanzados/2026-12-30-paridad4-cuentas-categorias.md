Yala
# Cuentas y categorías de la web: qué llevar al iPhone
---
card: YAL-888
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-cuentas, Yala/paridad2-categorias, Yala/paridad2-plan-gratis
toca: Yala/App/Logic/Conciliador/ConciliadorModelo.swift, Yala/App/ViewModels/CategoriesSettingsListViewModel.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift, Yala/App/Views/Categories/CategoryDetailView.swift, Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift, Yala/App/Views/Tags/TagFormView.swift, YalaTests/Paridad4CuentasCategorias/, tickets/backlog/2026-12-29-paridad-a-la-app-cuentas-y-planes-1.md, tickets/done/2026-12-29-paridad-a-la-app-cuentas-y-planes-1.md
---

## Contexto

Escrito el 2026-12-29 19:05 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas, también cosas que hoy solo se pueden hacer en la web. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la cuarta ola: lo que pasa de la web al iPhone. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Cuentas y tarjetas: orden, formulario, detalle y varias monedas en la web», «Completar categorías y etiquetas en la web», «Aplicar en la web las mismas reglas del plan gratis». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Revisa en el iPhone cada diferencia de estos tickets, con el ejemplo y la prueba de cierre de cada una:

   - `tickets/backlog/2026-12-29-paridad-a-la-app-cuentas-y-planes-1.md` — **¿Lo llevamos al iPhone? Cuentas y planificación (1 de 3)**. Hoy solo en la web: el total de tus presupuestos, el costo de tus suscripciones, abrir los registros de una cuenta. (CTA-11, CTA-40, CTA-42, CTA-53, CTA-61)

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

6. **Pruebas.** Escribe las pruebas nuevas del iPhone en `YalaTests/Paridad4CuentasCategorias/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve a `tickets/done/` con `git mv` solo los tickets de esta lista cuyas diferencias quedaron todas implementadas o descartadas por una decisión ya tomada, pon `status: done` y agrega una breve resolución; si alguna diferencia queda como propuesta para que Jürgen elija, deja ese ticket en `tickets/backlog/` y anota en él qué se implementó y qué quedó propuesto. Abre un solo PR hacia `2.4` con `Part of YAL-888` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada diferencia implementada da en el iPhone el mismo resultado que en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos que cambian.
- Cada diferencia no decidida tiene su propuesta en el artifact visual, con opciones y recomendación, y no se implementó.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo quedaron en `tickets/done/` o, si tienen propuestas pendientes, en `tickets/backlog/` con su nota, y el PR hacia `2.4` quedó abierto. La card es YAL-888.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno). Ninguna es vital. Se discuten en el PR.

**D1 · ¿Qué se implementa y qué se propone?** → CTA-40, CTA-42, CTA-53 y CTA-61 se implementan: cada una añade una acción o un dato a una pantalla que ya existe. CTA-11 (pegar el texto en la conciliación) va a propuesta: el ticket la marca como decisión y pide un paso nuevo. Medido en `7794f97bce`: ninguna de las cinco estaba ya hecha.

**D2 · CTA-40, ¿qué abre «Ver todos los registros»?** → Registros con la cuenta y el período de la hoja. En una tarjeta con varias divisas, la principal lleva también sus líneas (la regla del filtro que ya usa «Filtrar por esta cuenta»); con una línea elegida, solo esa. No sale si la cuenta está excluida, porque Registros no la enseña, ni sin registros. Alternativa descartada: llevar a Registros sin filtro.

**D3 · CTA-40, editar desde ahí** → El registro se abre en la ficha de siempre y «Editar» la cambia por el editor, igual que en el Panel.

**D4 · CTA-42, ¿dónde va la línea?** → Bajo la tarjeta y su saldo, en el sitio del estado de cuenta, solo para leer. Sale si la cuenta tiene TREA o vencimiento, y lee la principal, como la web. Los textos salen de la tabla de Metas, que ya los tiene en los 16 idiomas.

**D5 · CTA-53, ¿cómo se elige?** → Un selector Gasto / Ingreso en «Detalles» de «Nueva categoría», con Gasto elegido, y la misma nota de la web: después no se cambia. Las subcategorías de un ingreso se guardan sin necesidad. Alternativa descartada: preguntar antes de abrir la pantalla, que añade un paso a quien crea un gasto.

**D6 · CTA-61, ¿dónde y con qué texto?** → «Ver en Registros», el texto que la app ya usa en el detalle de categoría de Estadísticas, dentro del detalle de categoría y del de etiqueta. Alternativa descartada: que tocar la fila abra los registros, como en la web, porque cambia lo que hace hoy el toque.

**D7 · CTA-61, el período** → Todo el tiempo, como la web. Queda puesto en la app, como ya pasa al ir a Registros desde el Flujo de caja. Con cambios sin guardar, pregunta antes de descartarlos.

**D8 · ¿Desde Ajustes, qué pasa con Ajustes?** → Se cierra entero y se abre Registros. Donde no hay a dónde ir (categorías abiertas desde el chat de Yala IA, o la app en «Solo grupos») el botón no sale.

**D9 · ¿SQL o despliegue?** → Nada.
