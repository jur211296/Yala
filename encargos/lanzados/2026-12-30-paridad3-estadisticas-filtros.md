Yala
# Estadísticas: filtrar, tocar y los remates de gráficas y ayudas en la web
---
card: YAL-875
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-estadisticas-resumen, Yala/paridad3-registros-filtros, Yala/paridad2-mi-mes
toca: webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/RegistrosFiltros.tsx, webapp/src/client/app/Reportes.tsx, webapp/src/client/app/estadisticas/Distribucion.tsx, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/worker/lecturas/comparativa.ts, webapp/src/worker/lecturas/estadisticas.ts, webapp/src/worker/lecturas/tendencias.ts, webapp/src/worker/lecturas/preferencias.ts, webapp/src/client/app/estadisticas/Sankey.tsx, webapp/src/client/app/estadisticas/calculos.ts, webapp/src/client/i18n/areas/estadisticas-vistas.ts, webapp/test/paridad3-estadisticas-filtros/, tickets/backlog/2026-12-29-paridad-estadisticas-filtros-y-toques-1.md, tickets/done/2026-12-29-paridad-estadisticas-filtros-y-toques-1.md, tickets/backlog/2026-12-29-paridad-estadisticas-filtros-y-toques-2.md, tickets/done/2026-12-29-paridad-estadisticas-filtros-y-toques-2.md, tickets/backlog/2026-12-29-paridad-estadisticas-remates.md, tickets/done/2026-12-29-paridad-estadisticas-remates.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Estadísticas: comparar, proyectar y el Resumen completo en la web», «Registros: los mismos filtros y una búsqueda por campo en la web», «Llevar «Mi mes» a la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

### Ajuste del 29-dic-2026, 19:50 (hora de Lima): tocar gráficas queda pendiente

Jürgen todavía no eligió cómo se exploran los gastos tocando las gráficas. El comportamiento al tocar una gráfica, entre **resaltar, filtrar y bajar de nivel**, **NO se implementa ni se cambia en este encargo**, ni en la web ni en el iPhone: queda para la implementación de la propuesta que Jürgen elija entre A, B y D. Esto incluye las filas y leyendas equivalentes de esas gráficas en Panel, Distribución y Estadísticas. Conserva lo que existe hoy.

**Este encargo hace todo lo demás.** Este ajuste manda sobre cualquier indicación distinta de los tickets de este encargo.

- EST-22 queda aplazado: no cambies cómo se reparte ni sobre qué total se calcula el porcentaje al ver una sola categoría.
- EST-30: sí puedes permitir que se abra la lista entera de etiquetas; no hagas tocables las etiquetas ni las necesidades para filtrar u ocultar.
- EST-27: sí puedes unificar el nombre «Diferencia» y añadir el botón de montos o porcentajes; no cambies los toques sobre los nodos del flujo de dinero.
- EST-32: sí puedes añadir la barra de necesidades a Resumen; no añadas ni cambies qué pasa al tocar una de sus partes.
- EST-28, EST-29 y EST-38: haz solo lo que corresponda a mostrar datos; conserva los toques actuales.

Los puntos aplazados por este ajuste no requieren preguntar ni frenan la entrega, y no se les escriben pruebas que fijen un comportamiento nuevo. Anota en la resolución de tu ticket, en el PR y en el resumen de cierre qué partes quedaron aplazadas para la implementación de la propuesta elegida; el resto de los criterios de cierre sigue igual.


1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-estadisticas-filtros-y-toques-1.md` — **Estadísticas: filtrar y tocar (1 de 2)**. Más filtros, tocar etiquetas y necesidades, y qué enseña el Resumen. (EST-21, EST-22, EST-25)
   - `tickets/backlog/2026-12-29-paridad-estadisticas-filtros-y-toques-2.md` — **Estadísticas: filtrar y tocar (2 de 2)**. Más filtros, tocar etiquetas y necesidades, y qué enseña el Resumen. (EST-30, EST-31, EST-32, EST-34)
   - `tickets/backlog/2026-12-29-paridad-estadisticas-remates.md` — **Estadísticas: gráficas, ayudas y enlaces**. Tartas, ayudas «?», enlace con período y los mismos datos por fila. (EST-27, EST-28, EST-29, EST-33, EST-37, EST-38, EST-39)

   Antes de editar, comprueba en el código actual si algún arreglo ya quedó hecho por la primera o la segunda ola u otro cambio; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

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

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Si hace falta SQL, escríbelo en `webapp/supabase/` con su rollback y su prueba, con un nombre libre desde `web9_10` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos, y que no lo use otra sesión de estas olas. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.
   - El 29-dic se entregaron maquetas para explorar los gastos tocando la Distribución. Son propuestas que Jürgen todavía no votó: no las implementes. Si un arreglo de tus tickets cambia ese comportamiento, aplica el ajuste de arriba y deja anotado en el PR qué quedó aplazado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-estadisticas-filtros/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-875` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-875.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo semi): las recomendaciones se dan por buenas y se discuten en el PR. D2 y D3 las contestó Jürgen.

**D1 · ¿Cabe en un PR?** → Sí, uno solo, como pide el encargo. Por qué: catorce diferencias sobre las mismas tres pantallas; partirlo obligaría a rebasar dos veces.

**D2 · EST-34, ¿de dónde lee la web lo que se apagó en el iPhone?** → De la cuenta: la app los sube, en este mismo PR. Contestó Jürgen (30-dic, 17:58): 1A. Medido: los interruptores `insightsShow…` se guardaban solo en el teléfono y el ticket daba por hecho que no. Viajan los siete, por el canal de preferencias de siempre, y lo ya cambiado sube una vez. No hace falta SQL ni gateway: la web solo los lee.

**D3 · EST-28, ¿tartas en Distribución?** → No por ahora. Contestó Jürgen (30-dic, 17:58): 2A. Distribución espera la propuesta A, B o D.

**D4 · El PR 1804 (filtros de Registros) seguía sin entrar y chocaba con 2.4.** → Se trae entero a esta rama con sus choques resueltos. Por qué: cambia la misma hoja de filtros que aquí se reutiliza; hacerlo aparte dejaba el mismo cruce para otra sesión. Alternativa descartada: partir de 2.4 y rehacer el cruce después.

**D5 · EST-21, ¿transferencias en la hoja de Estadísticas?** → No se ofrecen. Por qué: nunca suman ahí, y elegirlas dejaría la pantalla vacía. Si el filtro llega desde Registros con solo ese tipo, se ignora aquí.

**D6 · EST-21, ¿qué enseña el Resumen con solo Gastos o solo Ingresos?** → La primera cifra pasa a ser «Gastos» o «Ingresos» del período, no «Te queda». Por qué: con un solo lado, «Te queda» diría una resta que nadie pidió. En Distribución el lado queda fijo.

**D7 · EST-25, ¿vuelve a pedir datos al cambiar de «Por tarjeta» a «Por línea»?** → En Tendencias no: llegan las dos listas. En la Comparativa sí, y va en la dirección, como los niveles.

**D8 · EST-27, ¿cuántos nombres por columna?** → Quince y «Otros», como la app. El título de la tarjeta no cambia: el ticket solo pide el nombre del sobrante y el botón.

**D9 · EST-29, ¿qué formato de porcentaje?** → Uno solo, con un decimal como la app («12.4 %»). El dibujo del flujo sigue en enteros, también como la app.

**D10 · EST-32, ¿«Sin clasificación» aparte o con Opcional?** → En el Resumen suma con Opcional, como la app (decisión de Jürgen del 23-oct-2026). En Distribución sale aparte. Alternativa descartada: separarla también en el Resumen, porque daría otra cifra que el iPhone.

**D11 · EST-34, ¿qué se esconde con «Tus cifras» apagado?** → Promedio diario, mayor gasto, suscripciones, gastos hormiga y lo que más pesa. «Te queda» se queda: en la app es la cifra grande de arriba, que no se apaga. «Promedio por día de la semana» no se lee: en la app ya no cambia nada.

**D12 · EST-39, ¿los textos de la app tal cual?** → Sí, menos las frases que aquí no son ciertas: tocar o mantener el dedo en la gráfica, los colores rosa y morado, y «agrupado por necesidad» en el flujo. Las tres tarjetas que solo tiene la web llevan texto propio.
