---
id: 2026-12-11-prestamo-como-recurrente
status: backlog
priority: medium
area: planning
created: 2026-12-11
updated: 2026-12-12
source: Pedido de Jürgen (11-dic-2026, captura de Planificación › Planificados en la build 1 de 2.4). Card YAL-390 (https://linear.app/yala-pe/issue/YAL-390/maquetas-el-prestamo-como-pago-recurrente-con-formulario-y-pantalla). Maquetas en docs/propuestas/2026-12-11-prestamo-como-recurrente/. Sustituye la decisión `prestamos_lugar: A` (7-dic) de tickets/done/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md.
---
# El préstamo del banco como un pago recurrente más, con su formulario y su pantalla

Card: [YAL-390](https://linear.app/yala-pe/issue/YAL-390/maquetas-el-prestamo-como-pago-recurrente-con-formulario-y-pantalla).
Maquetas con «hoy vs propuesta»: `docs/propuestas/2026-12-11-prestamo-como-recurrente/index.html`, publicado en
https://claude.ai/artifact/GTgKNZA9Wdjk1EXHpGGhMB (lo que Jürgen guarde ahí manda sobre este ticket).

**Jürgen elige.** Abajo van las opciones recomendadas por defecto; si en el artifact elige otra, su elección manda y
este ticket se ajusta antes de construir.

## Qué pasa hoy (medido en `origin/2.4`, 11-dic-2026)

1. **El préstamo ya es un pago recurrente, pero se pinta aparte.** `PrestamoBancoEditorView.guardar` guarda un
   `ScheduledPayment` mensual con `paymentCategory: .recurring`, `endDate` en la última cuota y los datos `loan*`.
   Encima de la lista, `PrestamosBancoSection` lo enseña otra vez con «Agregar préstamo» (`ScheduledPaymentsView`,
   decisión `prestamos_lugar: A`). Así sale **dos veces**: arriba con su avance y en «Por pagar» con «Cuota 1 de 24»
   (`ScheduledPaymentRowView.loanInstallmentText`). Las ventas en cuotas, en cambio, se quitan de la lista
   (`VentasEnFlujo.sinVentas`).
2. **Se crea por otra puerta.** «Nuevo pago planificado» abre el asistente (`AsistentePagoPlanificadoView`), cuyos
   tipos (`FirstScheduledPaymentFlowLogic.Kind`: alquiler, luz y agua, teléfono, dos de suscripción, gimnasio) no
   incluyen préstamo. El préstamo solo se crea desde «Agregar préstamo», con su formulario propio.
3. **El detalle es el de un recurrente.** `ScheduledPaymentDetailView` pinta estado y detalles primero y mete
   `PrestamoBancoDetailSection` (avance, debes, interés que falta, calendario) en medio, antes de las fechas.
4. **No se pide el desembolso ni el día de pago como tal.** El día sale del primer vencimiento
   (`dayOfMonth: calendar.component(.day, from: datos.primerVencimiento)`).

## Lo recomendado (por defecto)

### 1 · Una fila más, con etiqueta y avance (opción A)

- Se retira `PrestamosBancoSection` de `ScheduledPaymentsView` (y con ella «Agregar préstamo»).
- La fila de un préstamo en la lista (Todos y Recurrentes) lleva la etiqueta «Préstamo», el texto
  «15 ene · Cuota 9 de 24 · Debes S/ …» y una barra fina de avance. Sale por fecha, como cualquier pago.
- Los préstamos ya creados **no se migran**: ya son recurrentes con `loan*`. Solo cambia dónde se pintan.
- Alternativas en el artifact: B, cuarto segmento «Préstamos» con «Debes en préstamos» (ya descartado el 7-dic); C,
  grupo «Préstamos» al final de «Por pagar».

### 2 · Tarjeta «Préstamo del banco» en el primer paso del asistente (opción A)

- `Kind` (o el asistente, si no conviene tocar Primeros pasos) suma «Préstamo del banco». Elegirla cambia las preguntas
  siguientes a las del préstamo: nombre, cuenta, monto financiado y moneda, TEA (con «Sin intereses»), número de
  cuotas, día de pago, primera cuota, «¿Cuántas llevas pagadas?» (solo si la primera es pasada), cuota del banco
  (opcional), desembolso (opcional) y el resumen con cuota calculada, interés total y fin.
- En el formulario (al usar el formulario o al editar), la misma elección es la fila «Es un préstamo», arriba, que
  esconde frecuencia y «Cambia cada vez» y enseña las secciones del préstamo. Editar un préstamo abre ahí, con la fila
  encendida (hoy abre `PrestamoBancoEditorView`).
- Nombre de la tarjeta: «Préstamo del banco», para no chocar con el chip «Préstamo» de Compartido.
- Campos nuevos: **día de pago** como pregunta propia y **desembolso** (fecha; por defecto no registra un ingreso).
- Alternativas: B, casilla «Es un préstamo» en el formulario (la idea de Jürgen); C, segmento Gasto · Ingreso ·
  Préstamo (no existe con «Solo gastos»).

### 3 · Pantalla propia: cuánto debes y la próxima cuota a mano (opción A)

- Un préstamo abre una pantalla distinta del detalle de recurrente: cabecera con «Debes» en grande y la barra de
  avance («8 de 24 cuotas pagadas · Terminas en abr 2028»), tarjeta de la próxima cuota con «Ya lo pagué / Saltar este mes»
  (las acciones de hoy, más «Pagar ahora» para adelantarla), tres cifras (pagado, interés que falta, TEA), el calendario con las pagadas en gris y «Ver las
  24 cuotas», y al pie «Terminar el préstamo».
- **Terminar el préstamo** es lógica nueva: registra un gasto por el capital pendiente, marca el préstamo terminado y lo
  apaga. Pagar una parte del capital (bajar cuota o plazo) queda fuera.
- Alternativas: B, el detalle de hoy con la tarjeta del préstamo arriba; C, pestañas Resumen y Calendario con la
  gráfica de capital e interés por cuota.

## Casos

- **Otra moneda:** la moneda del préstamo se elige junto al monto. Con la cuenta en otra moneda, la fila y la pantalla
  dicen la cuota en su moneda y lo aproximado con «≈»; se convierte al pagar, como cualquier pago planificado.
- **Ya empezado:** con la primera cuota pasada, se pregunta cuántas van pagadas y se proponen las que tocan por fecha.
  Cuentan para el avance y **no** se registran como gastos.
- **Editar después:** cambiar monto, TEA, cuotas o fecha recalcula el calendario; `PrestamoBancoLogic.alGuardar` sigue
  impidiendo reactivar uno terminado por cambiarle el nombre. Apagar «Es un préstamo» lo deja como recurrente normal,
  con su historial, tras preguntar.
- **Panel y flujo de caja:** sin cambios. Cada cuota sigue siendo un pago planificado mensual: «Te falta pagar», próximos
  pagos del Panel y lo estimado del flujo de caja. Al pagar la última, se apaga.
- **Solo gastos:** la tarjeta y la fila «Es un préstamo» siguen ahí.
- **Préstamos con personas (Compartido):** no se tocan. Ninguna opción los afecta salvo el roce de nombre de la B del
  punto 1.

## Accesibilidad y texto grande

- La fila se lee entera («Préstamo BCP, préstamo, cuota 9 de 24, debes …, importe»); la barra no se lee aparte.
- A tamaños de accesibilidad, el importe baja a su propia línea (`AdaptiveRowStack`) y la etiqueta va bajo el nombre.
- La tarjeta del asistente se lee «Préstamo del banco, botón». La cabecera «Debes» lleva su cifra en la misma etiqueta.

## Fuera de este ticket

- Pagar una parte del capital para bajar la cuota o el plazo.
- Que las ventas en cuotas (`VentasPlanificadosSection`, también arriba de la lista) sigan el mismo camino: se
  pregunta aparte si Jürgen lo quiere igual.
- Préstamos con personas.

## Cómo se sabe que está bien

- Planificados no tiene la sección «Préstamos» arriba y un préstamo sale una sola vez, en la lista, con su etiqueta y su
  avance. `Cuotas24UITests.test_planificados_prestamoArribaDeLaLista_conSuAvance` se reescribe para esto.
- «Nuevo pago planificado» › «Préstamo del banco» crea un préstamo con la cuota del método francés (S/ 10,000 al 18.5 %
  en 24 cuotas = S/ 494.88) y el día de pago elegido.
- Abrir un préstamo enseña su pantalla, no el detalle de recurrente; «Terminar el préstamo» registra el capital
  pendiente y lo apaga (prueba de lógica con el saldo exacto).
- Un préstamo creado antes de este cambio se ve igual de bien sin migrar nada.
- Revisión con la checklist de confiabilidad: toca cálculos financieros y el formulario de pagos.

## Estado de las piezas (12-dic-2026)

- **1 · Fila en la lista (1A): hecha.** `tickets/done/2026-12-11-prestamo-fila-en-la-lista.md` (YAL-392).
- **2 · Asistente y formulario (2A): hecha.** `tickets/done/2026-12-11-prestamo-asistente-y-formulario.md` (YAL-393).
- **4 · Logo del banco: hecha.** `tickets/done/2026-12-11-prestamo-logo-del-banco.md` (YAL-395). Catálogo de 196 bancos por
  país, hoja «Logo del banco» en el resumen del asistente y en el formulario con «Es un préstamo», foto propia. Sin
  cambio de modelo: usa `brandLogoID` y `customLogoData`.
- **3 · Pantalla propia (3A): falta.** No estaba en `origin/2.4` cuando cerró la pieza del logo. Al construirla:
  - la cabecera pinta el logo del préstamo con la pieza común (`PagoLogoComercio.logo(for:)`, el mismo de la fila), y
    sin logo el icono de siempre;
  - «Editar» sigue abriendo el formulario, donde «Logo del banco» ya cambia el banco.
- **Pendiente de la pieza 1, sin dueño:** el enlace temporal «Agregar préstamo» al pie de Planificados
  (`ScheduledPaymentsView.addLoanFooterLink`) sigue en `origin/2.4`, aunque la pieza 2 ya puso «Préstamo del banco» en
  el asistente. Su nota decía retirarlo al entrar esa pieza.

Este ticket se mueve a `done` cuando la pieza 3 esté hecha.
