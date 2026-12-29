Yala
# Igualar las cifras del Panel y aplicar «Solo gastos» en ellas
---
card: YAL-827
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/Panel.tsx, webapp/src/client/app/panel/GraficaGasto.tsx, webapp/src/worker/data.ts, webapp/src/worker/lecturas/cambio.ts, webapp/src/worker/lecturas/cuentas.ts, webapp/src/worker/lecturas/panel.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/lecturas/saludFinanciera.ts, Yala/App/Logic/GastoDelMes/GastoDelMesCalculo.swift, webapp/test/paridad-panel/, YalaTests/ParidadPanel/, tickets/backlog/2026-12-29-paridad-panel-cifras-distintas.md, tickets/done/2026-12-29-paridad-panel-cifras-distintas.md, tickets/backlog/2026-12-29-paridad-solo-gastos-en-toda-la-web-1.md, tickets/done/2026-12-29-paridad-solo-gastos-en-toda-la-web-1.md
---

## Contexto

Escrito el 2026-12-29 10:45 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-panel-cifras-distintas.md` — **Panel: las mismas cifras en las tarjetas**. Últimos registros, saldo filtrado, gasto del mes, racha y ganancia por cambio dan lo mismo. (PANEL-02, PANEL-07, PANEL-08, PANEL-11, PANEL-12, PANEL-36)
   - `tickets/backlog/2026-12-29-paridad-solo-gastos-en-toda-la-web-1.md` — **«Solo gastos» vale en toda la web (1 de 2)**. Con «Solo gastos», el Panel, la nota, las cuentas, los pagos y el formulario enseñan solo lo gastado, como en el iPhone. (PANEL-04, PANEL-09, PANEL-10)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - «Tu gasto del mes» cuenta hasta hoy.
   - El ojo tapa todos los montos, como la web.
   - Con «Solo gastos», la tarjeta de saldo se oculta en los dos.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - PANEL-11: el ticket proponía cambiar la web al mes entero. Jürgen decidió lo contrario: «Tu gasto del mes» cuenta hasta hoy. Cambia el iPhone y conserva el comportamiento actual de la web.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-panel/` y `YalaTests/ParidadPanel/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-827` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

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

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: nueve arreglos, casi todos de lectura en la web y uno de una función en el iPhone.
Por qué: comparten el Panel y sus lecturas. Alternativa descartada: partir por ticket, que tocaría dos veces `Panel.tsx`.

**D2 · ¿De dónde salen el saldo y «Tu dinero hoy» con un filtro de cuentas?** → De `/api/cuentas` con `cuenta` y `no_cuenta`; sin filtro, la misma lectura de hoy.
Por qué: es el mismo cálculo que ya enseña la hoja «¿Por qué este monto?», que con filtro explica solo esas cuentas. Alternativa descartada: restar en la página, porque la web no suma por su cuenta.

**D3 · ¿El filtro de moneda mueve el saldo?** → No; solo el de cuentas.
Por qué: es la regla del iPhone (`PanelBalanceScopeLogic`). Alternativa descartada: traducir la moneda a cuentas, como en Tendencias.

**D4 · ¿Qué filtros siguen los «Últimos registros»?** → El período y todos los del Panel, por fecha de registro; en «Solo gastos», sin ingresos.
Por qué: es lo que hace `calculateLatestRecordsWidget`. Alternativa descartada: ampliar `/api/panel`, que se carga una vez y no conoce los filtros.

**D5 · En «Solo gastos», ¿de dónde sale la cifra grande?** → De la lectura de Tendencias del período con solo el filtro de cuentas.
Por qué: ya trae el gasto y el del período anterior a la misma altura. Alternativa descartada: un cálculo nuevo, que podría no cuadrar con la gráfica de debajo.

**D6 · En «Solo gastos», ¿cambia también la barra lateral?** → Sí: enseña lo gastado por cuenta con el rótulo «Gastado · <período>», y el período es el del Panel (en otra sección, el de inicio).
Por qué: en pantalla ancha la barra es la única lista de cuentas; sin ella el ejemplo de PANEL-10 seguiría dando 1,200. Alternativa descartada: dejar el saldo ahí. Toca `Shell.tsx`, fuera del `toca`; nadie más lo tiene.

**D7 · ¿Cómo llega «Solo gastos» a la nota?** → Una lectura propia de esa preferencia en `saludFinanciera.ts`.
Por qué: `loadPrefs` es del núcleo que comparten el conector y el gateway. Alternativa descartada: ampliarlo allí.

**D8 · ¿Hasta dónde se lee la racha?** → Hacia atrás por bloques, solo mientras no se corte, y solo la fecha.
Por qué: da el número entero sin cargar todo el historial a quien no lo necesita. Alternativa descartada: subir el tope de 120 días.

**D9 · Días 1 y 2, ¿qué variaciones se esconden?** → La frase contra el mes anterior de la gráfica y el porcentaje de «Solo gastos». La línea gris del mes anterior se queda.
Por qué: el iPhone esconde las variaciones, no las gráficas. Alternativa descartada: quitar también la línea.

**D10 · Con un filtro de cuentas, ¿qué dicen «Entradas» y «Salidas este mes»?** → Lo de esas cuentas, como el saldo que tienen encima.
Por qué: un saldo filtrado con el mes de todas las cuentas debajo no cuadra. Alternativa descartada: dejarlas como estaban.
