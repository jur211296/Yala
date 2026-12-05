Yala
# Lote de pruebas y pulido 5-dic: «Ya lo pagué», cierre de sesión, aviso del banco, Vaciar datos y Novedades
---
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-de-pruebas-y-pulido-5-dic-ya-lo-pag-yidw
toca: Yala/App/ViewModels/ScheduledPaymentsViewModel.swift, Yala/Utils/DataWipeService.swift, Yala/App/Views/WhatsNew/WhatsNewConfig.swift, YalaUITests/SignOutAndSameEmail/SignOutProgressScreenUITests.swift, YalaUITests/Flows/AccountCardPickersUITests.swift, YalaUITests/ResumenAproximadosYEstabilidad/CursorDelMontoUITests.swift, Yala/Resources/*.lproj/Localizable.strings, YalaTests/PruebasYPulido5Dic/, tickets/backlog/2026-12-05-pruebas-y-pulido-hallazgos-5-dic.md, tickets/done/2026-12-05-pruebas-y-pulido-hallazgos-5-dic.md, encargos/lanzados/2026-12-05-pruebas-y-pulido-hallazgos-5-dic.md
---

Autorizado por Jürgen (5-dic 06:17 Lima, t2268u). Hallazgos de los cierres de la noche del 4 al 5-dic (PR #1331 a #1338). Lee el cuerpo de esos PR antes de empezar. Si alguna prueba de los puntos 3 o 4 vive en un archivo distinto de los del `toca:`, avisa con `BLOQUEANTE:` antes de tocarlo.

1. **«Ya lo pagué → elegir el registro»** (`ScheduledPaymentsViewModel.associateTransaction`) tiene el mismo borde que el lote A (#1333) arregló al aprobar el pago de lunes y jueves. Arréglalo con `paidDateBelowNextDue` tras su avance, con prueba.
2. **`SignOutProgressScreenUITests`** tarda 116–118 s y su límite es 120 s: probable causa del rojo intermitente en la Max. Baja su duración (o separa el caso lento) sin quitarle lo que controla; si la espera es real del producto, sube el límite con justificación medida.
3. **La prueba del aviso del banco que pasa aunque algo esté mal**: identifícala en los cierres de la noche, hazla fallar a propósito para demostrarlo y arréglala para que controle de verdad.
4. **La prueba de interfaz que tarda ~9 minutos en vez de menos de uno**: identifícala en los cierres y bájala. Las pruebas que buscan `budgets_create_fab` (id que ya no existe; `AccountCardPickersUITests:151`, `CursorDelMontoUITests:86`) van en este punto.
5. **«Vaciar datos» no borra la fecha en que cerraste el aviso de IA** (`DataWipeService`). Agrégala al borrado, con prueba.
6. **2.3.1 muestra las Novedades de 2.3.** Revisa si es lo decidido: el #1331 dejó «Novedades al actualizar a 2.3.x» a propósito. Si lo es, no lo toques y anótalo; si no, que se muestren una sola vez y no vuelvan al pasar de 2.3 a 2.3.1.
7. **La clave `devseed.budgetPet`** quedó sin uso en los `Localizable.strings`: bórrala en todos los idiomas.

**Reglas comunes.**
- Commits y PR sin firma de IA. No cambies la versión ni subas a TestFlight. No despliegues nada (los despliegues los hace Dan).
- iPhone 14: tiene TestFlight 2.3.1 con la cuenta REAL de Jürgen. Ahí no se modifica ningún dato suyo; si creas datos de prueba, márcalos `PRUEBA-` y bórralos todos antes de cerrar; nunca tocas Compartido ni cierras sesión ni reinstalas esa app. En Yala Dev no inicias sesión con su cuenta. Su teléfono personal no se usa.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por DeviceMCP; si está ocupado, sigue con otra cosa. Apaga y borra los simuladores que usaste.
- Si un cambio se ve, guarda `capturas/antes.png` y `capturas/despues.png` en el worktree y lístalas en el cierre.
- Cierra con el PR en auto-merge, sin esperar el CI ni el merge; si queda rojo, lo recoge el destrabe nocturno.
- El informe de cierre va como artifact visual de Claude.

## Paso 0 — decisiones (sesión semi, 5-dic; lo menor resuelto sin preguntar)

- **Alcance ampliado (aprobado por el bot dueño, 5-dic):** el `toca:` suma `YalaUITests/AvisoBancoPush/AvisoBancoPushUITests.swift` (punto 3) y `YalaUITests/PrimerUsoSinTropiezos/HojaCuentaSinCuentasUITests.swift` (punto 4). Identificadas en los cierres de la noche: el lote nocturno B midió que `AvisoBancoPushUITests.test_laFila_ensenaSugeridoPorYalaIA` pasa también con el borrado del cierre de sesión armado; el cierre de tirones de Registros y Panel midió `HojaCuentaSinCuentasUITests` en ~9 min.
- **1. «Ya lo pagué»:** mismo molde que aprobar: guardar fecha de pago previa y la ocurrencia resuelta (`nextDueDate` antes de avanzar) y, tras avanzar, pasar por `ScheduledPaymentDraftService.paidDateBelowNextDue`. Prueba en `YalaTests/PruebasYPulido5Dic/` (lunes y jueves, registro del viernes asociado al lunes → el arranque deja pendiente el jueves), con mutante.
- **2. Cierre de sesión:** medir antes dónde se van los ~117 s. Solo se toca la prueba (el producto está fuera del `toca:`). Si la espera es del producto, se sube el límite con la medida escrita; si es de la prueba, se baja.
- **3. Aviso del banco:** primero el mutante que demuestra el falso verde (romper el camino que la prueba dice cubrir y verla pasar), luego que la prueba lo controle y el mismo mutante la tumbe.
- **4. Prueba de ~9 min:** medir dónde espera y bajarla a < 1 min sin quitar aserciones. `budgets_create_fab` → `budgets_create_button` en `AccountCardPickersUITests` y `CursorDelMontoUITests` (el id que usa la prueba de Presupuestos desde el lote A). `TutorialVideoRecordingUITests` también lo usa pero está fuera del `toca:` y es de vídeo (se salta sin su variable): queda anotado, no se toca.
- **5. Vaciar datos:** añadir `bandejaIAAviso.dismissedAt` a la lista de claves que borra `DataWipeService`, con prueba.
- **6. Novedades:** es lo decidido. `WhatsNewLaunchLogic.shouldPresent` compara major.minor (decisión del 16-oct), así que 2.3 → 2.3.1 no las repite y quien llega de 2.2 ve las de 2.3.x una vez. No se toca el código; se fija con una prueba unitaria (2.3 → 2.3.1 no, 2.2 → 2.3.1 sí).
- **7.** Borrar `devseed.budgetPet` de los 16 `Localizable.strings` tras confirmar con grep que nada la usa.
