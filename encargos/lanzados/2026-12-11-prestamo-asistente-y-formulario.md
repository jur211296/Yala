Yala
# Préstamo: asistente y formulario que cambian cuando es préstamo
card: YAL-393
toca: Yala/App/Views/Planning/AsistentePagoPlanificado/, Yala/App/Views/Planning/ScheduledPaymentEditorView.swift, Yala/App/ViewModels/ScheduledPaymentEditorViewModel.swift, Yala/App/Views/Planning/Cuotas24/PrestamoBancoEditorView.swift, Yala/App/Logic/Cuotas24/PrestamoBancoLogic.swift, YalaTests/PrestamoAsistente/, YalaUITests/PrestamoAsistente/, tickets/done/2026-12-11-prestamo-asistente-y-formulario.md, Yala/Utils/L10n+PrestamoAsistente.swift, Yala/Resources/*.lproj/Localizable.strings
cierre: cierra-sola
esfuerzo: high

## Qué hacer (punto 2 del ticket, opción A, más lo que pidió Jürgen)
- Tarjeta «Préstamo del banco» en el primer paso de «Nuevo pago planificado». Al elegirla, el asistente cambia a las preguntas de un préstamo: nombre, cuenta, monto y moneda, TEA (con «Sin intereses»), número de cuotas, día de pago, primera cuota, «¿Cuántas llevas pagadas?» (solo si la primera es pasada), cuota del banco (opcional), desembolso (opcional) y resumen con cuota calculada, interés total y fin. Si el tipo vive en Primeros pasos (`Kind`) y tocarlo sale del toca, resuélvelo dentro del asistente.
- En el formulario, fila «Es un préstamo» arriba: esconde frecuencia y «Cambia cada vez» y muestra las secciones del préstamo. Editar un préstamo abre aquí con la fila encendida. Apagarla lo deja como recurrente normal tras preguntar.
- Jürgen pidió «más cariño de UI» al formulario: agrupación clara, resumen vivo de la cuota, buen jerarquía visual, coherente con el resto de Yala. Muestra el antes y después en el artifact.
- La cuota sigue el método francés: S/ 10,000 al 18.5 % en 24 cuotas = S/ 494.88 (test). `PrestamoBancoLogic.alGuardar` sigue impidiendo reactivar uno terminado.
- Nota de cierre: `tickets/done/2026-12-11-prestamo-asistente-y-formulario.md`.

## Contexto común
- Ticket con todo el detalle: `tickets/backlog/2026-12-11-prestamo-como-recurrente.md`. Maquetas aprobadas: `docs/propuestas/2026-12-11-prestamo-como-recurrente/index.html` (artifact https://claude.ai/artifact/GTgKNZA9Wdjk1EXHpGGhMB). Jürgen aprobó el 11-dic las opciones recomendadas (1A, 2A, 3A) y agregó: «más cariño de UI al formulario, que el asistente se adapte según si es préstamo para hacer las preguntas correctas, que tenga logo del banco si es posible (precargado de todo el mundo) o permita subir logo».
- El trabajo va en 4 piezas: fila en la lista, asistente y formulario, pantalla propia, y logo del banco. Esta es una de ellas: no hagas las otras. Si alguna pieza anterior ya está en `origin/2.4`, constrúyete encima; si no, no la esperes.
- No toques el backlog del ticket (lo cierra la pieza del logo). Deja tu nota de cierre en done con el nombre indicado abajo y enlaza tu card.
- Préstamos con personas (Compartido), ventas en cuotas y pagar una parte del capital quedan fuera.
- Si algo de diseño no está en las maquetas, decide lo más cuidado y coherente con el resto de Yala, y muéstralo en el artifact del cierre.

## Reglas
- Textos nuevos en `Yala/Utils/L10n+PrestamoAsistente.swift` (como los otros L10n+ por lote, sin tocar `L10n.swift`) y sus claves en los Localizable.strings de todos los idiomas.- Base `origin/2.4`. Compila una vez y corre solo los tests filtrados de lo tuyo sin recompilar; lo pesado de pruebas va en la Max si estás ahí.
- Simulador con Yala Dev (`test@yala-app.pe`; no pidas ni busques su contraseña). Permiso para un segundo simulador. No uses el iPhone 14 ni el iPhone personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Revisión con la checklist de confiabilidad (cálculos financieros y formulario de pagos). Accesibilidad: VoiceOver y texto grande según el ticket.
- Commits y PR sin firma de IA. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR.
- Entregable visual: artifact de Claude con capturas antes y después (nunca Markdown ni PDF como entregable).
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

1. **Dónde vive el tipo «Préstamo del banco».** En el asistente (`estado.esPrestamo`), no en `FirstScheduledPaymentFlowLogic.Kind`: tocar `Kind` sale del toca y cambiaría Primeros pasos. La tarjeta se pinta junto a las de `Kind` y apaga la que hubiera.
2. **Preguntas del préstamo (orden).** Tipo → nombre → cuenta → monto financiado → tasa (TEA o «Sin intereses») → número de cuotas → día de pago → primera cuota → «¿Cuántas llevas pagadas?» (solo si la primera ya pasó) → cuota del banco (opcional) → desembolso (opcional) → resumen. Sin «¿Es compartido?», frecuencia, aviso ni «¿Algo más?»: un préstamo es mensual, personal, con aviso un día antes (como el editor de hoy) y se apaga solo al final.
3. **Moneda.** La del préstamo es la de la cuenta elegida en «¿De qué cuenta sale?», como cualquier pago del asistente y como el editor de hoy (una tarjeta con líneas elige ahí la moneda). No se añade otro selector.
4. **Día de pago y primera cuota.** Una sola fuente: el día de la primera cuota. Elegir el día cambia la primera cuota en su mismo mes (un 31 en un mes de 30 cae el 30); elegir la fecha cambia el día. Se guarda `dayOfMonth = día de pago`. Propuesta de un préstamo nuevo: la primera cuota dentro de un mes, mismo día.
5. **Pagadas.** Se proponen las que vencieron antes de hoy (como mucho n − 1) hasta que la persona toca el valor. No se registran gastos.
6. **Desembolso.** No hay campo en el modelo (tocar `ScheduledPayment` es una migración fuera del toca). La pregunta ofrece «No registrar nada» (por defecto) o «Sí, como ingreso» con fecha (hasta hoy) en la cuenta elegida, con el molde de `MetasServicio.registro`. Sin cuenta, el «Sí» no se ofrece.
7. **Subcategoría.** Al elegir la tarjeta se usa la sembrada «Préstamos y créditos» si existe; si no, sin subcategoría (el editor de hoy ya lo permitía).
8. **Formulario.** Fila «Es un préstamo» arriba (solo en gasto y no compartido). Encendida: esconde tipo, monto, frecuencia, «Cambia cada vez», suscripción, fecha de fin y «Activo»; enseña «Préstamo» (monto, TEA, cuotas), «Cuándo» (día, primera cuota, pagadas), cuota del banco, desembolso (solo al crear) y el resumen vivo de la cuota. Editar un préstamo abre aquí encendida: `PrestamoBancoEditorView` pasa a ser un envoltorio del formulario (sus dos llamadas no cambian). Apagarla en un préstamo guardado pregunta con un `.alert` y lo deja como mensual con su cuota y su fecha de fin; el guardado borra los `loan*`.
9. **Reactivar un terminado.** El formulario guarda por `PrestamoBancoLogic.alGuardar` igual que el editor de hoy, con el calendario tal como se abrió.
10. **Textos.** `L10n+PrestamoAsistente.swift` + claves en los 16 `Localizable.strings`; lo que ya existe en `Cuotas24Text` se reusa.
11. **Fuera.** La fila de la lista, la pantalla propia, el logo del banco, préstamos con personas, ventas en cuotas, adelantar capital.
