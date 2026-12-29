Yala
# Respetar en la web lo que se oculta y ordena en el Panel
---
card: YAL-828
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad-panel
toca: webapp/src/client/app/Panel.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/app/preferencias.ts, webapp/src/worker/lecturas/preferencias.ts, webapp/supabase/web9_02_paridad_panel.sql, webapp/supabase/web9_02_paridad_panel_rollback.sql, webapp/test/paridad/preferencias-panel.test.ts, webapp/test/preferencias.test.ts, webapp/test/paridad-panel-ocultar/, tickets/backlog/2026-12-29-paridad-panel-ocultar-y-ordenar.md, tickets/done/2026-12-29-paridad-panel-ocultar-y-ordenar.md
---

## Contexto

Escrito el 2026-12-29 10:45 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-panel-ocultar-y-ordenar.md` — **Panel: ocultar y ordenar vale en los dos lados**. Lo que ocultas u ordenas en el iPhone se ve igual en la web, y guardar en la web no borra lo del iPhone. (PANEL-01, PANEL-15, PANEL-17, PANEL-46)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - El ojo tapa todos los montos, como la web.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Prepara el SQL en `webapp/supabase/web9_02_paridad_panel.sql` y su marcha atrás en `webapp/supabase/web9_02_paridad_panel_rollback.sql`, siguiendo el formato de las migraciones anteriores. **No apliques el SQL en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-panel-ocultar/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-828` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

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

## Paso 0 — decisiones

> Resueltas en autónomo: las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: 4 arreglos, un SQL y unos 15 archivos.
Por qué: comparten lectura, guardado y hoja. Alternativa descartada: partir el SQL aparte; dejaría la web a medias.

**D2 · ¿Con qué nombres trabaja la web?** → Con los del iPhone (`pagos_planificados`, `presupuestos`) en todas partes. Los viejos solo se entienden al leer y se corrigen en el siguiente guardado del Panel.
Por qué: el iPhone ignora un nombre que no conoce. Alternativa descartada: traducir solo al guardar; dejaría dos nombres vivos.

**D3 · ¿Qué se guarda?** → Solo lo que cambió. Con la cuenta sin nada guardado del Panel, todo.
Por qué: así la web no pisa lo que el iPhone acaba de cambiar en otra sección. Alternativa descartada: mandar siempre todas las claves.

**D4 · ¿Qué se ve sin nada guardado del Panel (cuenta que solo usa la web)?** → En Tendencias y Herramientas, lo de fábrica del iPhone: una gráfica y sin «Tipo de cambio». Distribución y el orden de la web se quedan como en la maqueta aprobada el 28-dic.
Por qué: los ejemplos dicen «sin tocar nada»; Distribución no está en estos tickets. Alternativa descartada: esconder también Distribución; cambiaría un diseño aprobado sin que nadie lo pida.

**D5 · ¿Qué tarjeta de la web es cada una de Tendencias?** → `tendencia_saldo`: una sola tarjeta con selector Gastos | Saldo, que abre en Gastos. `flujo_efectivo`: entradas y salidas. `gasto_por_dia`: día de la semana.
Por qué: el ejemplo pide una tarjeta y así el saldo no se pierde. Consultado con `preguntar-bot` (A, esta; B, dos tarjetas que se ocultan juntas; C, quitar el saldo); la respuesta fue A, la recomendada. Va en «Decidido sin consultar».

**D6 · ¿Se pueden encender esas tarjetas desde la web?** → Sí, en «Configurar Panel», igual que las de Planificación. El SQL abre `panelTendenciasOrder` y `panelTendenciasHidden`.
Por qué: si no, quien solo usa la web perdería dos tarjetas sin forma de recuperarlas. Alternativa descartada: solo leer.

**D7 · ¿Dónde sale Herramientas?** → En la columna derecha, con su interruptor y su orden. Si está encendida y no usas otra moneda, dice dónde elegirlas, como la app.
Por qué: encender algo y no ver nada parece un fallo. Alternativa descartada: columna izquierda; desarma la fila ancha de abajo.

**D8 · ¿Y si el SQL no está aplicado?** → La base rechaza solo las claves nuevas: el resto se guarda y la hoja sigue abierta diciendo que lo demás aún no se puede guardar. La lectura funciona igual.
Por qué: no romper y no fingir. Alternativa descartada: volver a escribir los nombres viejos.

**D9 · ¿Confirmar al restablecer el orden (PANEL-46)?** → Se queda sin pregunta, como permite el ticket: nada se guarda hasta tocar «Guardar» y hay «Cancelar». Una prueba fija que solo cambia el orden.

**D10 · Cruce con #1777** → La rama se monta encima, porque toca los mismos ficheros y está en auto-merge; al final, un solo rebase sobre `origin/2.4`.
