Yala
# Maquetas: propuesta D, resaltar lo que tocas y filtrar todo lo demás
---
card: YAL-895
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: docs/propuestas/2026-12-29-drill-through-distribucion/, tickets/backlog/implementar-drill-through-distribucion.md, tickets/done/maquetas-drill-through-propuesta-d.md
---

## Contexto

Escrito el 2026-12-29 a las 19:54 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4. Card YAL-895.

Jürgen pidió el 29-dic-2026 a las 19:50 (hora de Lima), textualmente:

> Frank, revisé la maqueta «Explorar tus gastos tocando la Distribución» (YAL-842). Estoy entre la A y la B, y quiero una cuarta propuesta, la D, que combine las dos.
>
> Qué quiero:
> 1. La gráfica que toco no se filtra ni cambia a subcategorías. Sigue mostrando el total, con la categoría elegida resaltada y el resto atenuado (dim). Así veo rápido cuánto pesa esa categoría en el todo, sin guiarme solo por los colores.
> 2. Todo lo demás sí se filtra por lo que toqué, como en la A: las otras gráficas y lo que viene debajo.
> 3. El criterio es el mismo para todas las gráficas, no solo la circular. Por ejemplo, si toco algo en el Sankey, el Sankey resalta esa parte y atenúa lo demás, y las otras gráficas se filtran.
> 4. También aplica a la vista de detalle, la de barras. Antes, al filtrar una categoría, ahí se mostraban directamente sus subcategorías. Prefiero que siga el mismo criterio que el resto: resaltar y atenuar.
>
> Punto por resolver: si la gráfica tocada ya no baja a subcategorías, hay que definir dónde se ven y cómo se sigue bajando hasta comercio y compra. Una opción es una tarjeta de subcategorías justo debajo, ya filtrada y con el mismo criterio al tocarla. Propón lo que mejor funcione.
>
> Qué necesito: agrega la D a la misma maqueta interactiva, para probarla junto a la A y la B antes de construir nada en la app. Revisa también si esto afecta cards que ya están en cola y tocan los filtros o las gráficas del Panel y Estadísticas, como YAL-875, YAL-881 y YAL-886. Mete en cola lo que consideres necesario.

Punto de partida: PR #1783, ya integrado en `2.4` (https://github.com/jur211296/Yala/pull/1783), con la tarjeta de las maquetas anteriores YAL-842.

- **Mismo artifact interactivo:** https://claude.ai/artifact/4c8ZTcDsdoCeWzZhrceuQ7 (id `1d331b51-faee-4628-b0c8-0bf943170624`, colección `votos`). Su copia está en `docs/propuestas/2026-12-29-drill-through-distribucion/`, con capturas reales y 11 referencias de Mobbin.
- **A · Baja en el sitio (la recomendada hasta ahora):** la tarjeta que tocas pasa a subcategorías, comercios y registros, y toda la app se filtra. Arriba queda la ruta para volver.
- **B · Filtro cruzado:** todas las tarjetas a la vista; lo elegido se resalta y filtra las de abajo.
- **C · Hoja para explorar:** se baja en una hoja encima de la página, que no cambia hasta que la persona lo pide.
- El ticket de implementación es `tickets/backlog/implementar-drill-through-distribucion.md`; sigue en backlog porque espera el voto de Jürgen.
- La revisión de los encargos en cola ya la hizo Frank: a los que tocan qué pasa al tocar una gráfica se les añadió que no implementen ese comportamiento hasta que se construya la propuesta que Jürgen elija.

## Qué se pide

1. **Agrega la propuesta D al MISMO artifact interactivo**, https://claude.ai/artifact/4c8ZTcDsdoCeWzZhrceuQ7, y comprueba que se publicó en ese mismo enlace. Debe poder probarse y compararse junto a la A y la B, con los mismos datos. Conserva A, B y C funcionando y conserva los votos existentes. Añade la D a la comparación, al recorrido guiado y a la votación. Si no puedes actualizar ese artifact, pregunta en vez de crear otro por tu cuenta. Indica si la recomendación sigue siendo A o pasa a otra, con el motivo; Jürgen decide al votar.
2. **Aplica el criterio de Jürgen a todas las gráficas:** la circular, el Sankey (flujo de dinero), las barras de la vista de detalle y las demás gráficas y listas de Panel, Distribución y Estadísticas (Resumen, Tendencias y Registros), incluidas subcategorías, etiquetas, necesidades, comercios, cuentas y las gráficas por tiempo. La gráfica que se toca sigue mostrando su total: resalta lo elegido y atenúa lo demás. Además del resaltado, muestra con nombre, monto y porcentaje cuánto pesa lo elegido. Todas las demás gráficas, cifras y listas se filtran, como en la A.
3. **Resuelve cómo se baja de nivel.** Propón dónde se ven las subcategorías y cómo se sigue bajando hasta comercio y compra. Una opción es una tarjeta de subcategorías justo debajo, ya filtrada, que al tocarla siga el mismo criterio; compárala con al menos otra alternativa y construye en la D la que mejor funcione, explicando por qué. Deja claro qué pasa cuando se toca una segunda gráfica, cuando se cambia de elemento, cuando el filtro viene de otro control o de otra pantalla, y cómo se vuelve atrás o se quita el filtro. Incluye etiquetas, necesidades, «Sin categoría», «Otros», registros sin comercio, estados vacíos y ocultar. Explica qué pasa en la D con la página actual de detalle de categoría.
4. **Mobbin es referencia obligatoria.** Usa el conector Mobbin para buscar filtros cruzados: resaltar lo elegido, atenuar el resto y bajar por niveles. Añade al artifact las referencias, con su enlace, la app de origen y qué patrón tomas de cada una. Puedes reutilizar las que ya hay. Si no puedes usar Mobbin, pregunta en vez de reemplazarlo por otra cosa.
5. **Fidelidad a la app.** La maqueta debe ser fiel a los componentes reales de la app 2.4 (`Yala/App/DesignSystem/` y las vistas actuales), con capturas reales de la 2.4 tomadas con datos de muestra, en claro y oscuro. Reemplaza las capturas que hayan quedado viejas. **Revisa cada imagen y cada estado importante del artifact**, uno por uno, en tamaño de iPhone pequeño y en escritorio: sin textos encimados o cortados, sin elementos rotos y fiel a la app. Corrige lo que encuentres antes de entregar. Todo en español neutro latinoamericano. El entregable para Jürgen es el artifact visual interactivo; guarda su copia y las capturas nuevas en `docs/propuestas/2026-12-29-drill-through-distribucion/`.
6. **NO implementes nada en la app.** Actualiza `tickets/backlog/implementar-drill-through-distribucion.md` para que contemple la D junto a las demás: comportamiento, archivos por pieza (unas 15 por pieza), criterios de aceptación, pruebas que cambian y coordinación con la web y con los encargos de paridad. Incluye en ese ticket la lista de lo que esos encargos dejaron pendiente: EST-22 y EST-30 y lo relacionado en Estadísticas; PANEL-22 y lo relacionado en el Panel; y el toque sobre comercio y cuenta en Distribución del iPhone. Déjalo en backlog y no lo encoles.
7. **Simuladores.** Si los necesitas, tienes permiso para un segundo simulador, con tope de 2 en la Max y 1 en la Mini. Usa solo datos de muestra. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; después enciende el simulador y captura. Compila una vez. No solapes compilación, simulador y pruebas de interfaz.
8. **Entrega.** Actualiza tu rama sobre la base una sola vez antes de abrirlo, y abre un solo PR hacia `2.4` con `Part of YAL-895` en el cuerpo; déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).
9. **Preguntar, no saltar.** Si algo del encargo no se puede hacer o hay que decidir algo de producto fuera de las propuestas, pregunta con `preguntar-bot`, dando 2 o 3 opciones y tu recomendación; no lo saltes ni lo asumas.

## Qué NO hay que tocar

- El código de la app iOS, la web, `gateway/`, `mcp/` y las pruebas existentes.
- Cualquier otro ticket que no esté en el `toca`, incluida la nota de cierre de las maquetas anteriores.
- No despliegues nada ni uses datos reales de usuarios en las capturas.

## Cómo se sabe que está bien

- El mismo enlace del artifact permite cambiar entre A, B, C y D y votar cualquiera; A, B y C siguen funcionando como antes.
- En la D, tocar la circular, el Sankey, las barras de detalle y las demás gráficas de Panel, Distribución y Estadísticas mantiene la gráfica tocada con su total, resalta lo elegido y atenúa el resto; todo lo demás se filtra.
- En la D se llega de categoría a subcategoría, comercio y compra, y se puede volver.
- El artifact cita las referencias de Mobbin y todas las imágenes fueron revisadas, sin textos encimados.
- El PR hacia `2.4` solo cambia las rutas del `toca`, y el ticket de implementación contempla la D y queda en `tickets/backlog/` sin encolar.

## Cierre

Escribe la nota de cierre en `tickets/done/maquetas-drill-through-propuesta-d.md` con el enlace al artifact, la propuesta recomendada y la ruta del ticket de implementación. Cierra la card YAL-895 con `tablero cerrar --evidencia <carpeta>`, enlazando el PR y el artifact.

El resumen de cierre trae las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Al cerrar, apaga y limpia los simuladores que usaste y borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Modo semi. D1 y D7 las contestó Jürgen o su bot; el resto son decisiones de diseño dentro de la propuesta, que se votan en el artifact.

**D1 · ¿Dónde se publica si la Mini no ve el artifact?** → En el mismo enlace, desde la Max y solo si no tiene otra sesión de Yala o de marketing. Si está ocupada, los archivos quedan listos en el PR.
Por qué: conserva el enlace y los votos. Alternativa descartada: un enlace nuevo desde la Mini, que perdería los votos.

**D2 · ¿Qué decide si una gráfica resalta o se filtra?** → Lo que reparte: si reparte por lo elegido, resalta y sigue con su total; si no, se filtra.
Por qué: da el mismo resultado venga el filtro de donde venga. Alternativa descartada: recordar qué gráfica se tocó, que cambia la misma pantalla según el camino.

**D3 · ¿Dónde se ven las subcategorías?** → Justo debajo de lo tocado, en una tarjeta bajo la gráfica o dentro de la lista.
Por qué: lo tocado y su contenido quedan juntos. Alternativas descartadas: una tarjeta fija por nivel (lejos del dedo) y una con pestañas (un toque más por nivel).

**D4 · ¿Y en el Panel?** → No se abre nada: sus tarjetas ya son los niveles.
Por qué: abrir otra repetiría «Subcategorías» y «Dónde gastas». Alternativa descartada: la misma bajada que en Distribución.

**D5 · ¿Qué pasa con la página de detalle de categoría?** → Se quita en la D.
Por qué: su cifra, su comparación, sus subcategorías y sus registros quedan en la misma pantalla. Alternativa descartada: mantenerla tras un segundo toque, que devuelve el corte de hoy.

**D6 · ¿Tocar pregunta si hay algo oculto?** → No. Ocultar es mantener presionado o «···».
Por qué: un solo gesto con un solo resultado. Alternativa descartada: la pregunta de hoy, que B conserva.

**D7 · ¿Qué referencias se usan?** → Las 8 nuevas de Mobbin que entregó el bot, más las 11 anteriores.
Por qué: el conector no estaba disponible en la sesión y no se sustituye por otra galería.

**D8 · ¿Sigue la recomendación en A?** → Pasa a D.
Por qué: A pierde de vista las otras categorías al bajar. La decide Jürgen con su voto.
