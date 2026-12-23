Yala
# Conciliación de cuotas: leer tablas de cuotas, considerar intereses y proponer compras en cuotas
---
card: YAL-715
cierre: cierras-tu
depende: Yala/conciliacion-ia-parejas
esfuerzo: high
release: no
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Logic/Importar24/EstadoDeCuentaLector.swift, Yala/App/Services/ImageVision/ImageVisionService.swift, Yala/App/Logic/Conciliador/ConciliadorMotor.swift, Yala/App/Logic/Conciliador/ConciliadorTarjeta.swift, Yala/App/Logic/Conciliador/ConciliadorLogica.swift, Yala/App/Logic/Conciliador/ConciliadorModelo.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift, gateway/src/ai/routes.ts, gateway/src/ai/tasks.ts, gateway/src/ai/schemas.ts, gateway/test/ai.conciliacion-cuotas.test.ts, YalaTests/ConciliacionCuotas/, Yala/Resources/de.lproj/ConciliadorTarjeta.strings, Yala/Resources/en-GB.lproj/ConciliadorTarjeta.strings, Yala/Resources/en.lproj/ConciliadorTarjeta.strings, Yala/Resources/es-419.lproj/ConciliadorTarjeta.strings, Yala/Resources/es-AR.lproj/ConciliadorTarjeta.strings, Yala/Resources/es-ES.lproj/ConciliadorTarjeta.strings, Yala/Resources/es.lproj/ConciliadorTarjeta.strings, Yala/Resources/fr.lproj/ConciliadorTarjeta.strings, Yala/Resources/it.lproj/ConciliadorTarjeta.strings, Yala/Resources/ja.lproj/ConciliadorTarjeta.strings, Yala/Resources/nl.lproj/ConciliadorTarjeta.strings, Yala/Resources/pl.lproj/ConciliadorTarjeta.strings, Yala/Resources/pt-BR.lproj/ConciliadorTarjeta.strings, Yala/Resources/pt-PT.lproj/ConciliadorTarjeta.strings, Yala/Resources/pt.lproj/ConciliadorTarjeta.strings, Yala/Resources/zh-Hans.lproj/ConciliadorTarjeta.strings, tickets/done/conciliacion-cuotas.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Si») y pidió que esta sesión quede con la salvaguarda de diseño abierto para aprobar primero cómo se ve la propuesta de «Agregar como compra en cuotas».

**MODO MANUAL, pedido explícitamente por Jürgen (22-dic-2026): esta sesión NO cierra sola, NO ejecuta `/cerrar-total` y no hay cierre final sin el GO explícito de Jürgen en Claude.** Primero entrega la propuesta de diseño visual (enlace al artifact interactivo de Claude y/o capturas reales en simulador) y **quédate abierta esperando a Jürgen en la app de Claude**, para que él te haga comentarios directo ahí mismo y tú iteres el diseño en vivo hasta que lo apruebe.

**Privacidad (obligatorio):** no uses ni copies estados de cuenta reales, contraseñas de PDF ni datos personales de nadie (comercios, montos, fechas, titulares). Pruebas, fixtures, maquetas, artifacts y capturas usan solo datos **sintéticos** inventados con la misma forma: una tabla aparte de compras en cuotas con columnas de fecha de compra, comercio, monto original, cuota actual/total, capital, interés y cuota del mes, además de los movimientos normales del mes.

**Dependencia:** este encargo depende de `Yala/conciliacion-ia-parejas` (YAL-712, «Conciliación inteligente con IA»), que a su vez depende de `Yala/conciliacion-pdf-lectura` (YAL-707, «Leer bien los PDF de conciliación»). Comparte con ellas `ConciliadorMotor.swift`, `ConciliadorModelo.swift`, `EstadoDeCuentaLector.swift` y `gateway/src/ai/`. Parte de `2.4` con ese trabajo ya dentro y respeta lo que cambió ahí (lectura por texto nativo, timeouts, segunda pasada con IA, bloque «¿Son el mismo gasto?»).

## Contexto

Es muy común pagar en cuotas con tarjeta, y el estado de cuenta lo muestra, a veces con el interés incluido. Algunos bancos ponen la cuota dentro de los movimientos («CUOTA 02/06»); otros traen además una **tabla aparte de compras en cuotas**, con columnas propias.

Lo que hace hoy el conciliador en `origin/2.4`:

- `ConciliadorTarjeta.marcaDeCuota` reconoce filas cuyo texto dice «CUOTA 02/06», «CUOTA 2 DE 6» y variantes. `ConciliadorMotor` cruza esas filas con las compras en cuotas que Yala ya tiene (`CompraEnCuotasLogic.Terminos`): si la compra ya está registrada, la fila sale como «cuota ya registrada» (desmarcada, para no duplicarla).
- **No lee tablas dedicadas de cuotas** con sus columnas propias: esas filas se pierden o se mezclan con los gastos normales.
- **No contempla el interés**: si el banco cobra interés aparte del capital, el monto de la cuota no coincide con el plan de Yala y puede descuadrar o marcarse como faltante.
- **No propone compras en cuotas**: si una cuota del banco no tiene compra en cuotas en Yala, se propone como un gasto común por el monto de la cuota de ese mes.

## Qué se pide

### 1. Lectura estructurada de tablas dedicadas de cuotas

- En `gateway/` (prompt y esquema de la lectura de estados de cuenta en `gateway/src/ai/`), extrae las filas de la tabla de cuotas como una lista aparte, con campos estructurados: fecha de compra original, comercio, monto original, cuota actual `k`, total de cuotas `n`, capital, interés (opcional) y cuota del mes. Sin mezclarlas con los movimientos normales.
- Mantén la compatibilidad con las apps instaladas: los campos nuevos son opcionales y una respuesta sin ellos se lee como hoy.
- En iOS (`EstadoDeCuentaLector.swift`, `ImageVisionService.swift`), lee esas filas y pásalas al conciliador como cuotas estructuradas, tanto si la página llegó por texto nativo como por imagen.

### 2. Cruce mejorado contra compras en cuotas existentes en Yala

- Compara contra las compras en cuotas ya registradas en Yala tanto las cuotas marcadas en el texto («CUOTA 02/06») como las filas estructuradas de la tabla de cuotas.
- Cuando el banco cobra interés aparte del capital, compara con capital + interés (o con la cuota del mes que informa el banco) para que no descuadre ni se marque falsamente como faltante o con monto distinto.
- Una cuota que corresponde a una compra en cuotas ya registrada sigue saliendo como «cuota ya registrada», desmarcada, sin duplicar.

### 3. Proponer registrar compras en cuotas faltantes

- Cuando una cuota del estado de cuenta no tenga compra en cuotas registrada en Yala, propón al usuario **crear la compra en cuotas completa**, reconstruyendo monto total, cantidad de cuotas (`k/n`), fecha de compra original e interés opcional si el banco lo reporta, en lugar de sugerir solo un gasto común por el monto de la cuota del mes.
- Reutiliza el camino existente de crear compras en cuotas (`CompraEnCuotasLogic`/`CompraEnCuotasService`) sin cambiar su modelo.

### Paso A · Diseño (antes de escribir código de UI)

1. Consulta **Mobbin** como referencia de UI/UX para la propuesta de «Agregar como compra en cuotas» dentro del flujo de conciliación.
2. Presenta la propuesta de diseño visual: **2 o 3 opciones en un artifact interactivo vivo de Claude** y/o **capturas reales en simulador**, en **modo claro y oscuro**, fiel a los componentes reales de Yala (`ConciliadorResultadoView` y el resto del conciliador). Muestra la cuota faltante con la opción de agregarla como compra en cuotas (monto total, `k/n`, fecha original, interés si hay) y la alternativa de agregarla como gasto común.
3. Entrega el enlace o las capturas y espera los comentarios de Jürgen en Claude. Itera hasta que dé su **GO explícito**. **No cierres la sesión, no mergees ni corras `/cerrar-total` sin ese GO.**
4. Mientras esperas el diseño puedes avanzar la parte que no es UI (lectura, esquema y cruce), pero no implementes la pantalla hasta el GO.

### Paso B · Implementación (solo tras el GO de Jürgen)

1. Implementa la propuesta «Agregar como compra en cuotas» tal como la aprobó Jürgen. Textos nuevos en `ConciliadorTarjeta.strings` de todos los idiomas, en español neutro latinoamericano para es-419 y es-AR.
2. **Pruebas unitarias** en la subcarpeta nueva `YalaTests/ConciliacionCuotas/` con datos sintéticos: tabla de cuotas leída con sus campos, cuota de texto y cuota estructurada cruzadas con una compra en cuotas existente, cuota con interés que cuadra con la compra registrada, cuota sin compra registrada que propone la compra en cuotas completa, y estado de cuenta sin cuotas que sigue igual. Prueba del gateway en `gateway/test/ai.conciliacion-cuotas.test.ts`.
3. **Verificación visual:** capturas en simulador en claro y oscuro (permiso explícito de hasta 2 simuladores en la Max; 1 en la Mini o el iPhone 14 de QA por DeviceMCP). Sigue el pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin sim booteado, boot de 1 sim, tests, apagar y limpiar. Borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
4. **Gate después del CI del PR anterior:** justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
5. Abrir PR a `2.4` **sin firma de IA**.
6. En el cierre, si tocaste `gateway/`, anota explícitamente que **Dan debe desplegar `gateway/` a producción tras el merge** (esta sesión no despliega a producción). Recién con el GO de Jürgen y todo esto hecho, correr `/cerrar-total`.

Al terminar, deja la nota en `tickets/done/conciliacion-cuotas.md`.

## Qué NO hay que tocar

- `webapp/` y `Web/`.
- El modelo de compras en cuotas de Yala (`Cuotas24`) salvo lo mínimo para crear la compra propuesta.
- `Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift`.
- `Localizable.strings`: los textos nuevos van en `ConciliadorTarjeta.strings`.
- El comportamiento actual cuando el estado de cuenta no trae cuotas.
- No desplegar `gateway/`: lo hace Dan tras el merge.
- Nada de estados de cuenta reales, contraseñas de PDF ni datos personales en pruebas, fixtures, capturas, artifacts, commits o PR.

## Cómo se sabe que está bien

- La propuesta de diseño de «Agregar como compra en cuotas» llegó a Jürgen y tiene su GO explícito antes de implementar la UI.
- Un estado de cuenta sintético con tabla de cuotas se lee con sus campos (fecha de compra, comercio, monto original, `k/n`, capital, interés, cuota del mes), sin mezclarlas con los gastos normales.
- Una cuota, con o sin interés, de una compra en cuotas ya registrada en Yala sale como «cuota ya registrada» y no se duplica ni se marca como faltante.
- Una cuota sin compra en cuotas en Yala propone crear la compra en cuotas completa, con monto total, `k/n`, fecha original e interés si el banco lo reporta.
- Pruebas nuevas de iOS y del gateway en verde y capturas en claro y oscuro iguales al diseño aprobado.
- PR a `2.4` abierto sin firma de IA, y el cierre dice, si tocó `gateway/`, que Dan debe desplegarlo a producción.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN») por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Si un PR abierto toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques. No esperes el CI ni el merge de ningún PR ajeno.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
