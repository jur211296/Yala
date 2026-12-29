Yala
# Igualar las cifras de Estadísticas entre la app y la web
---
card: YAL-829
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad-panel-ocultar
toca: Yala/App/Logic/Helpers/DateAlignmentHelper.swift, Yala/App/ViewModels/FinancialReportViewModel.swift, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/estadisticas/Sankey.tsx, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/client/app/estadisticas/calculos.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/lecturas/sankey.ts, webapp/src/worker/lecturas/tendencias.ts, webapp/test/paridad-estadisticas/, YalaTests/ParidadEstadisticas/, tickets/backlog/2026-12-29-paridad-estadisticas-cifras-distintas.md, tickets/done/2026-12-29-paridad-estadisticas-cifras-distintas.md
---

## Contexto

Escrito el 2026-12-29 10:46 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Paso 0

**Meta:** las cinco cifras del ticket salen iguales en el iPhone y en la web, cada una comprobada con su ejemplo.

| Decisión | Qué se hizo | Quién |
|---|---|---|
| EST-23: ¿la curva de saldo sigue la etiqueta, la categoría o la necesidad? | No. Es siempre el saldo de las cuentas y solo la cambia el filtro de cuentas; con otro filtro, la tarjeta avisa «Tu saldo no cambia con este filtro», en los dos lados y en 16 idiomas | Jürgen (opción A) |
| EST-23: `StatisticsViewModel` y `TrendsTabView` fuera del `toca` | Se tocan | Jürgen |
| EST-23: Saldo estaba bloqueado con una categoría o necesidad elegida | Se desbloquea solo Saldo: si no, el aviso no se vería nunca con esos filtros | sesión |
| EST-23: divisa, importe y texto buscado | Tampoco cambian el saldo y también avisan («solo la cambia el filtro de cuentas») | sesión |
| EST-03: dónde corta la Comparativa | En el día equivalente a hoy, con la función que ya usan las otras tres pantallas; el encabezado dice el mismo tramo | Jürgen |
| EST-06: una rama o dos | Una sola, «Planificados», como dice la prueba de cierre: en la web va junto a las categorías, y «Recurrentes» suelto parecería una más | sesión |
| EST-06: mientras llega lo planificado, o si falla | No se dibuja el recorrido (esqueleto, o «Reintentar»): enseñaría un «Te queda» de más | sesión |
| EST-06: con «Solo» una categoría | Sin planificados: el dibujo es solo esa categoría y lo planificado es de todas | sesión |
| EST-09: cuándo se convierte | Solo si la cuenta junta varias divisas en los dos períodos, con «≈»; las demás, en la suya | ticket |
| EST-18: cómo viajan los comercios | Un filtro nuevo de Registros con las notas de esas compras, junto al tope; sin devoluciones ni pagos planificados, como la tarjeta. Tocar un comercio usa el mismo filtro | sesión |

**Fuera del `toca`, por pocas líneas:** `FinancialReportView.swift` (el encabezado de la Comparativa), `api.ts`, `RegistrosFiltros.tsx`, `tipos.ts`, `hormiga.ts` (el filtro de EST-18) y `Distribucion.tsx` (pasar la consulta al recorrido).

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-estadisticas-cifras-distintas.md` — **Estadísticas: la cuenta en dólares y lo que falta pagar**. «Por cuenta» enseña cada cuenta en su moneda y el flujo de dinero incluye lo planificado. (EST-03, EST-06, EST-09, EST-18, EST-23)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - La Comparativa corta en hoy en todas partes; hay que cambiar la app.
   - Una devolución resta en los gráficos por categoría en los dos lados.
   - «Tu gasto del mes» cuenta hasta hoy.
   - El ojo tapa todos los montos, como la web.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

5. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-estadisticas/` y `YalaTests/ParidadEstadisticas/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

6. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-829` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de olas posteriores, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` está en auto-merge.

## Cierre

Deja el PR con auto-merge y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se mergeó, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.
