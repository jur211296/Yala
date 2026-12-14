Yala
# Cuotas: compras en cuotas con intereses
card: YAL-400
toca: Yala/App/Logic/Cuotas24/CompraEnCuotasLogic.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, Yala/App/Logic/Cuotas24/InteresCuotas/, Yala/App/Services/InteresCuotas/, Yala/Utils/L10n+InteresCuotas.swift, Yala/Resources/*.lproj/Localizable.strings, YalaTests/Cuotas24/InteresCuotas/, tickets/done/2026-12-11-cuotas-con-intereses.md
cierre: cierra-sola
esfuerzo: high

## Qué hacer (punto 5 del ticket, opción recomendada a; Jürgen pidió el 11-dic encolarlo con lo recomendado)
- En el editor de cuotas, «Con intereses» con TEA o la cuota que cobra el banco (lo que la persona tenga a mano; si da la cuota, se deriva el interés). Sin intereses sigue siendo lo de hoy, por defecto.
- Cada corte, el interés de la cuota se apunta solo como un gasto de esa tarjeta el día del corte, visible en Registros con un nombre claro (p. ej. «Interés · Laptop, cuota 3 de 12»), sin duplicarse si se recalcula y sin apuntarse en cortes futuros. Al pagar, la deuda no baja de más.
- Test: el caso `cuotasConIntereses_elBancoCobraElInteresQueYalaNoTiene` pasa a cuadrar con el banco al céntimo; sin intereses, los tests de `CorteCuadra` siguen verdes.
- Si el modelo necesita campos, aditivos y opcionales; esquema de iCloud solo en Development y anotado.
- Va después de la pieza «pasar a cuotas una compra que ya iba en cuotas» (mismo editor): si ya entró, constrúyete encima; si no, no la esperes y rebasa una vez.
- Nota de cierre: `tickets/done/2026-12-11-cuotas-con-intereses.md`.

## Contexto común
- Ticket: `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`; diagnóstico y tests en `tickets/done/2026-12-11-corte-cuadra-con-cuotas.md` y `YalaTests/Cuotas24/CorteCuadra/`. Maquetas: `docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/index.html` (https://claude.ai/artifact/T5V9xUKzJw3Nmh15J1Ms8e). Si el PR #1447 (rama `encargo/2026-12-11-cuotas-en-la-tarjeta-y-corte`) aún no entró en `origin/2.4`, lee de esa rama el ticket y los tests, pero no lo esperes: tus tests van en tu subcarpeta.
- Jürgen eligió el 11-dic: pregunta A, opción A (tres partes en la tarjeta); pregunta B, opción B (reusar Planificación › Cuotas; «En cuotas ›» de la tarjeta la abre con esa tarjeta elegida); pregunta C, opción B (solo desde el detalle del gasto, con «Ya iba en cuotas en el banco / La paso ahora»). La lista de compras grandes desde la tarjeta queda fuera. El saldo inicial con cuotas y las cuotas con intereses van cada uno en su propia pieza: haz solo la tuya.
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

## Paso 0 (decidido por la sesión, 12-dic-2026)

- **Marca del interés sin campo nuevo.** El gasto de interés lleva `metaRef = "cuotaInteres:<createdAt de la compra en ms>:<k>"`. `metaRef` ya viaja por iCloud y por el Modo Nube (v17): un campo nuevo pedía esquema de CloudKit, columna con `since`, subir el manifest y desplegar el Worker. Los lectores de metas miran solo `uso:` e `interes` exactos. La compra se reconoce por su `createdAt` (±1 ms, CloudKit guarda ms); `syncID` no sirve porque en iCloud es `nil`.
- **Una sola reconciliación idempotente** (`InteresCuotasService.reconciliar`): crea lo que falta, corrige monto y fecha, borra lo que ya no toca (TEA a 0, sin cuotas, cuota que pasó a futuro) y funde duplicados (gana el `createdAt` menor; empate, no se borra). Solo toca intereses cuya compra está en el teléfono: una compra borrada deja sus intereses (son cargos que el banco ya cobró) y un teléfono al que aún no llegó la compra no borra nada.
- **Cuándo corre:** al guardar cuotas (`CompraEnCuotasService`) y en cada arranque y vuelta a primer plano, junto a los pagos planificados (`AppBootstrapper.processDueScheduledPayments`, que ya espera al almacén). Dos líneas fuera del `toca:`.
- **Fecha:** el día del corte cuyo pago cobra esa cuota; sin día de corte, el día de pago de la cuota. Solo cortes de hoy o antes.
- **Categoría:** la de la compra. Nota: «Interés · Laptop, cuota 3 de 12» en el idioma de la app al crearlo.
- **Cuota del banco:** en «Con intereses», un selector «TEA | Cuota del banco»; con la cuota se deriva la TEA (`CuotasCalculo.tcea`) y se guarda la TEA. Al reabrir sale la TEA.
- **Textos en tabla propia** (`InteresCuotas.strings`), como los otros lotes, en vez de `Localizable.strings`. La nota del detalle («anótalo cuando llegue») cambia de valor en `Cuotas24.strings`: ya no es verdad.
- **Borrar un interés a mano:** vuelve en la siguiente reconciliación (es lo que cobra el banco); para quitarlo, «Sin intereses».
