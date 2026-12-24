Yala
# Conciliación inteligente con IA: proponer «¿Son el mismo gasto?» antes de duplicar
---
card: YAL-712
cierre: cierras-tu
depende: Yala/conciliacion-pdf-lectura
esfuerzo: high
release: no
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Logic/Conciliador/ConciliadorMotor.swift, Yala/App/Logic/Conciliador/ConciliadorLogica.swift, Yala/App/Logic/Conciliador/ConciliadorModelo.swift, Yala/App/Logic/Conciliador/ConciliadorTexto.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorView.swift, Yala/App/Services/ProxyClientFactory.swift, Yala/Resources/de.lproj/ConciliadorTarjeta.strings, Yala/Resources/en-GB.lproj/ConciliadorTarjeta.strings, Yala/Resources/en.lproj/ConciliadorTarjeta.strings, Yala/Resources/es-419.lproj/ConciliadorTarjeta.strings, Yala/Resources/es-AR.lproj/ConciliadorTarjeta.strings, Yala/Resources/es-ES.lproj/ConciliadorTarjeta.strings, Yala/Resources/es.lproj/ConciliadorTarjeta.strings, Yala/Resources/fr.lproj/ConciliadorTarjeta.strings, Yala/Resources/it.lproj/ConciliadorTarjeta.strings, Yala/Resources/ja.lproj/ConciliadorTarjeta.strings, Yala/Resources/nl.lproj/ConciliadorTarjeta.strings, Yala/Resources/pl.lproj/ConciliadorTarjeta.strings, Yala/Resources/pt-BR.lproj/ConciliadorTarjeta.strings, Yala/Resources/pt-PT.lproj/ConciliadorTarjeta.strings, Yala/Resources/pt.lproj/ConciliadorTarjeta.strings, Yala/Resources/zh-Hans.lproj/ConciliadorTarjeta.strings, gateway/src/ai/routes.ts, gateway/src/ai/tasks.ts, gateway/src/ai/handler.ts, gateway/src/ai/schemas.ts, gateway/test/ai.conciliacion-ia.test.ts, YalaTests/ConciliacionIA/, docs/propuestas/2026-12-22-conciliacion-ia-parejas/, tickets/done/conciliacion-ia-parejas.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Si») y pidió que esta sesión quede con la salvaguarda de diseño abierto para aprobar primero cómo se ve «¿Son el mismo gasto?».

**MODO MANUAL, pedido explícitamente por Jürgen (22-dic-2026): esta sesión NO cierra sola, NO ejecuta `/cerrar-total` y no hay cierre final sin el GO explícito de Jürgen en Claude.** Primero entrega el enlace al artifact interactivo con las opciones de diseño y **quédate abierta esperando a Jürgen en la app de Claude**, para que él te haga comentarios directo ahí mismo y tú iteres el diseño en vivo hasta que lo apruebe.

**Privacidad (obligatorio):** no uses ni copies estados de cuenta reales, contraseñas de PDF ni datos personales de nadie (comercios, montos, fechas, titulares). Pruebas, maquetas, artifacts y capturas usan solo datos **sintéticos** y ejemplos genéricos: `RAPPI*` ↔ nombre del restaurante, una compra del viernes que el banco asienta el lunes, `NIUBIZ*`/`IZIPAY*`/`MERCADOPAGO*` ↔ comercio real, una propina o un ajuste de delivery.

**Dependencia:** este encargo depende de `Yala/conciliacion-pdf-lectura` (YAL-707, «Leer bien los PDF de conciliación»), con la que comparte `ConciliadorModelo.swift`, `ConciliadorTexto.swift`, `ProxyClientFactory.swift`, `gateway/src/ai/routes.ts`, `tasks.ts` y `handler.ts`. Parte de `2.4` con ese trabajo ya dentro y respeta lo que cambió ahí (timeouts, texto del PDF, mensajes de error).

## Contexto

Hoy el conciliador compara los movimientos del banco con los de Yala solo con reglas fijas y una ventana corta. En `origin/2.4`, `ConciliadorMotor.swift` define `diasYalaAntes = 2` («Días que Yala puede ir por delante del banco») y `diasYalaDespues = 1`, y `distanciaEnDias` descarta cualquier par fuera de esa ventana. Así, una compra registrada en Yala el viernes (por ejemplo porque llegó el correo) que el banco asienta el lunes (3 días) o tras un feriado queda fuera y se propone como movimiento nuevo.

Cuando la persona cambia el nombre (el banco dice `RAPPI*` y en Yala figura el restaurante), el motor solo lo reconoce como «mismo pago con otro nombre» (`Pareja.otroNombre`) si el monto coincide y la fecha cae dentro de esa ventana. Si pasa de 2 días o el monto varía un poco (propina, ajuste de delivery, tipo de cambio), no lo reconoce y crea el duplicado.

Hoy los alias se aprenden al terminar la conciliación: `ConciliadorModelo.aprenderNombres` recorre `resultado.coinciden` con `otroNombre` y actualiza `MerchantMemoryService` con el nombre crudo del banco. La IA debe entrar en la **comparación**, no solo en la lectura del estado de cuenta.

## Qué se pide

### Paso A · Diseño (antes de escribir código de UI)

1. Usa **Mobbin** como referencia de tarjetas de comparación y confirmación de posibles duplicados en apps financieras de iOS.
2. Presenta **2 o 3 opciones en un artifact interactivo vivo de Claude**, en **modo claro y oscuro**, fiel a los componentes reales de Yala (los de `ConciliadorResultadoView` y el resto del conciliador), mostrando cómo se ve el bloque **«¿Son el mismo gasto?»** dentro de los resultados de conciliación: cobro del banco y registro de Yala lado a lado, motivo breve y los dos botones **«Sí, es el mismo»** y **«No, agregar aparte»**. Que se pueda tocar e interactuar, y que muestre estados (varios pares, uno resuelto, ninguno).
3. Entrega el enlace y espera los comentarios de Jürgen en Claude. Itera hasta que dé su **GO explícito**. **No cierres la sesión ni corras `/cerrar-total` sin ese GO.**
4. Mientras esperas el diseño puedes avanzar la parte que no es UI (motor y endpoint), pero no implementes la pantalla hasta el GO.

### Paso B · Implementación (solo tras el GO de Jürgen)

1. **Primera pasada local (`ConciliadorMotor.swift`):** ampliar la ventana de liquidación del banco para cubrir fines de semana y feriados (hasta 4–5 días después de la fecha en Yala), resolviendo primero los cruces obvios sin costo de IA. Cuida que ampliar la ventana no empareje mal dos compras distintas del mismo monto en días cercanos: ante duda, deja el par para la segunda pasada o para la persona.
2. **Segunda pasada con IA solo sobre sobrantes (`gateway/` + iOS):** tomar únicamente los movimientos que quedaron en «Falta en Yala» (`Resultado.faltan`) y compararlos contra «Solo en Yala» (`Resultado.soloEnYala`), enviando fecha, monto, nombre del banco, nombre del registro en Yala, categoría y nota. **No enviar los movimientos que ya cuadraron.** Nuevo endpoint/tarea en `gateway/src/ai/` con esquema de salida validado (pares propuestos con confianza y motivo breve). Detectar pares probables por:
   - desfase de días (viernes → lunes, feriado);
   - cambio de nombre (`RAPPI*` ↔ nombre del restaurante, `NIUBIZ*`/`IZIPAY*`/`MERCADOPAGO*` ↔ comercio real);
   - pequeña variación de monto (propina, ajuste de delivery, tipo de cambio).
   Si la IA falla o tarda, la conciliación sigue funcionando como hoy, sin bloquear los resultados.
3. **Pantalla de resultados (`ConciliadorResultadoView`):** el bloque «¿Son el mismo gasto?» tal como lo aprobó Jürgen, antes de proponer esos movimientos como nuevos. **«Sí, es el mismo»** enlaza el par (pasa a «coinciden») y aprende el alias del nombre del banco para los próximos meses, reutilizando el camino de `aprenderNombres`. **«No, agregar aparte»** lo deja como movimiento nuevo por agregar. Textos nuevos en `ConciliadorTarjeta.strings` de todos los idiomas.
4. **Pruebas unitarias** en `YalaTests/ConciliacionIA/` con datos sintéticos: ventana ampliada, pares por desfase, por nombre cambiado y por monto levemente distinto, que la IA solo reciba sobrantes, y las dos acciones. Prueba del endpoint en `gateway/test/ai.conciliacion-ia.test.ts`.
5. **Verificación visual:** capturas en simulador en claro y oscuro (permiso explícito de hasta 2 simuladores en la Max; 1 en la Mini o el iPhone 14 de QA por DeviceMCP). Sigue el pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin sim booteado, boot de 1 sim, tests, apagar y limpiar. Borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
6. **Gate después del CI del PR anterior:** justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
7. Abrir PR a `2.4` **sin firma de IA**, en auto-merge.
8. En el cierre, anotar explícitamente que **Dan debe desplegar `gateway/` a producción tras el merge**. Recién con el GO de Jürgen y todo esto hecho, correr `/cerrar-total`.

## Qué NO hay que tocar

- `webapp/` (la paridad web queda para después).
- La lectura de PDF del estado de cuenta (YAL-707) ni el benchmark (YAL-708), salvo lo mínimo para integrar la segunda pasada.
- `Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift` (lo toca otro encargo en cola).
- `Localizable.strings` (hay PRs abiertos que lo tocan): los textos nuevos van en `ConciliadorTarjeta.strings`.
- No desplegar `gateway/`: lo hace Dan tras el merge.
- No enviar a la IA movimientos que ya cuadraron.

## Cómo se sabe que está bien

- El artifact con 2 o 3 opciones llegó a Jürgen y el diseño final tiene su GO explícito antes de implementar la UI.
- Una compra del viernes asentada el lunes, o con nombre cambiado (RAPPI* ↔ restaurante), o con pequeña diferencia de monto, aparece como «¿Son el mismo gasto?» en vez de proponerse como nueva.
- «Sí, es el mismo» enlaza y aprende el alias; «No, agregar aparte» lo deja como nuevo.
- La IA solo recibe sobrantes y, si falla, la conciliación sigue como hoy.
- Pruebas en verde y capturas en claro y oscuro iguales al diseño aprobado.
- PR a `2.4` abierto sin firma de IA, y el cierre dice que Dan debe desplegar `gateway/` a producción.

## Paso 0

Contestado por Jürgen el 23-dic-2026 en Claude, con la maqueta https://claude.ai/artifact/Qv86AwbQ8bsyAmzgLVGFdJ:

1. Diseño: **B**, una por una.
2. Si el banco cobró otro monto y la persona dice «Sí», queda **el del banco**.
3. En iCloud, **también la IA**: «aseguremos calidad, las reglas pueden cometer errores».

Decidido sin preguntar:

- El permiso de IA en iCloud es propio del conciliador (`conciliador.aiRecordsConsent`) y sale la primera vez que hay algo que
  comparar. Subir la versión del permiso de voz y foto apagaría la Bandeja con IA a quien no lo volviera a aceptar. «Ahora
  no» sigue con las reglas del teléfono y se vuelve a preguntar en la siguiente conciliación.
- La IA revisa también lo que sospechan las reglas, y manda ella. Salvedad: un monto idéntico que ella no menciona se
  pregunta igual, porque una pregunta de más cuesta un toque y una de menos, un duplicado.
- El cruce obvio sin IA: mismo monto, nombre parecido, 3 a 5 días y como mucho 2 días hábiles en medio, sin otra pareja
  posible. Un feriado no se puede saber por país: ese caso se pregunta.
- El motivo de cada par lo calcula la app; la IA elige de una lista cerrada. Sale traducido y no puede inventar.
- A la IA solo va lo que sobra y tiene al otro lado una pareja posible por signo, fecha y monto (25 % como mucho).
- La IA corre dentro de «Buscando los que tienen otro nombre», con 12 s de tope: si llegara después, movería las filas bajo
  el dedo. Los cuatro pasos y su orden no cambian: la Gota de «Trabaja contigo» (B1 de la maqueta del 22-dic) se monta encima.
- La tarea del gateway cuenta en el cupo `inbox`, no en el de fotos: quien usa su conciliación de regalo tiene 5 fotos.
- Lo pagado a fin de mes y asentado en el siguiente también se pregunta: si es el mismo, no se suma dos veces al saldo.
