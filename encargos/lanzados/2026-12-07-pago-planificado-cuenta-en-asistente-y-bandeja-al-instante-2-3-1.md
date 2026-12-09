Yala
# Pago planificado: preguntar la cuenta y su moneda en el asistente, y que el pago de hoy aparezca al instante en la Bandeja (2.3.1)
---
toca: Yala/App/Views/Planning/AsistentePagoPlanificado/, Yala/Resources/de.lproj/AsistentePagoPlanificado.strings, Yala/Resources/en-GB.lproj/AsistentePagoPlanificado.strings, Yala/Resources/en.lproj/AsistentePagoPlanificado.strings, Yala/Resources/es-419.lproj/AsistentePagoPlanificado.strings, Yala/Resources/es-AR.lproj/AsistentePagoPlanificado.strings, Yala/Resources/es-ES.lproj/AsistentePagoPlanificado.strings, Yala/Resources/es.lproj/AsistentePagoPlanificado.strings, Yala/Resources/fr.lproj/AsistentePagoPlanificado.strings, Yala/Resources/it.lproj/AsistentePagoPlanificado.strings, Yala/Resources/ja.lproj/AsistentePagoPlanificado.strings, Yala/Resources/nl.lproj/AsistentePagoPlanificado.strings, Yala/Resources/pl.lproj/AsistentePagoPlanificado.strings, Yala/Resources/pt-BR.lproj/AsistentePagoPlanificado.strings, Yala/Resources/pt-PT.lproj/AsistentePagoPlanificado.strings, Yala/Resources/pt.lproj/AsistentePagoPlanificado.strings, Yala/Resources/zh-Hans.lproj/AsistentePagoPlanificado.strings, Yala/App/ViewModels/InboxViewModel.swift, Yala/App/ViewModels/InboxRowPruneCoordinator.swift, YalaTests/PagoPlanificadoCuentaYBandeja/, YalaUITests/PagoPlanificadoCuentaYBandeja/, capturas/2026-12-07-pago-planificado-cuenta-y-bandeja/, tickets/backlog/2026-12-07-pago-planificado-cuenta-y-bandeja.md, tickets/done/2026-12-07-pago-planificado-cuenta-y-bandeja.md
esfuerzo: high
cierre: cierra-sola
card: tablero-asistente-de-pago-planificado-preguntar-ough
---

Pedido de Jürgen (7-dic, 14:46 y 14:54 Lima). Va en 2.3.1, en un solo PR, antes de `Yala/barrido-qa-2-3-1-final`. Cards: `tablero-asistente-de-pago-planificado-preguntar-ough` y `tablero-un-pago-planificado-que-empieza-hoy-no-a-ba98`. Enlaza las dos al PR.

## 1. Asistente de pago planificado: «¿De qué cuenta sale?» antes del monto (opción A elegida por Jürgen)
Hoy el paso del monto («¿Cuánto pagas cada vez?») muestra siempre S/ y la cuenta queda escondida al final, en «¿Algo más?». Quien paga desde una cuenta en dólares escribe el monto en soles sin darse cuenta.
- Agrega un paso nuevo, **«¿De qué cuenta sale?»**, justo antes de `monto` en `AsistentePagoPlanificadoLogica.Paso`. Lista las cuentas como las muestra el formulario. Viene marcada por defecto la misma cuenta que el formulario propone hoy, así que «Siguiente» queda disponible.
- La moneda del monto sale de la cuenta elegida. Si esa cuenta permite elegir otra moneda, se cambia en ese mismo paso, con la misma regla que ya usa el formulario de pago planificado: reutiliza su lógica, no la copies.
- Saca la cuenta de «¿Algo más?» para que no se pregunte dos veces. El resumen final muestra la cuenta y la moneda.
- Lo compartido no cambia: «¿Es un gasto compartido?» sigue después del monto, solo con grupos activos, y «¿Cómo lo dividen?» sigue eligiendo la moneda del reparto. Revisa que la moneda del reparto venga marcada con la de la cuenta y que no se contradigan.
- Los guiados por voz de Yala IA para pagos planificados, si usan esta lista de pasos, tienen que seguir funcionando. Agrega una prueba.
- Los textos nuevos van en los 10 idiomas y sus variantes (todos los `AsistentePagoPlanificado.strings` del `toca:`), en un tono parecido al de los pasos vecinos.
- Pruebas: el orden de los pasos con y sin grupos, la moneda que sigue a la cuenta, el pago guardado con la cuenta y la moneda correctas (con un mutante que caiga si se guarda en soles) y una prueba de interfaz del flujo completo. Guarda capturas de antes y después.

## 2. El pago planificado que empieza hoy debe aparecer al instante en la Bandeja
Jürgen lo vio en TestFlight: crea un pago planificado que empieza hoy y no aparece en la Bandeja hasta que cierra la app por completo y la vuelve a abrir. Encuentra con evidencia por qué la Bandeja solo recalcula al arrancar o al volver del fondo (mira `InboxViewModel` y `Yala/App/Logic/ForegroundResume.swift`, solo de lectura). Arréglalo para que, al guardar, editar o activar un pago con fecha de hoy o ya vencida, la Bandeja se recalcule en ese momento, venga del asistente o del formulario. Sin duplicados: hubo bugs de borradores gemelos, así que revisa las pruebas que ya existen y que sigan pasando. Si para arreglarlo hay que tocar algo fuera del `toca:`, como la lógica de pagos o el bootstrapper, avisa con `BLOQUEANTE:` y di qué archivo es. Agrega una prueba que caiga sin el arreglo, con un mutante, y verifícalo en el simulador.

## Reglas
- Trabaja en un worktree propio desde `origin/2.3.1` y abre el PR contra `2.3.1` con auto-merge. Cierra apenas el PR queda abierto con el CI en marcha. Commits y PR van sin firma de IA.
- Pruebas en Yala Dev y simulador, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El teléfono personal de Jürgen no se usa nunca. En el iPhone 14 de QA no toques datos reales ni actualices TestFlight. Si creas algo, que sea `PRUEBA-…` y bórralo antes de cerrar. No crees nada en Compartido ni en grupos reales. Tienes permiso para un segundo simulador o el iPhone 14 por DeviceMCP, con un tope de 2 simuladores en la Max y 1 en la Mini. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error: hoy pasó y se borraron preferencias de Yala Dev.
- Ningún despliegue.
- No te saltes pasos. Lo menor y reversible lo decides tú y lo anotas.
- Ticket por archivo en backlog, que pasa a done al cerrar.
- Informe como artifact visual de Claude, en lenguaje de usuario, con capturas.
- Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en sesión semi; una, la del `toca:`, la contestó Jürgen)

1. **Dónde va la cuenta.** Paso propio `cuenta` justo antes de `monto` (opción A de Jürgen). Sin ninguna cuenta activa
   no se pregunta (no habría qué elegir) y el monto va en la moneda por defecto, como antes.
2. **Qué cuenta llega marcada.** La que propone el formulario: la última usada, o la primera activa
   (`lastUsedAccount() ?? activeAccounts.first`). «Siguiente» encendido.
3. **Cómo se listan y cómo se cambia la moneda.** Con `AccountCardLogic.cards` (la regla del formulario, no una copia):
   una opción por tarjeta y, si la tarjeta tiene líneas, chips de moneda debajo en el mismo paso.
4. **Moneda del monto.** La del reparto si hay grupo (el monto es el total que se divide); si no, la de la cuenta; si
   no hay cuenta, la de siempre (`Logica.monedaDelMonto`), que es la misma con que guarda el creador.
5. **Lo compartido.** Elegir grupo marca el reparto con la moneda de la cuenta (`monedaDelReparto`); cambiar la moneda
   del reparto pasa la cuenta a una de esa moneda (la elegida si ya lo es, la propuesta, la primera, o ninguna), en vez
   de dejarla vacía como antes.
6. **Texto retirado.** «Cuenta» de «¿Algo más?» (`asistentePago.extra.account`) sale de los 16 idiomas: ya no se usa.
7. **Bandeja al instante: dónde.** `toca:` ampliado por Jürgen a `ScheduledPaymentEditorViewModel.swift` y
   `ScheduledPaymentsViewModel.swift` (solo esos dos). Tras guardar (crear/editar/activar) y tras reanudar, si el pago
   está activo y vence hoy o antes, `ScheduledPaymentDraftService.processDuePayments`: el mismo camino del arranque,
   idempotente, sin gemelos. `InboxViewModel` e `InboxRowPruneCoordinator` no hacen falta.
8. **Yala IA.** Su guiado tiene su propia lista de preguntas y no cambia; guarda por `savePayment`, así que el arreglo
   de la Bandeja le llega. Prueba de las dos cosas.
9. **Pruebas que se actualizan por el orden nuevo** (no son del `toca:` pero fijaban el orden viejo): las unitarias del
   asistente y de lo compartido, y las de interfaz `AsistentePagoPlanificadoUITests`, `AsistentePagoCompartidoUITests`
   y `TutorialVideoRecordingUITests` (un «Siguiente» más). Y la cobertura de tres áreas en `qa/coverage/`.
