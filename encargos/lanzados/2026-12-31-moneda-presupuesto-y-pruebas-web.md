Yala
# Elegir la moneda del presupuesto en la app y en la web, y que las pruebas de la web no venzan
---
card: YAL-918
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/Views/Planning/BudgetEditorView.swift, Yala/App/ViewModels/BudgetEditorViewModel.swift, Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift, Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoEstado.swift, Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoLogica.swift, Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/NuevoPresupuestoHoja.swift, webapp/src/client/app/Presupuestos.tsx, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/presupuestos/Asistente.tsx, webapp/test/fakes.ts, YalaTests/MonedaPresupuesto/, webapp/test/moneda-presupuesto-y-sesion-de-prueba/, tickets/backlog/2026-12-30-presupuesto-elige-moneda-en-la-app.md, tickets/done/2026-12-30-presupuesto-elige-moneda-en-la-app.md
---

## Contexto

Dos arreglos chicos que Jürgen autorizó el 30-dic-2026. Van juntos en una sola sesión y un solo PR a la rama `2.4`. Card principal: YAL-918. El segundo arreglo es la card YAL-844.

**1. Moneda del presupuesto (hallazgo PRE-22 de `docs/web-app/auditoria-paridad-2026-12-29`).** Decisión de Jürgen del 30-dic-2026 (mensaje t2623u, decisión 01MB3SR22K8BXDJC72JR4T8NA1): «Corrijamos, ambas deben tenerlo y que funcione bien (respetar moneda preferida de inicio)». Es decir: la app y la web tienen selector de moneda del presupuesto, funciona bien, y al crear arrancan con la moneda principal de la persona, o con la de la cuenta si el presupuesto es de una sola cuenta.

- **App, hoy:** no hay selector. `Yala/App/Views/Planning/BudgetEditorView.swift` elige la moneda sola en `updateCurrencyFromAccounts` (cerca de la línea 1154): si hay exactamente una cuenta elegida, usa la moneda de esa cuenta; si no, `appPreferences.defaultCurrencyCode`. Al cargar pone la principal (cerca de la línea 1166) y, al editar, la guardada del presupuesto (cerca de la línea 1177). El asistente de nuevo presupuesto (`Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift`, `moneda` cerca de la línea 49) usa siempre la principal y no deja elegirla. Las líneas son de `origin/2.4`: vuelve a medirlas.
- **Web, hoy:** sí tiene selector, en el formulario (`HojaFormPresupuesto`, `webapp/src/client/app/PresupuestoDetalle.tsx`) y en el asistente (`webapp/src/client/app/presupuestos/Asistente.tsx`). La sesión de «Presupuestos en la web: alertas al crear, otros meses, asistente y propuestas» (PR #1805, ya en `2.4`) cambió el valor inicial: `divisaDeUnoNuevo` en `PresupuestoDetalle.tsx` (cerca de la línea 1024) devuelve `prefs().divisa ?? otra ?? "PEN"`, y `Presupuestos.tsx` (cerca de la línea 249) le pasa la moneda del primer presupuesto. Con una sola cuenta elegida, el formulario toma la moneda de esa cuenta mientras la persona no haya elegido otra (`ponerCuentas`). Hay una prueba en `webapp/test/paridad3-presupuestos/pantallas.test.ts` («la moneda de uno nuevo (PRE-22)»). O sea, la parte de la web puede estar ya hecha: compruébalo antes de cambiar nada.
- La sesión de «Cuentas y tarjetas en la web como en el iPhone» (PR #1811, abierto al escribir esto) deja el ticket `tickets/backlog/2026-12-30-presupuesto-elige-moneda-en-la-app.md` con esta misma decisión. Si al arrancar ya está en `origin/2.4`, úsalo; si no, no lo esperes.

**2. Las pruebas de Yala web se ponen rojas solas el 15-ene-2027 (card YAL-844).** Decisión de Jürgen del 30-dic-2026 (mensaje t2624u): encolarlo. Las pruebas de `webapp/` entran con una sesión falsa fechada el 15-ene-2027 (`world()` en `webapp/test/fakes.ts`, reloj `1_800_000_000`) cuyo token dura una hora (`accessTtl = 3600`), pero la firma se comprueba con el reloj real. Desde el 15-ene-2027 a las 04:00 de Lima esa sesión estará vencida y el CI de la web saldrá rojo en todos los PR, con cientos de fallos 401. Algunas pruebas ya lo esquivan una por una subiendo `accessTtl` (`webapp/test/paridad-pagos/montaje.ts`, `webapp/test/paridad-presupuestos/pantallas.test.ts`, `webapp/test/paridad3-presupuestos/pantallas.test.ts`). La app publicada no se ve afectada. Al escribir esto la card sigue en Backlog y nada en `origin/2.4` lo arregla de raíz.

## Qué se pide

### A. Moneda del presupuesto

1. **App:** agrega el selector de moneda del presupuesto al crear y al editar, tanto en el formulario (`BudgetEditorView`) como en el asistente de nuevo presupuesto. Reusa el selector de moneda que ya tiene la app (`Yala/App/Views/Shared/CurrencySelectorView.swift` o el que use el formulario de cuentas) y el sistema de diseño existente. Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); usa también Mobbin como referencia y cita las referencias en el PR.
2. **Valor inicial, en la app y en la web:** al crear, la moneda propuesta es la principal de la persona, o la de la cuenta si el presupuesto es de una sola cuenta. Si la persona elige otra moneda a mano, esa elección se respeta y no la pisa un cambio posterior de cuentas. Al editar, se muestra la moneda guardada del presupuesto.
3. **Cambio de moneda:** al cambiar la moneda, los gastos y el límite se muestran y se suman convertidos a la moneda del presupuesto, con el mismo tipo de cambio que usa el resto de la app. Comprueba que lo guardado queda con la moneda elegida y que la lista, el detalle, el widget y los avisos del presupuesto lo muestran igual.
4. **Web:** comprueba que el formulario y el asistente ya cumplen los puntos 2 y 3, incluido el caso de una sola cuenta y el de abrir el formulario desde el chat de Yala IA. Si algo no cumple, corrígelo; si ya cumple, no lo cambies y déjalo dicho con la prueba.
5. **Pruebas:** una en la app, en `YalaTests/MonedaPresupuesto/`, y otra en la web, en `webapp/test/moneda-presupuesto-y-sesion-de-prueba/`, para el caso: moneda principal euros, sin presupuestos, se crea uno y propone euros. Agrega en cada lado el caso de una sola cuenta en otra moneda y el de cambiar la moneda a mano.

### B. Pruebas de la web que vencen el 15-ene-2027

1. Arréglalo de raíz, en el montaje común de las pruebas (`webapp/test/fakes.ts`), para que no vuelva a vencer en ninguna fecha futura: por ejemplo, que la sesión falsa no venza nunca por el paso del tiempo real, o que su vencimiento se mida con el mismo reloj que la emite. No basta con alargar la vida unos años ni con parchar prueba por prueba.
2. No rompas las pruebas que miden a propósito el vencimiento, la renovación o el cierre de la sesión: deben seguir comprobándolo.
3. Agrega en `webapp/test/moneda-presupuesto-y-sesion-de-prueba/` una prueba que falle si el montaje común vuelve a depender de una fecha fija.

### Común

- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Tienes permiso explícito para usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado por otra sesión, sigue con un simulador y no reintentes en bucle.
- Pruebas de interfaz: corre solo las que toca el cambio y la suite completa una sola vez al final. Si una prueba da timeout dos veces, es inestable: anótalo y sigue. Tope de 30 minutos antes de dejar un checkpoint o preguntar, según el modo. Ninguna espera de más de 3 minutos sin escribir avance. No compiles iOS en paralelo con otra sesión de la misma máquina si la carga pasa los núcleos.
- Pipeline de Yala: 1) limpiar (simuladores muertos, DerivedData y cachés de XcodeBuildMCP de worktrees cerrados), 2) compilar con `xcodebuild -jobs 2` sin simulador encendido, 3) encender 1 simulador, 4) pruebas, 5) apagar y limpiar ese simulador. No solapes compilación, simulador y pruebas de interfaz. Para las pruebas filtradas, compila una vez con `build-for-testing` y corre cada una con `test-without-building`.
- Al terminar, deja la máquina limpia: apaga y borra los datos de los simuladores que usaste, sin tocar los de otra sesión viva.
- Dependencias: la sesión arranca ya sobre la rama base del proyecto (`origin/2.4`), sin esperar CI ni merge del PR anterior; justo antes de abrir PR, `git fetch` + un solo rebase sobre esa rama base, y build/simulador una vez después. Solo si dos sesiones tocan el mismo archivo o una necesita el código de la otra, la segunda espera el merge. Un fallo de CI entra como sesión después de la viva, nunca encima. Si no dependen, no serialices por costumbre. Al escribir esto hay dos PR abiertos que tocan archivos de este encargo: el de conciliar en la web (#1803, `PresupuestoDetalle.tsx`) y el de cuentas y tarjetas en la web (#1811, que agrega el ticket de la moneda). No los esperes: resuelve en el rebase lo que choque.
- Si existe el ticket `tickets/backlog/2026-12-30-presupuesto-elige-moneda-en-la-app.md`, muévelo a `tickets/done/` con `status: done` y su resolución. Los tickets se editan al final, después del rebase.
- Un solo PR a `2.4`, en integración automática, con `Part of YAL-918` y `Part of YAL-844`, y capturas de antes y después del selector en la app (y en la web si cambió) en `capturas/`. Commits y PR sin firma de IA.
- Todo texto va en español neutro latinoamericano.

## Qué NO hay que tocar

- El código de producción de la sesión y de la autenticación de la web, ni la app publicada.
- Las pruebas que miden el vencimiento de la sesión.
- El cálculo del presupuesto fuera de la conversión de moneda, ni el arreglo del presupuesto que suma las devoluciones (otra card).
- No despliegues nada, no apliques SQL y no modifiques datos reales.

## Cómo se sabe que está bien

- Con moneda principal euros y sin presupuestos, crear un presupuesto propone euros en la app y en la web, con una prueba en cada lado.
- Con una sola cuenta en otra moneda, propone la de esa cuenta; en los dos lados se puede cambiar la moneda, y al cambiarla los montos quedan convertidos a la moneda del presupuesto.
- La suite de `webapp/` pasa con el reloj real adelantado a febrero de 2027 (por ejemplo con una herramienta que cambie la fecha del proceso), y las pruebas que miden el vencimiento siguen comprobándolo.
- `npm run typecheck` y `npx vitest run` en `webapp/` en verde; las pruebas unitarias de la app en verde y la app compila sin avisos nuevos.
- Un solo PR a `2.4`.

## Cierre

Deja un solo PR en auto-merge y termina con `/cerrar-total`, sin esperar el CI ni el merge de otros PR. Commits y PR sin firma de IA. Cierra también la card YAL-844 con `tablero cerrar`, con su veredicto y el PR. El resumen lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada».

## Paso 0 — decisiones

> Lo que el encargo no decía. Los dos primeros puntos son del encargo y de Jürgen; no son decisiones nuevas.

**Ya decidido · El límite al cambiar la moneda.** Se convierte siempre al cambio de hoy, también el recién escrito: 500 soles pasan a su equivalente en dólares. Es lo que ya pedía el punto A.3; Jürgen lo confirmó el 31-dic-2026.

**Ya decidido · La moneda propuesta.** La principal, o la de la cuenta si es una sola; la elegida a mano se queda (A.2).

**D1 · ¿Dónde va el selector en la app?** → Una cápsula «S/ ▾» junto al monto, en el formulario y en el paso del tope del asistente, que abre el selector de moneda de las cuentas.
Por qué: es la misma pieza de Nuevo registro y deja la moneda pegada a la cifra que cambia. Alternativa descartada: una fila «Moneda» aparte o un paso más en el asistente.

**D2 · ¿Y si el límite va y vuelve entre monedas?** → Se convierte siempre desde el número que se escribió, así que al volver sale el mismo.
Por qué: convertir lo ya redondeado va perdiendo céntimos.

**D3 · Al editar, ¿la moneda sigue a las cuentas?** → No: la guardada se queda hasta que la persona la cambia. En la app antes sí las seguía.
Por qué: el encargo pide mostrar la guardada, y la web ya lo hacía así. Alternativa descartada: que quitar una cuenta cambie la moneda de un presupuesto con historia.

**D4 · ¿Y si la web no consigue el tipo de cambio?** → La moneda no cambia y sale «No se pudo cargar. Vuelve a intentarlo.».
Por qué: la otra salida era dejar 500 soles como 500 dólares. La app siempre tiene una tasa guardada.

**D5 · ¿Cómo dejan de vencer las pruebas de la web?** → La firma de la sesión falsa se comprueba con el mismo reloj que la emite, en el montaje común. El código de producción no se toca.
Por qué: vale para cualquier fecha y el vencimiento se sigue midiendo, adelantando el reloj de la prueba. Alternativa descartada: tokens que no vencen, que dejaban sin probar la caducidad.
