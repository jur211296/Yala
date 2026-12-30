Yala
# Propuestas: devoluciones dentro de un gasto que pagaste por otros
---
card: YAL-914
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: docs/propuestas/2026-12-30-devoluciones-de-gasto/, tickets/backlog/implementar-devoluciones-de-gasto.md, tickets/done/maquetas-devoluciones-de-gasto.md
---

## Contexto

Encargo escrito el 30-dic-2026 a las 08:51 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4. Card YAL-914.

Jürgen pidió el 30-dic-2026 a las 08:48 (hora de Lima), textualmente:

> Ayer yo hice una compra de delivery en la casa porque vino gente y yo pagué. Yo pagué el total, imagínate, de cien soles, pero solo quince soles eran míos. Pero mi gasto de tarjeta fue cien soles. Y de ahí voy a recibir diferentes yape de todos por el monto restante, que sería ochenta y cinco soles. Si yo registro los cien soles como un gasto de supermercado, puede parecer que he comido cien soles y he gastado cien soles, lo cual sería erróneo. Y además tendría que meter todos esos yapes como ingresos, pero realmente no son ingresos, son como devoluciones de un gasto. Quiero pensar cómo podemos hacer para que yo meta el gasto completo, por ejemplo los cien, y luego, conforme van llegando los yapes, yo pueda meterlos como un ingreso especial que se mete en la bolsa de ese gasto. Aparecen por separado los registros, pero de ese gasto de cien soles solo el restante que no tenga ingreso extraordinario de devolución aparece en mis categorías de supermercados o delivery, por ejemplo. Lo que yo estaba haciendo era alterar el registro de cien y ponerle quince, y tener que meter la plata que me yapean a mi tarjeta de crédito, y es una huevada. La idea es que la app pueda hacer cualquier cosa. Estamos avanzando la sesión para una propuesta primera en la cola y ver cómo podemos implementar esto en dos punto cuatro.

Esta sesión solo prepara propuestas de diseño y producto. **NO implementes nada en la app.** Jürgen elige primero.

## Qué se pide

1. **Revisa qué existe hoy en la 2.4 que se parezca a esto**, en el código y en `tickets/`, teniendo en cuenta también los PR abiertos de la 2.4:
   - reembolsos y devoluciones, que ya restan en las gráficas de categorías (decisión de paridad del 29-dic);
   - gastos compartidos y grupos;
   - «Dividir una boleta»;
   - préstamos con personas;
   - transferencias y ajustes;
   - la Bandeja, con los yapes que llegan por aviso o correo.
   Explica qué se puede reusar y qué falta, para no duplicar funciones.
2. **Propón 2 o 3 opciones (A, B, C)** realmente distintas entre sí, con la recomendada marcada y el motivo. Todas deben servir sin obligar a crear un grupo, y cada una debe responder:
   - cómo se asocia una devolución a un gasto, sea al llegar el yape, desde la Bandeja o desde el gasto;
   - cómo se ve el gasto con lo que ya le devolvieron y lo que falta;
   - qué cuentan las categorías, el Panel, Estadísticas y los presupuestos (solo lo neto): las devoluciones no cuentan como ingresos;
   - cómo queda el saldo de la cuenta o la tarjeta: el gasto completo sale de la tarjeta y cada yape entra a la cuenta donde llegó;
   - qué pasa si devuelven de más o de menos;
   - qué pasa si se borra el gasto o la devolución;
   - cómo se relaciona con anotar quién debe cuánto, por ejemplo marcar al registrar el gasto que «S/ 85 me los deben devolver», y qué cuenta la categoría antes de que lleguen las devoluciones;
   - la web, que debe tener paridad o al menos no romperse;
   - la sincronización y los datos (CloudKit y Supabase, si aplica), incluida la convivencia con versiones anteriores de la app;
   - la IA y el chat de Yala.
   Considera también, dentro de cada opción, qué pasa si la devolución llega en otro mes o en otra moneda.
3. **Entregable:** un artifact visual de Claude, interactivo, claro y fiel, donde Jürgen pueda probar las opciones y elegir una. Usa los componentes reales de la app (`Yala/App/DesignSystem/` y las vistas actuales) y capturas reales del simulador con datos de muestra. Recorre el mismo ejemplo de S/ 100.
   - **Mobbin es referencia obligatoria** para este diseño. Usa el conector Mobbin e incluye en el artifact las referencias, con su enlace, la app de origen y qué tomas de cada una.
   - **Revisa cada imagen y cada estado importante**, uno por uno, en iPhone y en escritorio: no debe haber textos encimados o cortados ni capturas que no sean fieles a la app. Corrige lo que encuentres antes de entregar.
   - Nada de Markdown ni PDF como entrega para Jürgen.
   - Enlaza el artifact en el PR y en el cierre.
   - Usa lenguaje de usuario, en español neutro latinoamericano, sin jerga técnica. Los detalles de sincronización y datos explícalos en palabras simples.
   - Guarda la copia del artifact y las capturas en `docs/propuestas/2026-12-30-devoluciones-de-gasto/`. Como referencia de formato puedes mirar `docs/propuestas/2026-12-29-drill-through-distribucion/`.
   - Deja un ticket de implementación en `tickets/backlog/implementar-devoluciones-de-gasto.md`, con la opción recomendada y las piezas partidas en encargos de unas 2 horas, indicando los archivos de cada pieza, para que entre en la 2.4. Déjalo en backlog y no lo encoles.
4. **NO implementes nada en la app.** Jürgen elige primero.

## Reglas de trabajo

- Se permite un segundo simulador, con tope de 2 en la Max y 1 en la Mini. Usa solo datos de muestra. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila una vez con `xcodebuild -jobs 2` sin simulador encendido; después enciende el simulador y captura. No solapes compilación, simulador y pruebas de interfaz.
- Abre un solo PR hacia `2.4` con `Part of YAL-914` y el enlace al artifact en el cuerpo; déjalo en integración automática. No esperes el CI ni a otro PR: actualiza tu rama sobre la base una sola vez antes de abrirlo.
- Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).
- **Preguntar, no saltar.** Si algo del encargo no se puede hacer o hay que decidir algo de producto, pregunta con `preguntar-bot`, dando 2 o 3 opciones y tu recomendación; no lo saltes ni lo asumas.

## Qué NO hay que tocar

- El código de la app iOS, la web, `gateway/`, `mcp/`, las pruebas existentes, las bases de datos y cualquier ruta fuera del `toca`.
- No despliegues nada, no encoles la implementación y no uses datos reales de usuarios en las capturas.

## Cómo se sabe que está bien

- El artifact permite cambiar entre las 2 o 3 opciones, probar el ejemplo de S/ 100 con varias devoluciones y ver qué queda en la categoría, en la tarjeta y en la cuenta donde llegan los yapes.
- El artifact explica qué existe hoy, qué se reusa y qué falta; cada opción responde todos los puntos del apartado 2, y la recomendada está marcada.
- El artifact cita las referencias de Mobbin, usa componentes reales y capturas reales del simulador, y todas las imágenes fueron revisadas sin textos encimados.
- El PR hacia `2.4` y el cierre enlazan el artifact; el PR solo cambia las rutas del `toca`, no implementa nada en la app, y el ticket de implementación queda en `tickets/backlog/` sin encolar.

## Cierre

Escribe la nota de cierre en `tickets/done/maquetas-devoluciones-de-gasto.md` con el enlace al artifact, la propuesta recomendada y la ruta del ticket de implementación. Cierra la card YAL-914 con `tablero cerrar --evidencia <carpeta>`, enlazando el PR y el artifact.

El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Al cerrar, apaga y limpia los simuladores que usaste y borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en semi: las recomendaciones se dan por buenas salvo la D1, preguntada al bot. Se discuten en el PR.

**D1 · Mobbin no estaba conectado en esta sesión** → contestado: el bot buscó con su conector y pasó 8 pantallas con su enlace.
Por qué: es obligatorio en el encargo y un acceso no se rodea. Alternativa descartada: cambiarlo por otra galería.

**D2 · En qué se diferencian las opciones** → en qué cuenta la categoría mientras el dinero no llega y en a quién se le
apunta: A «La bolsa del gasto» (cuenta lo que no ha vuelto), B «Lo mío desde el principio» (cuenta tu parte y el resto queda
por recibir), C «Por persona» (convierte el gasto en compartido y cada yape salda a alguien).
Por qué: son tres respuestas distintas a la pregunta de Jürgen. Alternativa descartada: tres diseños de la misma regla.

**D3 · Recomendada** → A. Por qué: es lo que él describió (el gasto entero, los yapes dentro, solo cuenta el resto), no pide
nombres ni cálculos y nunca enseña menos de lo que de verdad falta. Alternativa descartada: B de fábrica, porque da por
devuelto un dinero que aún no llega.

**D4 · Devolución en otro mes** → la categoría baja en el mes del gasto y la cuenta sube el día que llega.
Por qué: si no, enero sale con menos gasto del real y diciembre se queda inflado. Alternativa descartada: contarla en el mes en que llega
(es lo que haría una versión anterior de la app).

**D5 · Tipo de entrega** → página propia publicada desde archivos, con el formato de la propuesta del 29-dic que el encargo
da de referencia, no el lienzo de Design. Por qué: la maqueta calcula cifras y el lienzo no.

**D6 · Tamaño** → un solo PR de documentos; la construcción queda partida en piezas dentro del ticket, sin encolar.

**D7 · Artifact privado** → se queda privado. Por qué: la organización de claude.ai solo ofrece «personas invitadas» o «toda
la organización». Alternativa descartada: abrirlo a toda la organización, que nadie pidió.

**Decisiones de Jürgen de hoy.** 08:48 (devoluciones dentro del gasto): es este encargo y su ticket. 08:46 (seis arreglos de
fluidez en dos sesiones): no toca aquí; ya están en la cola como YAL-912 y YAL-913.
