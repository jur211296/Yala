---
id: 2026-12-11-prestamo-fila-en-la-lista
status: done
priority: medium
area: planning
created: 2026-12-11
updated: 2026-12-11
source: Encargo «Préstamo: una sola fila en Planificados, con etiqueta y avance» (pieza 1 de 4 del ticket tickets/backlog/2026-12-11-prestamo-como-recurrente.md, opción 1A aprobada por Jürgen el 11-dic-2026). Card YAL-392 (https://linear.app/yala-pe/issue/YAL-392/prestamo-una-sola-fila-en-planificados-con-etiqueta-y-avance).
---
# Préstamo: una sola fila en Planificados, con etiqueta y avance

Card: [YAL-392](https://linear.app/yala-pe/issue/YAL-392/prestamo-una-sola-fila-en-planificados-con-etiqueta-y-avance).
Ticket padre (sigue en backlog; lo cierra la pieza del logo): `tickets/backlog/2026-12-11-prestamo-como-recurrente.md`.

## Decisión de Jürgen (11-dic-2026, 20:55)

Aprobó las opciones recomendadas de las maquetas: **1A** (fila en Recurrentes y Todos con etiqueta y avance; es esta
pieza), **2A** (tarjeta «Préstamo del banco» en el primer paso de «Nuevo pago planificado» y fila «Es un préstamo» en el
formulario) y **3A** (pantalla propia con «Debes», próxima cuota, calendario y «Terminar el préstamo»). Además pidió más
cuidado visual en el formulario, que el asistente adapte sus preguntas cuando es préstamo y el logo del banco (catálogo
precargado de bancos de todo el mundo, o subir uno propio). Las piezas 2, 3 y 4 la construyen; el ticket padre en
backlog la recoge al cerrarse con la del logo.

## Qué cambia para quien usa Yala

- En Planificados ya no está la sección «Préstamos» arriba de la lista. Un préstamo del banco sale **una sola vez**, en
  Recurrentes y en Todos, ordenado por fecha como cualquier pago (en Suscripciones, no).
- Su fila lleva la etiqueta «Préstamo» junto al nombre, la línea de estado de siempre («Vence hoy · 11 dic»), debajo
  «Cuota 9 de 24 · Debes S/ 7,035.97» y una barra fina de avance.
- La cuota es la de la fecha de la fila; lo que debes y la barra son los de hoy (como la pantalla del préstamo).
- Si el nombre y la etiqueta no caben juntos (nombre largo o texto grande), la etiqueta baja bajo el nombre.
- «Agregar préstamo» queda como enlace discreto al pie de la lista (Recurrentes y Todos) hasta que el asistente tenga
  «Préstamo del banco» (pieza 2). **Retirarlo** al entrar esa pieza: `addLoanFooterLink` en `ScheduledPaymentsView`.
- Los préstamos ya creados no se migran: ya guardan sus `loan*` y se ven igual.

## Qué se tocó

- `Yala/App/Logic/PrestamoFila/PrestamoFilaLogic.swift` (nuevo): cuota de la fecha, debes de hoy, fracción, terminado.
- `ScheduledPaymentRowView`: etiqueta, línea de cuota y barra; sale `loanInstallmentText`.
- `ScheduledPaymentsView`: fuera `PrestamosBancoSection`; enlace temporal al pie.
- `PrestamosBancoSection.swift`: se borra la vista de la lista; queda `PrestamoBancoDetailSection` (detalle).
- `Yala/Utils/L10n+PrestamoFila.swift` + `prestamofila.badge` en los 16 `Localizable.strings`.
- Pruebas: `YalaTests/PrestamoFila/PrestamoFilaLogicTests` (8 casos, saldo exacto S/ 7,035.97 con 8 pagadas, calculado
  aparte); `Cuotas24UITests.test_planificados_prestamoArribaDeLaLista_conSuAvance` reescrito (sin sección arriba, una
  fila en Recurrentes y en Todos, con etiqueta, «Cuota 1 de 24», «Debes S/ 10,000.00» y S/ 494.88; nada en Suscripciones).

## Probado

- `PrestamoFilaLogicTests` + `PrestamoBancoLogicTests`: 21 casos en verde.
- `Cuotas24UITests` entera (4 casos) en verde; el caso reescrito, además, con texto de accesibilidad (AX XXXL) y con el
  tema claro (`TEST_RUNNER_CUOTAS24_TEXTO`, `TEST_RUNNER_CUOTAS24_TEMA`).
- Revisor con la checklist (ítems elegidos a mano: el selector no disparó ninguno): 1 hallazgo, arreglado — la prueba no
  comprobaba que el toque al segmento llegara, y con texto grande se perdía (reproducido y corregido).

## Decidido sin consultar

- Se mantiene la píldora de estado y la fecha en su línea, y la cuota con «Debes» va en la línea siguiente: las maquetas
  juntaban «15 ene · Cuota 9 de 24 · Debes …» en una sola línea sin píldora, pero con la píldora no cabe en un iPhone, y
  «Vencido»/«Pagado» importan igual en un préstamo.
- «Debes» es lo de hoy, no una proyección del mes que se mira.
- Etiqueta con el relleno suave del acento y texto `accentText`, como la `.bd` de las maquetas.
- Acceso temporal: enlace gris al pie, con el peso del de «Pagos que se repiten».

## Lección

- Con la píldora de estado y el importe a la derecha, una fila de Planificados deja ~190 pt para el nombre: cualquier
  cosa al lado del nombre lo corta. Lo cazó la captura del XCUITest, no el build.
