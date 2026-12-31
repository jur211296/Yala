Yala
# Estadísticas y Reportes: filtros de la Comparativa y detalles en la web
---
card: YAL-876
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-estadisticas-filtros
toca: webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/Reportes.tsx, webapp/src/client/app/estadisticas/tipos.ts, webapp/src/client/app/navegacion.ts, Yala/App/Logic/Calculators/PivotTableCalculator.swift, Yala/App/Views/Statistics/CategoriesTabView.swift, webapp/src/client/app/ajustes/CorreoYAlertas.tsx, webapp/src/client/i18n/areas/reportes.ts, webapp/test/paridad3-estadisticas-reportes/, YalaTests/Paridad3EstadisticasReportes/, tickets/backlog/2026-12-29-paridad-estadisticas-y-reportes-detalles-1.md, tickets/done/2026-12-29-paridad-estadisticas-y-reportes-detalles-1.md, tickets/backlog/2026-12-29-paridad-estadisticas-y-reportes-detalles-2.md, tickets/done/2026-12-29-paridad-estadisticas-y-reportes-detalles-2.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Estadísticas: filtrar, tocar y los remates de gráficas y ayudas en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

### Ajuste del 29-dic-2026, 19:50 (hora de Lima): tocar gráficas queda pendiente

Jürgen todavía no eligió cómo se exploran los gastos tocando las gráficas. El comportamiento al tocar una gráfica, entre **resaltar, filtrar y bajar de nivel**, **NO se implementa ni se cambia en este encargo**, ni en la web ni en el iPhone: queda para la implementación de la propuesta que Jürgen elija entre A, B y D. Esto incluye las filas y leyendas equivalentes de esas gráficas en Panel, Distribución y Estadísticas. Conserva lo que existe hoy.

**Este encargo hace todo lo demás.** Este ajuste manda sobre cualquier indicación distinta de los tickets de este encargo.

- Sí puedes seguir con los filtros de la Comparativa (EST-49), conservar período y filtros al pasar a Registros (EST-40) y guardarlos en la dirección (EST-41).
- EST-26: no cambies la lista de ingresos de Estadísticas a subcategorías como consecuencia de un filtro ni de un toque.

Los puntos aplazados por este ajuste no requieren preguntar ni frenan la entrega, y no se les escriben pruebas que fijen un comportamiento nuevo. Anota en la resolución de tu ticket, en el PR y en el resumen de cierre qué partes quedaron aplazadas para la implementación de la propuesta elegida; el resto de los criterios de cierre sigue igual.


1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-estadisticas-y-reportes-detalles-1.md` — **Estadísticas y Reportes: filtros y detalles (1 de 2)**. La Comparativa gana filtros y los enlaces recuerdan lo elegido. (EST-49, EST-40, EST-41)
   - `tickets/backlog/2026-12-29-paridad-estadisticas-y-reportes-detalles-2.md` — **Estadísticas y Reportes: filtros y detalles (2 de 2)**. La Comparativa gana filtros y los enlaces recuerdan lo elegido. (EST-51, EST-53, EST-54, EST-55, EST-26, EST-75)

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

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-estadisticas-reportes/` y las del iPhone en `YalaTests/Paridad3EstadisticasReportes/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-876` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-876.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (modo semi): las recomendaciones se dan por buenas y se discuten en el PR. Ninguna era vital.

**D1 · ¿Sobre qué base?** → Sobre la rama del PR 1821 (la sesión de la que depende este encargo, en auto-merge y con el CI en marcha), no sobre `origin/2.4` a secas. Por qué: trae la hoja de filtros común y `filtrosCompartidos.ts`; partir de 2.4 obligaba a rehacerlo todo al entrar. El PR va igual contra `2.4`.

**D2 · EST-49, ¿qué filtros lleva la Comparativa?** → La misma hoja, los mismos chips y los mismos filtros compartidos que Estadísticas: cuentas, tipo, categorías, etiquetas, necesidad, moneda, importe y nota, sin transferencias. Por qué: en el iPhone es la misma hoja y el mismo estado. El servidor ya los aplica.

**D3 · EST-49, ¿y con solo Gastos o solo Ingresos?** → Se ve esa cifra y no «Te quedó» ni «Guardaste». Por qué: es lo que ya hace el Resumen de Estadísticas (D6 de YAL-875). Alternativa descartada: «Te faltó S/ 900» con las entradas filtradas.

**D4 · EST-49, ¿qué abre una fila con filtros puestos?** → Registros con esos mismos filtros más lo de la fila: si no, la lista no sumaría lo que dice la fila. Qué filas abren Registros no cambia (aplazado).

**D5 · EST-40** → Ya lo resolvió YAL-864 (dentro del PR 1821) para Estadísticas y Registros. Aquí se fija con el ejemplo del ticket y se suma Reportes. No se añade una cuarta pestaña: el arreglo del ticket es conservar período y filtros.

**D6 · EST-41, ¿qué va en la dirección?** → Período, pestaña, lado, reparto, con qué se compara y los filtros que son identificadores o listas cerradas. El importe y la nota NO: la norma de `navegacion.ts` es no escribir nunca un importe ni un texto en la dirección. Siguen en el historial, así que Atrás y recargar los conservan.

**D7 · EST-41, el tope de 200 letras por dato** → Sube a 1 500 solo para los filtros (unas 40 cuentas o categorías). Por qué: con más de cinco, el filtro desaparecía del enlace en silencio y al otro lado se veían otras cifras.

**D8 · EST-53** → Los dos botones salen junto al título, donde van «Con noviembre» y «Con diciembre de 2025» en los demás períodos.

**D9 · EST-55, ¿qué nombre?** → «Te quedó» también en el CSV, siempre ese y con su signo: en una hoja de cálculo «Te faltó −100» se lee como dos negaciones. La fila del final de la tabla explica la resta y dice lo de antes con las frases de la app.

**D10 · EST-26** → Se deja como está, que es una de las dos salidas del ticket y lo que pide el ajuste del 29-dic. No se toca `CategoriesTabView.swift`. Si la app debe repartir los ingresos por categoría se verá con la propuesta A, B o D.

**D11 · EST-54** → Nada que hacer: misma función, como dice su ticket.

**D12 · EST-51, ¿dos subcategorías «Otros» de categorías distintas?** → También son dos filas, como en la web: se agrupa por identificador en categoría, subcategoría, etiqueta y cuenta.

**D13 · EST-75** → El texto del próximo envío, con las frases de la app. «Probar» no: el aviso sale del iPhone y la web no puede mandarlo. La hora y el día se cuentan con la zona del navegador.
