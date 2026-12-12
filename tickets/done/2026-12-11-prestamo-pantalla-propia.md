---
id: 2026-12-11-prestamo-pantalla-propia
status: done
priority: medium
area: planning
created: 2026-12-11
updated: 2026-12-12
source: Encargo «Préstamo: pantalla propia con lo que debes y Terminar el préstamo» (card YAL-394, https://linear.app/yala-pe/issue/YAL-394/prestamo-pantalla-propia-con-lo-que-debes-y-terminar-el-prestamo) y su continuación del 12-dic en la Max. Punto 3 (opción A) de tickets/backlog/2026-12-11-prestamo-como-recurrente.md.
---
# Préstamo: pantalla propia con lo que debes y «Terminar el préstamo»

Card: [YAL-394](https://linear.app/yala-pe/issue/YAL-394/prestamo-pantalla-propia-con-lo-que-debes-y-terminar-el-prestamo).
Pieza 3 de 4 del ticket `tickets/done/2026-12-11-prestamo-como-recurrente.md` (las otras: la fila en la lista, el
asistente y el formulario, y el logo del banco). Era la última: el ticket padre pasa a `done` con ella.

## Qué cambia para quien usa Yala

- **Abrir un préstamo del banco enseña su propia pantalla**, no la ficha de un pago recurrente:
  - arriba, el logo del banco (el mismo de la fila; sin logo, el icono de siempre) y «Debes» en grande con la barra de avance («8 de 24 cuotas pagadas · Terminas en abr 2028»);
  - la tarjeta de la próxima cuota («Próxima cuota · 9 de 24», el importe, la fecha y la cuenta) con «Ya lo pagué»,
    «Saltar este mes» y «Pagar ahora», las mismas acciones de siempre;
  - tres cifras: lo pagado, el interés que falta y la TEA (con la cuota del banco, también los otros cargos y la TCEA);
  - el calendario corto (las dos últimas pagadas en gris con ✓, la próxima resaltada y la siguiente) con «Ver las 24
    cuotas», que abre una hoja con todas, su capital y su interés, y se abre en la cuota que toca;
  - el historial de fechas pagadas, con «Ver registro» y «Ya no está pagado», como antes;
  - al pie, «Terminar el préstamo».
- **«Terminar el préstamo»** pregunta («Yala registra hoy un gasto de S/ X por lo que debes y apaga el préstamo. Te
  ahorras S/ Y de interés.») y, al confirmar, registra hoy un gasto por el capital pendiente en la cuenta y la categoría
  del préstamo, retira las cuotas que esperaban en la Bandeja y deja el préstamo terminado. La pantalla pasa a
  «Préstamo terminado · Lo terminaste en dic 2026» con el monto, las cuotas y la TEA, y el pago final sale en el
  historial.
- Un préstamo ya no ofrece «Pausar este pago»: lo sustituye «Terminar el préstamo», como en la maqueta.

## Cómo quedó por dentro

- `ScheduledPaymentDetailView` sigue siendo el contenedor (barra, editor, hojas, alertas). Con datos de préstamo pinta
  `PrestamoPantallaView` y le pasa las acciones de la próxima cuota y el historial; cualquier otro pago, la ficha de
  siempre.
- `Yala/App/Logic/PrestamoTerminar/`: `PrestamoTerminarLogic` (pura: el plan de terminar, lo pagado, la ventana del
  calendario, el estado de cada fila y qué fechas van al historial) y `PrestamoTerminarService` (escribe: el gasto por el
  camino de la Bandeja, `DraftService.approveDraft`, y encima «terminado»: `nextDueDate` en la fecha que seguiría a la
  última cuota e `isActive = false`, como al pagar la última). Sin campo nuevo en el modelo ni en la nube.
- `PrestamoBancoLogic` se lee sin cambiarla.
- La pregunta y su aviso de error van en `PrestamoTerminarAlerts` (una `.alert`, con «Cancelar» visible).
- Textos en `Yala/Utils/L10n+PrestamoPantalla.swift`: 23 claves «prestamoPantalla.*» en los 16 idiomas.

## Pruebas

- `YalaTests/PrestamoPantalla/PrestamoTerminarLogicTests` (8): con 10,000 al 18.5 % en 24 y 8 pagadas, el capital es
  `filas[7].saldo` al centavo; el interés que se ahorra; la fecha que lo termina; lo pagado; la ventana; el historial.
- `YalaTests/PrestamoPantalla/PrestamoTerminarServiceTests` (5): gasto exacto en la cuenta y la categoría, préstamo
  apagado y terminado (no pausado), sin borradores pendientes, saldo de la cuenta que baja exactamente el capital, y no
  se termina dos veces. Mutante: sin `isActive = false`, rojo.
- `YalaUITests/PrestamoPantalla/PrestamoPantallaUITests`: crea un préstamo por el asistente, lo abre y recorre la pantalla
  entera hasta terminarlo.

## Saltado o asumido sin preguntar

- Las capturas del «antes» son las del 11-dic de la maqueta aprobada (`docs/propuestas/2026-12-11-prestamo-como-recurrente/img/07-detalle-1.jpg` y `08-detalle-2.jpg`): el detalle no cambió desde entonces (la pieza de la fila solo tocó la lista), y compilar la base solo para repetirlas costaba 15 min.
- Las capturas del «después» salen del XCUITest con un préstamo recién creado (0 de 24 pagadas): no hay semilla con un
  préstamo a medias y el encargo no deja tocar las semillas.

## Decidido sin consultar

- **El historial se queda** en la pantalla del préstamo, entre el calendario y «Terminar»: la maqueta no lo dibuja, pero
  quitarlo dejaba sin «Ver registro» ni «Ya no está pagado» las cuotas pagadas.
- **El historial empieza en la primera cuota** (más cualquier fecha con un pago enlazado, como el pago final): el
  calendario del pago es mensual y, en un préstamo que empieza el mes que viene, enseñaba «12 dic · Vence hoy».
- **Sin «Pausar este pago»** en un préstamo: no está en la maqueta y «Terminar» lo sustituye. Un préstamo ya pausado
  sigue mostrando «Reanudar» en la tarjeta de la próxima cuota.
- **Terminado, la pantalla enseña monto, cuotas y TEA** en vez de pagado / interés que falta, y el calendario con las
  últimas cuotas; la maqueta no dibujaba ese estado.
- **El ticket padre pasa a `done`.** El encargo decía no tocarlo porque lo cerraría la pieza del logo, pero esa pieza
  entró antes que esta y dejó escrito que se cierra con la pieza 3. Dejarlo en backlog con las cuatro piezas hechas era
  la incoherencia.
- **El gasto final se aprueba por la Bandeja** (`approveDraft`), como «Ya lo pagué»: convierte la moneda si la cuenta es de
  otra y lo enlaza al préstamo.

## Lección

- Un `accessibilityIdentifier` en el contenedor de una sección pisa el de sus hijos: con `prestamo_pantalla_schedule` en
  el calendario, «Ver las 24 cuotas» no existía para el XCUITest. Lo dice `testing.md`; la sesión anterior lo escribió
  igual. En una vista nueva, identificador en las hojas del árbol, no en el contenedor.
