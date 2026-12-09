---
id: 2026-12-05-pruebas-y-pulido-hallazgos-5-dic
status: done
priority: medium
area: "pagos planificados, vaciar datos, pruebas de interfaz, l10n"
created: 2026-12-05
updated: 2026-12-05
card: tablero-lote-de-pruebas-y-pulido-5-dic-ya-lo-pag-yidw
source: "encargo pruebas-y-pulido-hallazgos-5-dic (autorizado por Jürgen el 5-dic 06:17), hallazgos de los cierres de la noche del 4 al 5-dic"
---

# Lote de pruebas y pulido del 5-dic

## Hecho

1. **«Ya lo pagué → elegir el registro»** (`ScheduledPaymentsViewModel.associateTransaction`): tras avanzar la
   próxima fecha, la fecha de pago pasa por `paidDateBelowNextDue`, igual que aprobar desde el lote nocturno A. Un pago
   de lunes y jueves pagado el sábado con el registro del lunes ya no se come el jueves. Prueba:
   `YalaTests/PruebasYPulido5Dic/AsociarConFechaPosteriorNoSeComeElJuevesTests` (mutante: sin el arreglo cae en sus
   dos aserciones).
2. **`SignOutProgressScreenUITests`**: el tiempo es del producto. Sin iCloud en el simulador el export no se confirma y
   cada vuelta de la espera agota sus 45 s. Medido en la Max: una vuelta (48 s del bucle, 75,7 s la prueba). En la Mini
   tardó 116-118 s, que cuadra con dos vueltas (inferido). El límite del bucle pasa de 120 s a `2 × 45 + 60` = 150 s,
   con la cuenta escrita en la prueba. No se le quitó ninguna aserción.
3. **La prueba del aviso del banco que pasaba estando mal**: `AvisoBancoPushUITests.test_laFila_ensenaSugeridoPorYalaIA`
   (la nombró el lote nocturno B). Con el enlace «inbox», el arranque también drena por la cola del App Group el pago
   de Apple Pay que anuncia la notificación («Wong»), y la prueba solo miraba la marca del aviso, que se crea por otro
   camino. Demostrado con `-cloudSync.signOutWipeArmed YES`: la versión vieja pasó (8 s) con el borrado armado. Ahora
   exige también la fila del aviso y la de «Wong»: con el borrado armado cae justo ahí (20 s), y sin él pasa (13 s).
4. **La prueba de ~9 min**: `HojaCuentaSinCuentasUITests` (la midió el cierre de tirones de Registros y Panel). Su log
   de esa noche sigue en disco: desde que se toca el nombre de la cuenta, cada espera de inactividad agotó sus 60 s
   («App animations complete notification not received»), 12 veces; ninguna otra de las 88 clases de esa tanda lo
   sufrió. **No se reproduce hoy**: 33,8 s sola y 32,8 s tras su vecina de aquella tanda
   (`Finde23ProductoDecididoUITests`). El formulario de cuenta no tiene ninguna animación sin fin. Sin reproducción no
   se cambió la prueba. Las dos pruebas que buscaban `budgets_create_fab` pasan a `budgets_create_button`
   (`AccountCardPickersUITests`, `CursorDelMontoUITests`).
5. **«Vaciar datos»** borra `bandejaIAAviso.dismissedAt` en `removeRowDerivedKeys`, que corre en los dos borrados (el
   que conserva los ajustes y el que los resetea). Prueba: `VaciarDatosYNovedades5DicTests`.
6. **Novedades de 2.3 en 2.3.1**: es lo decidido. `WhatsNewLaunchLogic.shouldPresent` compara major.minor (16-oct) y el
   #1331 dejó «Novedades al actualizar a 2.3.x». Quien las vio en 2.3 no las vuelve a ver en 2.3.1; quien llega de 2.2
   las ve una vez. Sin cambio de código; fijado con `Novedades231UnaSolaVezTests`.
7. **`devseed.budgetPet`** fuera de los 16 `Localizable.strings`, y con ella el accesor `L10n.DevSeed.budgetPet`. Las
   dos pruebas que vigilan que el nombre de la mascota no salga en la semilla pública (`DevSeedFichaTests`,
   `SemillaDeCapturasTests`) comparan ahora contra «Maia» literal: con el accesor sin clave habrían comparado contra el
   nombre de la clave y pasado siempre. Ampliación del `toca:` aprobada por el bot dueño.

## Abierto

- `TutorialVideoRecordingUITests:464/473` sigue buscando `budgets_create_fab` (fuera del `toca:`; se salta sin su
  variable de grabación).
- La causa de los 9 min de `HojaCuentaSinCuentasUITests`: si vuelve, el log dirá qué paso espera; la pista es el
  formulario de cuenta sobre Nuevo registro con algo animando debajo.
- Revisor con checklist: el arranque da por pagado el jueves con el registro del lunes si cae a un día del jueves.
  Ticket `2026-12-05-pago-de-varios-dias-ventana-del-arranque-toma-el-registro-de-otro-dia`.
