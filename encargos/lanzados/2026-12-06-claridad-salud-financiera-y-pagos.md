Yala
# Claridad en Salud financiera y pagos: presupuesto que aún no cuenta, cobertura, widget de pagos y Configurar Panel
---
toca: Yala/App/Views/Panel/Sheets/SaludFinanciera/, Yala/App/Views/Panel/ScheduledPaymentsWidget.swift, Yala/App/Logic/Helpers/ScheduledPaymentWidgetPay.swift, YalaWidgets/Intents/ScheduledPaymentEntities.swift, Yala/App/Logic/PrimerosPasosPlanningLogic.swift, Yala/App/Views/Onboarding/PrimerosPasos/, Yala/Resources/Localizable.xcstrings, YalaTests/ClaridadSaludYPagos/, YalaUITests/ClaridadSaludYPagos/, tickets/backlog/2026-12-06-claridad-salud-financiera-y-pagos.md, tickets/done/2026-12-06-claridad-salud-financiera-y-pagos.md
esfuerzo: medium
cierre: cierra-sola
card: tablero-claridad-en-salud-financiera-y-pagos-pre-iw29
---

OK de Jürgen (6-dic 09:56 Lima), solo en la Max. Cuatro arreglos chicos en un PR. Salieron de cierres del 18 al 20 de noviembre (hallazgos de Frank), así que **primero revisa en `origin/2.3.1` si alguno ya quedó resuelto** y sáltalo si es así, con la evidencia en el cierre. Si para tocar alguno necesitas un archivo fuera de `toca:`, añádelo y anótalo.

1. Un presupuesto creado este mes no cuenta en la nota de Salud financiera hasta el mes siguiente (regla correcta), pero la tarjeta y la hoja lo muestran como «Aún no cuenta» o como alerta sin explicarlo. Que la hoja diga en palabras simples por qué y desde cuándo contará.
2. La hoja de Salud financiera junta pagos de diciembre en «Próximos pagos» con un texto de cobertura que habla del 30 de noviembre. Que fechas y textos cuenten el mismo período.
3. El widget de Pagos planificados dice «Sin pagos próximos» aunque haya un pago dentro de 11 días. Que muestre el próximo pago si lo hay dentro de su ventana, o que la ventana sea coherente con lo que promete.
4. Si dejas Primeros pasos a medias, lo que enciendes en «Configurar Panel» no aparece hasta que lo terminas. Que aparezca enseguida.

Textos nuevos en los 10 idiomas con sus variantes. Tests de cada arreglo.

## Reglas de siempre
- Pruebas: primero simulador y Yala Dev. Tienes permiso para un segundo simulador (tope 2 en la Max) o el iPhone 14 de QA por DeviceMCP. En el iPhone 14 está la cuenta real de Google de Jürgen con TestFlight: no modifiques datos existentes; si creas algo, que se llame `PRUEBA-…`, bórralo al final y lístalo en el cierre. Nunca crees nada en Compartido ni en grupos, nunca cierres sesión, no fuerces restauraciones ni desinstales o reinstales TestFlight. El teléfono personal de Jürgen no se usa.
- Commits y PR sin firma de IA. Si encuentras un ticket nuevo, créale o enlázale su card.
- No te saltes pasos ni inventes accesos, credenciales ni decisiones de seguridad: si falta algo así, `BLOQUEANTE:`. Lo menor y reversible lo decides tú y lo anotas.
- Si el cambio se ve, guarda `capturas/antes.png` y `capturas/despues.png` en el worktree y lístalas en el cierre.
- Al terminar: PR a `2.3.1` en auto-merge y cierra apenas el CI esté en marcha, sin esperar el verde. Si queda rojo, lo recoge el destrabe nocturno.
- Entrega: artifact visual de Claude (no Markdown ni PDF) con lo arreglado y lo medido, en lenguaje de usuario.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0

Medido en `origin/2.3.1` (4f84c1dd8) antes de tocar nada:

1. **Presupuesto que aún no cuenta — a medias.** Desde el 23-nov (decisión de Jürgen del 22-nov, commit «un presupuesto
   nuevo cuenta ya en la nota») un presupuesto creado este mes YA cuenta en la nota del mes en curso. Queda un caso: la
   nota sigue el período del Panel y la hoja enseña los presupuestos de hoy, así que con «Mes pasado» (o un rango
   anterior a su creación, o un presupuesto de fechas que aún no empieza) la cápsula dice «Sin datos» y la sección pinta el
   estado de este mes sin decir por qué no cuenta. → Arreglo: cápsula «Desde el …» y una frase en la sección que dice por
   qué y desde cuándo cuenta.
2. **Próximos pagos frente a «Al 30 de noviembre» — resuelto.** El rediseño de la hoja (22/23-nov) dejó «Te falta pagar
   este mes» con los pagos del mes (`pendingOccurrences` del mes natural) y «N pagos pendientes hasta el 31 de …»; ya no
   hay «dos semanas» ni «Al 30 tendrías». → Sin cambio de producto; un test que fija que fechas y textos cuentan el mismo
   mes.
3. **Widget «Sin pagos próximos» — a medias.** El 25-nov (opción 1 de Jürgen) el widget del Panel suma el siguiente
   vencimiento aunque caiga el mes que viene. Queda: con el Panel en «Mes pasado» (o un rango pasado) el widget mira ese
   mes y, vacío, dice «Sin pagos próximos / Tus próximos pagos aparecerán aquí». → Arreglo: el vacío dice lo que mira
   («Nada pendiente en <mes>») cuando la ventana no es desde hoy.
4. **Configurar Panel con Primeros pasos a medias — sin resolver.** La puerta del Panel progresivo oculta todo lo que el
   mazo no abrió, también lo que la persona enciende a mano. → Arreglo: lo que se enciende en «Configurar Panel» con el
   mazo a medias se apunta y la puerta lo deja ver enseguida; apagarlo lo quita.

Decidido sin consultar (menor y reversible):
- Ficheros fuera de `toca:`: `Yala/App/Logic/SetupDeckLogic.swift`, `Yala/App/Models/SetupChecklistManager.swift` y
  `Yala/App/Views/Panel/PanelSectionsConfigView.swift` (punto 4); textos en `SaludFinancieraDetalle.strings` y
  `Localizable.strings` de los 16 idiomas (el `Localizable.xcstrings` de `toca:` no existe en el repo).
- En «Configurar Panel» con el mazo a medias, cada interruptor dice lo que el Panel enseña de verdad (una sección
  apagada por el mazo sale apagada), para que encenderla tenga efecto visible.
- La pastilla de estado de la sección de presupuestos no cambia: sigue describiendo los presupuestos de hoy, que son los
  que la hoja enseña.
