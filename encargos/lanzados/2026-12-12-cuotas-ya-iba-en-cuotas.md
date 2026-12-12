Yala
# Cuotas: pasar a cuotas una compra que ya iba en cuotas en el banco
card: YAL-396
toca: Yala/App/Logic/Cuotas24/CompraEnCuotasLogic.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, Yala/Utils/L10n+Cuotas24.swift, Yala/Resources/*.lproj/Localizable.strings, YalaTests/Cuotas24/YaIbaEnCuotas/, tickets/done/2026-12-11-cuotas-ya-iba-en-cuotas.md
cierre: cierra-sola
esfuerzo: high

## Qué hacer (punto 1 del ticket y opción B de la pregunta C)
- En el editor de cuotas en modo convertir, si el corte de la compra ya cerró, preguntar «Esta compra es de un corte que ya cerró» con «Ya iba en cuotas en el banco» (primera cuota con `primerPagoPorDefecto(fechaCompra:)`, por defecto) y «La paso ahora» (`primerPagoAlPasarACuotas`). Los meses de gracia siguen sobre la base elegida. Al editar, cargar la base de lo guardado (hoy `mesesDeGracia` solo mira hacia adelante y al guardar mueve la primera cuota).
- Debe funcionar con compras de 1 a 12 meses atrás y contar las cuotas que ya corrieron.
- Test: la laptop de S/ 6,399 en 12 cuotas del 25 de septiembre, pasada el 11 de diciembre con «Ya iba en cuotas», da el corte de noviembre del banco al céntimo.
- Si el PR #1446 (fila de cuotas en el detalle y primera cuota) todavía no entró y choca, rebasa una vez y resuelve sobre lo suyo.
- Nota de cierre: `tickets/done/2026-12-11-cuotas-ya-iba-en-cuotas.md`.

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

## Paso 0 — decisiones (resueltas en autónomo, semi; nadie contesta)

1. **Dónde se pregunta.** En el editor en modo «Pasar a cuotas» y también en «Editar cuotas», solo si pasar a cuotas hoy cambia la primera cuota (corte de la compra cerrado; sin corte, día de pago pasado). No en `.previa` (chip de Nuevo registro): Jürgen eligió «solo desde el detalle del gasto».
2. **Forma.** Sección propia encima de «Cuotas», cabecera «Esta compra es de un corte que ya cerró» (sin día de corte: «Esta compra es de un pago que ya pasó»), dos filas con check: «Ya iba en cuotas en el banco» (por defecto) y «La paso ahora», cada una con su primera cuota debajo; la primera dice además por qué cuota va («ya va por la 2 de 12»). Filas con botón + rasgo seleccionado para VoiceOver, sin `Picker` segmentado (no cabe a texto grande).
3. **Cálculo.** «Ya iba» = el cálculo de una compra nueva (`primerPagoPorDefecto`); «La paso ahora» = el de siempre. Gracia sobre la base elegida. Cuotas que ya corrieron = las de día de pago ≤ hoy.
4. **Editar.** Base cargada de lo guardado (`baseGuardada`): primera cuota anterior a la de hoy y corte cerrado ⇒ «Ya iba» con la gracia medida desde la compra; si no, «La paso ahora». El selector de gracia se amplía si lo guardado pasa de 3 meses, para que guardar sin tocar no mueva nada.
5. **Frase bajo «Primera cuota».** Con «Ya iba» y la primera cuota ya pagada, en pasado: «Entró en tu corte del 20 oct · la primera cuota se pagó el 5 nov.» Clave nueva en los 16 idiomas.
6. **Fuera.** `CompraEnCuotasService.elegidas(de:)` (chip del registro) sigue mirando solo hacia adelante: no está en el `toca:`; va a «Encontrado».
