Yala
# Arreglos chicos: avisos a 14 y 30 días, Vaciar datos y el correo del banco, cuenta larga en el SE, y la prueba intermitente del Panel

---
toca: Yala/Services/ScheduledPaymentNotificationService.swift,Yala/Services/ScheduledPaymentNotificationTracker.swift,Yala/App/Logic/ScheduledPaymentNotificationGateLogic.swift,Yala/App/Views/Planning/ScheduledPaymentEditorView.swift,Yala/App/ViewModels/ScheduledPaymentEditorViewModel.swift,Yala/Utils/DataWipeService.swift,Yala/App/Logic/BankEmailDraftLogic.swift,Yala/App/Views/Settings/AccountsSettingsListView.swift,Yala/App/Views/Transactions/Components/NuevoRegistroB1Pieces.swift,Yala/App/Logic/FotoWidgetsArranque/EmpujonFinDeArranque.swift,YalaTests/EficienciaFotoWidgetsArranque/EmpujonFinDeArranqueTests.swift,YalaTests/ArreglosAvisosVaciarCorreoYCuentaLarga/,YalaUITests/ArreglosAvisosVaciarCorreoYCuentaLarga/,Yala.xcodeproj/project.pbxproj,tickets/backlog/2026-11-28-empujon-fin-de-arranque-rojo-en-suite-completa.md,tickets/done/2026-11-28-empujon-fin-de-arranque-rojo-en-suite-completa.md,tickets/backlog/2026-11-28-avisos-14-y-30-dias-de-un-pago-no-llegan.md,tickets/done/2026-11-28-avisos-14-y-30-dias-de-un-pago-no-llegan.md,tickets/backlog/2026-11-28-vaciar-datos-no-borra-claves-reenvio-correo-banco.md,tickets/done/2026-11-28-vaciar-datos-no-borra-claves-reenvio-correo-banco.md,tickets/backlog/2026-11-28-cuenta-larga-se-corta-en-se-con-texto-grande.md,tickets/done/2026-11-28-cuenta-larga-se-corta-en-se-con-texto-grande.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/notificacion-sin-duplicar-apple-pay-correo-y-aviso
---

Decisión de Jürgen (28-nov-2026 14:44 Lima; t2053u): encolar **al final** de la cola 2.3, sin reordenar nada.

## Contexto
Salieron de los cierres de hoy, sin tocar en esos lotes:

1. Hallazgo `h-dc21fb8e56` (PR #1218, lote «Arreglos 2.3 (1 de 3)»): el editor de un pago ofrece avisar 14 y 30 días antes (`ScheduledPaymentEditorView`, picker de `notifyDaysBefore`) y esas opciones nunca avisan. El servicio solo mira una ventana de 7 días (`ScheduledPaymentNotificationService`, `sevenDaysFromNow`). El mismo lote sí corrigió el aviso que cruza de mes (pago del día 1); este tope de una semana quedó fuera a propósito.
2. Hallazgo `h-2efc09255a` (PR #1217, aviso del banco por push): las claves del reenvío (`bankEmail.*`, hoy al menos `bankEmail.createdDraftIDs` y `bankEmail.addressCreated` en `BankEmailDraftLogic`) no están en la lista de borrado de «Vaciar datos» (`DataWipeService`). Quien vacía la app puede conservar la dirección y el estado del reenvío del correo del banco.
3. Hallazgo `h-3c6caa1dd5` (PR #1218): a tamaño de accesibilidad AX5 (el más grande) en el iPhone SE, un nombre de cuenta largo («Cuenta Principal») se corta en su fila. El chip es el mismo de Nuevo registro (`RecordValueChip` / piezas de `NuevoRegistroB1Pieces`; la fila de cuentas está en `AccountsSettingsListView`).
4. Hallazgos `h-69f48fec6a` (PR #1217) y `h-a943f8dfbd` (PR #1218), ya con ticket `tickets/backlog/2026-11-28-empujon-fin-de-arranque-rojo-en-suite-completa.md`: `EmpujonFinDeArranqueTests` («Con el Panel cargado, el empujón no pide otro cálculo y volver al Panel no recarga») falla en la suite completa (`debugEmpujonesAbsorbidos` = 0 y `debugCalculationsStarted` = 2) y pasa sola 7/7 tres veces seguidas. El lote 1 no tocó el Panel; el rojo apunta a estado compartido entre suites (`StoreSaveCounter` / `ModelContext.didSave`).

No está hecho: no hay card ni PR que cubra estos cuatro. El PR #1218 deja los tres primeros como encontrados y el cuarto con ticket en backlog.

## Qué se pide
1. **Avisos a 14 y 30 días.** Si la persona elige avisar 14 o 30 días antes, el aviso tiene que llegar ese día, no quedar silenciado por el tope de una semana. Ajusta la ventana (o el agendado) para cubrir esas opciones del editor. No rediseñes el editor. Pruebas nuevas en `YalaTests/ArreglosAvisosVaciarCorreoYCuentaLarga/`.
2. **«Vaciar datos» y el reenvío del correo del banco.** Al vaciar datos (y, si aplica el mismo listado, al eliminar la cuenta), borra todas las claves `bankEmail.*` que conservan la dirección o el estado del reenvío. Recórralas; no dejes una suelta. No toques `BankEmailDraftService.swift` ni `BankEmailForwardingView.swift` (los tienen otros encargos). Pruebas en la misma subcarpeta nueva.
3. **Nombre de cuenta largo en el SE a AX5.** En la fila de la cuenta, el nombre tiene que verse sin cortarse a tamaño AX5 en iPhone SE; el chip compartido con Nuevo registro queda bien en los dos sitios, con texto normal y con texto grande. No edites `Yala/App/Views/Transactions/NewTransactionView.swift` ni nada bajo `Yala/App/Views/Accounts/` (los tienen otros encargos): el arreglo va en el componente compartido y/o en `AccountsSettingsListView`. Prueba de interfaz en `YalaUITests/ArreglosAvisosVaciarCorreoYCuentaLarga/`, en un iPhone SE, a AX5.
4. **Prueba intermitente del empujón de arranque del Panel.** Sigue el ticket: biseca el orden de la suite, aísla el contador o el centro de avisos que ensucia el caso, o llévala a cuarentena con dueño y fecha si no se arregla antes del lanzamiento de la 2.3. Cierra el ticket al backlog cuando quede estable (o documéntalo en cuarentena). Editar el test existente está bien; lo nuevo, a la subcarpeta propia.

Abre los tickets nuevos de los puntos 1–3 en `tickets/backlog/` con los nombres ya declarados en `toca:` y, al cerrar, muévelos a `tickets/done/` (el del empujón ya existe). Commits sin firma de IA. Una sola simulador. Sin segundo simulador ni iPhone 14 por DeviceMCP. Cierra con `/cerrar-total`.

## Qué NO hay que tocar
- `Yala/App/Services/BankEmailDraftService.swift`, `Yala/App/Views/Settings/BankEmailForwardingView.swift`, `gateway/src/mail/`, `Yala/App/Services/InboxArrivalJoin.swift` (encargo de notificaciones y lote 3 / cuenta-gateway).
- `Yala/Services/NotificationService.swift`, `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift` y el resto de pagos del lote 5 (detalle, PayNow, etc.).
- `Yala/App/Views/Transactions/NewTransactionView.swift`, `Yala/App/Views/Panel/PanelView.swift` y todo `Yala/App/Views/Accounts/` (pulido, lote 3 e lote 2 en curso).
- `Yala/App/Logic/FotoWidgetsArranque/` solo el empujón indicado; no la nota de salud ni la curva del lote de eficiencia 9.
- Textos de `Localizable.strings` si el arreglo no necesita copia nueva. No reordenar la cola ni ampliar el lote.

## Como se sabe que esta bien
- Un pago con aviso a 14 días y otro a 30 días programan y disparan el aviso en ese día (pruebas unitarias del servicio; sin el tope de 7 días).
- Tras «Vaciar datos», no queda ninguna clave `bankEmail.*` (prueba unitaria del listado de borrado).
- En iPhone SE a AX5, «Cuenta Principal» se lee entero en su fila, y el chip de cuenta de Nuevo registro no se corta; con texto normal no cambia el diseño.
- `EmpujonFinDeArranqueTests` pasa sola y también al final de la suite completa (o queda en cuarentena con dueño y fecha, y el ticket lo dice).
- Tickets de los cuatro puntos en `tickets/done/` (o el del empujón en cuarentena, documentado). Gate del repo en verde. PR contra `2.3`.

## Paso 0 — decisiones (resueltas en autónomo (bypass), sesión nocturna del 29-nov-2026)

1. **Avisos 14/30.** El tope vive en `ScheduledPaymentUpcomingNoticeLogic.maxDaysBefore` (ya no hay `sevenDaysFromNow`: el
   encargo cita un nombre viejo). Se sube a 30, la antelación más larga del picker; no se quita del todo porque protege de
   un valor que no salió del editor. Una prueba ata el tope al picker. El aviso sigue siendo el de siempre (se comprueba al
   abrir la app o en segundo plano, como 1–7 días): no se agenda nada nuevo, eso sería rediseño. El test viejo
   `AvisoQueCruzaFinDeMesTests.antelacionFueraDelTope_noAvisa_comoAntes` fijaba el bug (14 no avisa): se ajusta a 31.
2. **«Vaciar datos».** Solo dos claves `bankEmail.*` existen en código. Se barren por prefijo desde
   `DataWipeService.removeRowDerivedKeys`, que corren los dos borrados de filas y el cierre de sesión (por el que pasa
   «Eliminar cuenta»). Se suma el avance de las tres guías del reenvío (`stepGuide.progress.bankEmail*`): es estado del
   reenvío aunque no lleve el prefijo. Fuera: `avisoBanco.*` (localizador y huella del contexto), que el encargo no pide;
   va a «Encontrado».
3. **Cuenta larga a AX5.** El hallazgo salió de la tarjeta «Esto leí» (test `EstoLeiTextoGrandeUITests`), no de Ajustes ›
   Cuentas como infiere el encargo. El arreglo va en el componente compartido (`RecordValueChipLabel`): con texto de
   accesibilidad, hasta dos líneas antes de cortar; con texto normal, una, como hoy. Se mide también Nuevo registro y
   Ajustes › Cuentas en el SE a AX5; `AccountsSettingsListView` solo se toca si su fila también corta.
4. **Empujón del Panel.** Primero reproducir el rojo en la suite completa; arreglar el aislamiento si la causa sale; si no
   cabe en el presupuesto, cuarentena en `qa/cuarentena.json` con dueño y fecha. (Nota: `qa/cuarentena.json` no está en
   `toca:`; si hace falta, se toca igual por ser lo que el propio encargo pide.)
5. `Yala.xcodeproj/project.pbxproj` no se toca: los grupos de tests están sincronizados con la carpeta.
