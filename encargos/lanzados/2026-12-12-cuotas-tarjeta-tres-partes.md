Yala
# Cuotas: la tarjeta en tres partes y la lista de cuotas por tarjeta
card: YAL-397
toca: Yala/App/Logic/CreditCardStatementLogic.swift, Yala/App/Logic/CreditCardStatementSummary.swift, Yala/App/Logic/Cuotas24/CuotasTarjetaLogic.swift, Yala/App/Logic/Cuotas24/CompraEnCuotasService.swift, Yala/App/Views/Panel/Sheets/CreditCardStatementBlock.swift, Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta/, Yala/App/Views/Planning/Cuotas24/CuotasListView.swift, Yala/Resources/*.lproj/HojaCuentaTarjeta.strings, Yala/Resources/*.lproj/Localizable.strings, Yala/Utils/L10n+CuotasTarjeta.swift, YalaTests/Cuotas24/TarjetaTresPartes/, tickets/done/2026-12-11-cuotas-tarjeta-tres-partes.md
cierre: cierra-sola
esfuerzo: high

## Qué hacer (puntos 2 y 3 del ticket, con la opción B de la lista)
- Hoja de la tarjeta: «Pagas en el corte» (hoy «Facturado»), «Próximo corte» (solo lo gastado desde el corte) y «En cuotas · baja sola» (lo que las cuotas aún no facturan, incluida la cuota del corte siguiente), que suman lo que debes, con la barra en tres tramos. Añade al `Statement` la cuota del corte siguiente separada (`unbilled = gastado + nextInstallments`) sin cambiar `billed`. Dos monedas: tres cifras por moneda, apiladas, sin barra.
- «En cuotas · N compras · Ver ›» abre Planificación › Cuotas (`CuotasListView`) con esa tarjeta elegida; cada compra con «Cuota k de n · S/ x», lo que queda, barrita de avance y «termina en <mes año>» (fecha de fin con `CuotasCalculo.fecha(cuota: n, primera:)` en `CuotasTarjetaLogic`).
- Bug a la vez: `CuotasTarjetaLogic.resumen` mira el mes del calendario; pasa el pago abierto de cada tarjeta (`CreditCardStatementLogic.cycle(...).paymentDate`) en `CuotasTarjetaLogic.Compra` desde `CompraEnCuotasService.compra(of:)` y úsalo cuando la tarjeta tiene día de corte. `CompraEnCuotasLogic.estado` tiene el mismo problema pero lo toca otra pieza: si sigue mal, anótalo en el ticket.
- Textos en los 16 idiomas.
- Nota de cierre: `tickets/done/2026-12-11-cuotas-tarjeta-tres-partes.md`.

## Contexto común
- Ticket: `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`; diagnóstico y tests en `tickets/done/2026-12-11-corte-cuadra-con-cuotas.md` y `YalaTests/Cuotas24/CorteCuadra/`. Maquetas: `docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/index.html` (https://claude.ai/artifact/T5V9xUKzJw3Nmh15J1Ms8e). Si el PR #1447 (rama `encargo/2026-12-11-cuotas-en-la-tarjeta-y-corte`) aún no entró en `origin/2.4`, lee de esa rama el ticket y los tests, pero no lo esperes: tus tests van en tu subcarpeta.
- Jürgen eligió el 11-dic: pregunta A, opción A (tres partes en la tarjeta); pregunta B, opción B (reusar Planificación › Cuotas; «En cuotas ›» de la tarjeta la abre con esa tarjeta elegida); pregunta C, opción B (solo desde el detalle del gasto, con «Ya iba en cuotas en el banco / La paso ahora»). La lista de compras grandes desde la tarjeta, el saldo inicial con cuotas y las cuotas con intereses (puntos 4 y 5 del ticket) quedan fuera: no los construyas.
- No toques el backlog del ticket salvo para anotar lo hecho en tu sección; la nota de cierre va en done con el nombre indicado y enlaza tu card.

## Reglas
- Base `origin/2.4`. Compila una vez y corre solo los tests filtrados de lo tuyo sin recompilar. Los tests de `YalaTests/Cuotas24/CorteCuadra/` tienen que seguir verdes.
- Simulador con Yala Dev (`test@yala-app.pe`; no pidas ni busques su contraseña). Permiso para un segundo simulador. No uses el iPhone 14 ni el iPhone personal de Jürgen. No toques datos reales de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Revisión con la checklist de confiabilidad (cálculos financieros). Accesibilidad según el ticket (texto grande y VoiceOver).
- Commits y PR sin firma de IA. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR.
- Entregable visual: artifact de Claude con capturas antes y después (nunca Markdown ni PDF como entregable).
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi: nada vital pendiente)

Ficheros: `CreditCardStatementLogic` (campo `nextInstallments`, `installmentPurchases` y las cifras derivadas
`spentSinceStatement`/`inInstallments`), `CreditCardStatementSummary` (sin cambio de forma salvo lo que pida la hoja),
`CuotasTarjetaLogic` (`pagoAbierto`, `principalID`, `termina`, `deLaTarjeta`), `CompraEnCuotasService.compras/compra(of:)`
(pago abierto y principal de cada tarjeta), `HojaCuentaTarjetaEstado` + `HojaCuentaTarjetaLogica` (tres partes, barra en
tres tramos, «N compras · Ver ›»), `CuotasListView` (modo «una tarjeta» y fila con «termina en»), textos nuevos en
`HojaCuentaTarjeta.strings` (16 idiomas) leídos desde `L10n+CuotasTarjeta.swift`, tests en
`YalaTests/Cuotas24/TarjetaTresPartes/`.

1. **«En cuotas» sin cuotas.** Si ninguna línea tiene nada en cuotas, la fila «En cuotas» no sale y la barra queda en dos
   tramos. Motivo: «S/ 0 · 0 compras · Ver ›» es ruido en toda tarjeta sin cuotas.
2. **Pago de más.** El exceso baja primero «Próximo corte»; luego la cuota del corte siguiente; «En cuotas por venir» al
   final (es el orden de las fórmulas de hoy: `upcoming` se reserva primero). Ninguna parte sale negativa.
3. **«N compras».** Las compras en cuotas vivas en el pago abierto, las mismas que enseña la lista de la tarjeta
   (corregido tras la revisión: contar solo las que suman en «En cuotas» hacía que la hoja dijera 1 y la lista 2).
4. **Pago abierto.** `CreditCardStatementLogic.cycle(...).paymentDate` de la principal de la tarjeta (las líneas en otra
   divisa heredan los días de la principal). Sin día de corte, como antes: el mes del calendario.
5. **La lista desde la tarjeta.** Se empuja `CuotasListView(tarjeta:)` dentro de la hoja (ya vive en un
   `NavigationStack`), con el título de la tarjeta, solo Compras (sin el selector Compras · Ventas) y solo esa tarjeta y
   sus líneas. No se cambia de pestaña: llevar a Planificación desde una hoja del Panel obligaría a tocar el
   enrutado, que no está en el `toca`.
6. **La fila de una compra.** Como la maqueta B: «Cuota k de n · S/ x» debajo del nombre; a la derecha lo que queda
   después de este corte, y debajo «Termina en <mes año>». Se ve igual en Planificación › Cuotas (es la misma lista).
7. **Textos.** «Facturado» se queda en `Localizable.strings` para quien lo use; la hoja pasa a «Pagas en el corte» con
   clave nueva. Los textos nuevos van en `Localizable.strings` (bloque `cuotasTarjeta.*`, junto a `creditCardStatement.*`):
   se probó `HojaCuentaTarjeta.strings`, pero su test (fuera del `toca`) fija que esa tabla tiene 5 claves.
8. **`CompraEnCuotasLogic.estado`.** No se toca (lo lleva otra pieza): la lista le pasa el pago abierto como referencia
   y así sale bien. El detalle de la compra (`CompraEnCuotasDetailView`) sigue con el mes del calendario: se anota en el
   ticket.
9. **Capturas.** No hay semilla con cuotas y `Yala/Seed` no está en el `toca`: las cuotas se crean a mano en el
   simulador con «Pasar a cuotas» sobre la semilla `tarjeta-limite`.
