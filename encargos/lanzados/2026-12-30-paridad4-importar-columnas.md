Yala
# Llevar al iPhone importar eligiendo columnas, y revisar la captura de la web
---
card: YAL-885
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-registros-filtros
toca: Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift, Yala/App/Views/Favorites/FavoritesListView.swift, Yala/App/Views/Import/ImportIntroSheet.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/Views/Voice/VoiceRecordingView.swift, Yala/Utils/ImportFileReader.swift, YalaTests/Paridad4ImportarColumnas/, tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md, tickets/done/2026-12-29-paridad-a-la-app-registros-2.md
---

## Contexto

Escrito el 2026-12-29 19:05 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas, también cosas que hoy solo se pueden hacer en la web. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la cuarta ola: lo que pasa de la web al iPhone. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Registros: los mismos filtros y una búsqueda por campo en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Revisa en el iPhone cada diferencia de estos tickets, con el ejemplo y la prueba de cierre de cada una:

   - `tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md` — **¿Lo llevamos al iPhone? Registros y captura (2 de 2)**. Hoy solo en la web: buscar dentro de Registros, filtrar transferencias, elegir columnas al importar, sumar en el monto. (REG-58, NUEVO-15, NUEVO-36, NUEVO-49, NUEVO-58)

   Antes de editar, comprueba en el código actual si alguna ya quedó hecha por otro cambio; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

   - **Implementa** REG-58 (importar eligiendo qué columna es cada dato): Jürgen aprobó que pase primero al iPhone.
   - **Propón, no implementes** NUEVO-15, NUEVO-36, NUEVO-49 y NUEVO-58: son funciones de la web que Jürgen todavía no decidió llevar al iPhone, y cambian pantallas del iPhone. Para cada una deja 2 o 3 opciones de diseño con Mobbin como referencia y tu recomendación.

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

6. **Pruebas.** Escribe las pruebas nuevas del iPhone en `YalaTests/Paridad4ImportarColumnas/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve a `tickets/done/` con `git mv` solo los tickets de esta lista cuyas diferencias quedaron todas implementadas o descartadas por una decisión ya tomada, pon `status: done` y agrega una breve resolución; si alguna diferencia queda como propuesta para que Jürgen elija, deja ese ticket en `tickets/backlog/` y anota en él qué se implementó y qué quedó propuesto. Abre un solo PR hacia `2.4` con `Part of YAL-885` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada diferencia implementada da en el iPhone el mismo resultado que en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos que cambian.
- Cada diferencia no decidida tiene su propuesta en el artifact visual, con opciones y recomendación, y no se implementó.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo quedaron en `tickets/done/` o, si tienen propuestas pendientes, en `tickets/backlog/` con su nota, y el PR hacia `2.4` quedó abierto. La card es YAL-885.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (semi): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: solo REG-58 es código; lo demás son propuestas.
Por qué: el paso nuevo toca el lector, la hoja de Importar y una pantalla. Alternativa descartada: partir la lectura y la pantalla, porque una sin la otra no cambia nada para la persona.

**D2 · ¿Alguna diferencia ya estaba hecha?** → No. El lector de la app sigue exigiendo cinco nombres fijos en inglés.
Por qué: leído en `ImportHeader.map` sobre `f88fa9ba6`. Alternativa descartada: fiarse del ticket.

**D3 · ¿El paso sale siempre o solo si no se reconocen los nombres?** → Siempre, con todo ya elegido, como en la web.
Por qué: el encargo pide el mismo resultado en los dos lados, y así también se puede corregir una columna mal nombrada. Alternativa descartada: saltarlo con los archivos de Yala; ahorra un toque y crea otra diferencia.

**D4 · ¿Qué es obligatorio?** → La fecha y el monto. Sin moneda, la fila toma la de la cuenta elegida; sin categoría, entra sin categoría.
Por qué: es la regla de la web y la decisión de REG-56. Alternativa descartada: seguir pidiendo moneda y categoría, que un extracto no trae.

**D5 · ¿Qué hace un tipo de banco («Cargo», «Abono»)?** → Pone el signo si los cargos vienen en positivo; si no se entiende, no deja la fila fuera. La columna `kind` de Yala sigue como estaba.
Por qué: regla `respetaElSigno` de la web. Alternativa descartada: rechazar la fila, como hoy con `kind`.

**D6 · ¿Cómo se eligen las columnas?** → Una hoja con una fila por dato, un menú con las columnas del archivo y un ejemplo debajo. Elegir una columna la suelta de donde estaba.
Por qué: el ejemplo deja comprobar la elección sin abrir el archivo. Alternativa descartada: una tabla con cabeceras tocables, que en el iPhone obliga a desplazarse de lado.

**D7 · ¿Y crear una cuenta desde un Excel (otro flujo)?** → No se toca; queda como ticket.
Por qué: REG-58 habla de Importar. Alternativa descartada: aplicarle la sugerencia sin dejar corregirla.

**D8 · ¿SQL o web?** → Ninguno. Todo pasa en el teléfono.
