Yala
# Propuesta E: devolver un gasto desde el ingreso, con buscador completo y «Mi parte»
---
card: YAL-917
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: docs/propuestas/2026-12-30-devoluciones-de-gasto/, tickets/backlog/implementar-devoluciones-de-gasto.md, tickets/done/maquetas-devoluciones-de-gasto-e.md
---

## Contexto

Encargo escrito el 30-dic-2026 a las 10:31 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4. Card YAL-917.

El 29-dic-2026 Jürgen pagó con su Visa un delivery de S/ 100 porque fue gente a su casa. Solo S/ 15 eran suyos; los otros S/ 85 se los van devolviendo por Yape. No quiere que la categoría cuente S/ 100 ni que esos yapes cuenten como ingresos, y tampoco quiere seguir editando el registro para poner S/ 15.

La sesión anterior, «Propuestas: devoluciones dentro de un gasto que pagaste por otros» (card YAL-914, PR #1809, ya en `2.4`), dejó tres opciones: A (la bolsa del gasto), B (lo mío desde el principio) y C (por persona). Están en `docs/propuestas/2026-12-30-devoluciones-de-gasto/` y en el artifact https://claude.ai/artifact/EfMbN5DDncrDLMPZbifAB7. El ticket de construcción es `tickets/backlog/implementar-devoluciones-de-gasto.md`. Léelos primero.

Jürgen respondió el 30-dic-2026 a las 10:29 (hora de Lima), en un dictado:

> No hay mucho que pueda automatizarse como propone la propuesta, porque va a ser difícil identificar los yapes y, sobre todo, si realmente son parte de algún gasto específico. Entonces lo que yo haría es dejar el registro tal cual, no tocarlo, porque siento que añadir ese menú abajo es complicarlo un poco. Cuando lleguen los yapes o se creen manualmente, porque puede ser que no lleguen por correo y se metan a mano, aparecen las subcategorías de ingresos, y debajo puede haber un botón más grande y más llamativo que diga «Devolución de un gasto registrado». Que simplemente aparezca un buscador completo. No quiero algo demasiado básico, porque cada vez que hacemos una pantalla dentro de otra pantalla me haces algo muy básico. Un buscador completo que permita encontrar un registro de ahorita, de hace un mes, de hace dos meses, lo que sea, con flexibilidad en los filtros. Al marcarlo, que aparezca como una subcategoría especial que se llame, no sé, «Devolución dentro de gasto» o el nombre que propongas. Y en ese gasto, que aparezca algún indicador que diga «Mi parte», para saber realmente cuánto gasté, cuál fue el monto total y cuánto me corresponde, que es lo que la categoría o subcategoría va a considerar. Si quieres podemos lanzar otra propuesta más antes de empezar a implementar, si no lo tienes del todo claro.

Esta sesión solo prepara una propuesta de diseño, la **E**, basada exactamente en esa idea. **NO implementes nada en la app.** Jürgen elige primero.

## Qué se pide

1. **Diseña exactamente el flujo que pidió Jürgen:**
   - Al registrar un gasto, todo queda como hoy: el gasto no se toca y no lleva un menú nuevo abajo. Tampoco hay que activar «Me van a devolver» ni indicar de antemano cuánto es de otros.
   - No hay detección automática de yapes ni preguntas de la Bandeja del tipo «¿es devolución de X?». La persona decide siempre.
   - Al crear un ingreso, tanto a mano como al revisar uno de la Bandeja, se muestran sus subcategorías de siempre y debajo un botón grande y llamativo: **«Devolución de un gasto registrado»**.
   - Ese botón abre el buscador. Al elegir un gasto, el ingreso queda marcado con una subcategoría especial y se ven a qué gasto corresponde.
2. **El buscador de gastos NO puede ser básico.** Jürgen lo pidió de forma explícita. Debe ser completo y a pantalla entera, con:
   - búsqueda por texto: comercio, nota y monto;
   - filtros flexibles y combinables por período (hoy, este mes, meses anteriores y rango libre), categoría, cuenta o tarjeta, y monto aproximado;
   - resultados agrupados por fecha, con acceso a todo el historial: gastos de ahorita, de hace un mes, de hace dos meses o de cualquier fecha;
   - sugerencias arriba, solo como ayuda y sin decidir nada: por ejemplo, gastos recientes mayores que el ingreso. Nada queda preseleccionado ni se vincula solo.
   Reusa el buscador y los filtros que ya existen en la app (Registros, Buscar); no inventes componentes nuevos si ya hay uno. Muestra también los filtros activos, cómo quitarlos y qué se ve cuando no hay resultados.
3. **Propón el nombre de la subcategoría especial:** dos o tres candidatos, con el recomendado, por ejemplo «Devolución de gasto». Explica que una devolución no cuenta como ingreso. Considera que hoy ya existen los reembolsos y elige un nombre que no se confunda con ellos.
4. **Diseña el indicador «Mi parte» en el detalle del gasto:** total pagado, devuelto y mi parte, que es lo que cuenta la categoría o subcategoría. Un gasto puede tener varias devoluciones. El indicador solo aparece cuando el gasto tiene devoluciones vinculadas; los demás gastos se ven igual que hoy. Muestra cómo se ve en la lista de Registros, sin recargarla, y cómo se abren las devoluciones asociadas, sin agregar un menú abajo. Aclara la diferencia con el «Mi parte» que ya existe en el menú «···» de Nuevo registro, que hoy guarda solo la parte propia.
5. **Cubre también:**
   - cómo quedan la categoría y la subcategoría, el Panel, Estadísticas y los presupuestos: cuentan mi parte (S/ 100 → S/ 70 → S/ 40 → S/ 15, o con los yapes que sumen S/ 85). Menciona el fallo actual del presupuesto, que suma las devoluciones en lugar de restarlas (card YAL-915);
   - los saldos de la Visa y de la cuenta donde llegó el yape, que reflejan el dinero real: la Visa registra S/ 100 y la cuenta sube con cada yape;
   - qué pasa si devuelven más que el total, si se borra o edita el gasto o la devolución, o si se desvincula una devolución;
   - qué pasa si la devolución llega en otro mes;
   - la web, con paridad: el mismo flujo al crear un ingreso o revisar la Bandeja, el mismo buscador completo y el mismo indicador;
   - la sincronización entre dispositivos y la convivencia con versiones anteriores de la app, reusando la base que ya dejó el ticket.
   Usa el ejemplo real de Jürgen en todo el recorrido: delivery de S/ 100 con la Visa, S/ 15 suyos y S/ 85 en yapes.
6. **Agrega la E al MISMO artifact** (https://claude.ai/artifact/EfMbN5DDncrDLMPZbifAB7) **y a la misma carpeta** (`docs/propuestas/2026-12-30-devoluciones-de-gasto/`), junto a A, B y C. Márcala como la nueva propuesta, hecha según lo que pidió Jürgen, y destaca que es la recomendada ahora. Conserva A, B y C para poder compararlas, y agrega la E a la comparación y al voto. Si no puedes actualizar el mismo artifact, pregunta antes de crear otro.
   Actualiza `tickets/backlog/implementar-devoluciones-de-gasto.md` para que contemple la E como recomendada, indicando qué piezas cambian respecto de A, B y C, y parte la E en piezas de unas 2 horas con sus archivos. Ninguna pieza de la E debe incluir la detección o las preguntas automáticas de la Bandeja ni un menú nuevo en el gasto. Déjalo en backlog, pendiente de la elección de Jürgen, y no lo encoles.
7. **Entregable:** un artifact visual de Claude, interactivo, claro y fiel, donde Jürgen pueda recorrer todo el flujo: registrar el gasto como siempre, crear un ingreso a mano y revisar uno de la Bandeja, abrir el buscador, escribir, combinar filtros, elegir el gasto y ver «Mi parte» y las cifras. La búsqueda y los filtros deben funcionar de verdad en la maqueta, con datos de muestra de distintas fechas, categorías y cuentas.
   - Usa los componentes reales de la app (`Yala/App/DesignSystem/` y las vistas actuales) y capturas reales del simulador con datos de muestra.
   - **Mobbin es referencia obligatoria:** busca con el conector Mobbin buscadores y filtros completos de apps financieras. Incluye en el artifact las referencias, con su enlace, la app de origen y qué tomas de cada una.
   - **Revisa cada imagen y cada estado importante**, uno por uno, en iPhone y en escritorio: no debe haber textos encimados o cortados ni capturas que no sean fieles a la app. Corrige lo que encuentres antes de entregar.
   - Usa lenguaje de usuario, en español neutro latinoamericano, sin jerga técnica.
   - Nada de Markdown ni PDF como entrega para Jürgen.
   - Enlaza el artifact en el PR y en el cierre.
8. **NO implementes nada en la app.** Jürgen elige primero.

## Reglas de trabajo

- Se permite un segundo simulador, con tope de 2. Usa solo datos de muestra. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila una vez con `xcodebuild -jobs 2` sin simulador encendido; después enciende el simulador y captura. No solapes compilación, simulador y pruebas de interfaz.
- Abre un solo PR hacia `2.4` con `Part of YAL-917` y el enlace al artifact en el cuerpo; déjalo en integración automática. No esperes el CI ni a otro PR: actualiza tu rama sobre la base una sola vez antes de abrirlo.
- Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).
- **Preguntar, no saltar.** Si algo del encargo no se puede hacer o hay que decidir algo de producto, pregunta con `preguntar-bot`, dando 2 o 3 opciones y tu recomendación; no lo saltes ni lo asumas.

## Qué NO hay que tocar

- El código de la app iOS, la web, `gateway/`, `mcp/`, las pruebas existentes, las bases de datos y cualquier ruta fuera del `toca`.
- La nota de cierre anterior `tickets/done/maquetas-devoluciones-de-gasto.md`.
- No cambies el estado de la card YAL-914: sigue esperando la elección de Jürgen.
- No despliegues nada, no encoles la implementación y no uses datos reales de usuarios en las capturas.

## Cómo se sabe que está bien

- El mismo artifact muestra A, B, C y la nueva E. En la E se puede recorrer el flujo completo desde un ingreso manual y desde la Bandeja, buscar y filtrar gastos de distintas fechas, y ver que el delivery de S/ 100 termina con «Mi parte» de S/ 15, con los saldos reales y sin sumar los yapes a ingresos.
- El buscador es a pantalla entera y reusa los componentes de Registros y Buscar.
- El artifact propone los nombres de la subcategoría, responde todos los puntos del apartado 5, cita las referencias de Mobbin y usa componentes reales y capturas reales del simulador; todas las imágenes fueron revisadas sin textos encimados.
- El PR hacia `2.4` y el cierre enlazan el artifact; el PR solo cambia las rutas del `toca`, no implementa nada en la app, y el ticket de implementación incluye la E en piezas de unas 2 horas y sigue en `tickets/backlog/` sin encolar.

## Cierre

Escribe la nota de cierre en `tickets/done/maquetas-devoluciones-de-gasto-e.md` con el enlace al artifact y la ruta del ticket de implementación. Cierra la card YAL-917 con `tablero cerrar --evidencia <carpeta>`, enlazando el PR y el artifact.

El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Al cerrar, apaga y limpia los simuladores que usaste y borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen. Termina con `/cerrar-total`.


## Paso 0 — decisiones

> Resueltas en semi: lo menor se decidió sin consultar. Ninguna es vital; todas se pueden cambiar al votar. Se discuten en el PR.

**D1 · Tamaño** → un solo PR de documentos: maqueta, ticket y nota de cierre.
Por qué: no hay código de la app. Alternativa descartada: partir la maqueta; una propuesta a medias no se puede votar.

**D2 · Nombre de la subcategoría especial** → recomiendo «Devolución de gasto». También propongo «Devolución dentro de gasto» y «Me devolvieron».
Por qué: dice de qué es y no se confunde con «Reembolsos», que sigue en Ingresos para lo que devuelve una tienda sin gasto registrado. Alternativa descartada: reusar «Reembolsos»; cuenta como ingreso.

**D3 · Dónde va el botón** → fijo al pie de la hoja Categoría, solo en Ingreso.
Por qué: la hoja abre a media altura; puesto al final de la lista quedaría escondido y Jürgen lo pidió llamativo. Alternativa descartada: una celda más en la cuadrícula.

**D4 · Qué cuenta «Mi parte»** → lo pagado menos lo devuelto: 100, 70, 40, 15, en la fecha del gasto.
Por qué: es lo que describió Jürgen y no exige decir antes cuánto es de otros. Alternativa descartada: pedir la parte propia al registrar (B y C).

**D5 · Elegir el gasto** → un toque lo elige y vuelve al ingreso; no se guarda nada hasta tocar «Guardar».
Por qué: el ingreso ya enseña a qué gasto va y se puede cambiar. Alternativa descartada: marcar y después confirmar; un paso de más.

**D6 · Sugerencias** → tres gastos recientes iguales o mayores que el ingreso, arriba, solo sin texto ni filtros.
Por qué: ayudan sin decidir. Alternativa descartada: puntuarlos con IA o marcarlos; Jürgen no quiere automatizar.

**D7 · Filtro de monto aproximado** → «Cerca de», con un margen de 10 % a cada lado, junto a Mayor a, Menor a y Entre.
Por qué: uno recuerda «como cien soles». Los otros tres ya existen en Filtros. Alternativa descartada: solo «Entre».

**D8 · Qué guarda la devolución** → la unión con el gasto y, por dentro, la subcategoría del gasto; «Devolución de gasto» es lo que se muestra.
Por qué: una versión anterior de la app la resta en la categoría correcta. Alternativa descartada: una subcategoría nueva dentro de Ingresos; las versiones anteriores la sumarían como ingreso.

**D9 · Desvincular o eliminar el gasto** → el dinero queda como ingreso en «Reembolsos» y se avisa.
Por qué: el dinero sí llegó; el saldo no puede cambiar. Alternativa descartada: dejarlo sin categoría.

**D10 · Qué abre el artifact** → la E, marcada como nueva y recomendada. A, B y C se conservan.

**D11 · Referencias de Mobbin** → las nueve que buscó el bot dueño, con su enlace y qué se toma de cada una.
Por qué: el conector no estaba disponible en la sesión y el bot pidió no iniciar sesión ni usar otra galería. Alternativa descartada: otra galería.
