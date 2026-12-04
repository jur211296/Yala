---
id: 2026-12-04-pagos-planificados-atrasados-multi-dia
status: done
priority: medium
area: planning
created: 2026-12-04
updated: 2026-12-04
source: hallazgos de cierres de 2.3.1 aprobados por Jürgen el 4-dic («Encola lo que recomiendes»; card tablero-pagos-planificados-pendiente-atrasado-de-e1h7)
---

# Pagos planificados: el pendiente atrasado de un pago de varios días se lee de su día, y asociar una fecha atrasada no adelanta la próxima

## Qué cambia para quien usa Yala

- **Un pago semanal de varios días (por ejemplo, lunes y jueves) trata el pendiente atrasado de un jueves como del
  jueves.** Antes, Yala lo leía como el de la próxima fecha (el lunes): descartarlo en la Bandeja saltaba el lunes,
  aprobarlo adelantaba la próxima fecha y el lunes desaparecía, y el barrido de pendientes podía archivarlo por un salto
  de otro día. Los pendientes de un jueves los crean «Pagar ahora» en ese día y la Bandeja al unir un cargo.
- **Marcar como pagada una fecha atrasada con un registro ya hecho ya no adelanta la próxima fecha.** «Ya lo pagué» →
  «Ya lo apunté» sobre noviembre, con diciembre todavía por pagar, dejaba la próxima fecha en enero: diciembre se perdía.
  Ahora sigue la regla de aprobar el pendiente: avanza solo si era la fecha vigente o un pago adelantado. Y la última
  fecha de pago no vuelve atrás.
- **Asociar un registro deja intactos los pendientes de las demás fechas**: ya lo arregló el lote E (3-dic); aquí se
  fija también con un pago de lunes y jueves.

## Hallazgos y resultado

| Hallazgo | Resultado |
|---|---|
| h-e4dddef6ae · un pendiente atrasado de un pago de varios días se lee como la próxima fecha | Arreglado |
| h-0225ec9358 · asociar un registro a una ocurrencia atrasada adelanta la próxima fecha | Arreglado |
| h-f628d900ea · el selector del revisor con checklist no se dispara con la lógica de ocurrencias | Arreglado: ítem `ocurrencia-de-pago-planificado` |
| h-da70d9ea5f · asociar descarta todos los pendientes del pago | Ya resuelto por el lote E (`retiresOnResolving`); fijado con varios días |

## Cómo se arregló

- `ScheduledDraftOccurrenceLogic`: `Schedule` lleva `selectedWeekdays`. Con dos o más días elegidos, `isOccurrence`
  aplica la regla de `ScheduledPaymentDateCalculator.weeklyDates` (uno de los días elegidos, en una semana que toca
  contando desde la de la próxima fecha). Con un solo día, el paso de siempre.
- `ScheduledPaymentsViewModel.associateTransaction`: la próxima fecha avanza con `approvalAdvancesPointer`, medido antes
  de enlazar el registro (saltada u otro registro enlazado ese mismo día cuentan como cubierta); `lastPaidDate` no
  retrocede, y si la próxima fecha no avanza es el día de la ocurrencia, no el del registro (un registro pagado tarde la
  dejaba por encima de la próxima fecha y el arranque siguiente se comía la vigente). Esos dos bordes los encontró el
  revisor con checklist en la ronda 1.
- `qa/checklist-confiabilidad.yaml`: ítem `ocurrencia-de-pago-planificado` (área fechas) sobre la lógica de ocurrencias,
  el calendario, la Bandeja y la vista del pago. `checklist-elegir.py` no cambia: las reglas viven en el YAML.

## Lo que ya estaba guardado

No hay migración: cambia cómo se LEE un pendiente ya creado, solo en pagos semanales de dos o más días. Ejemplo, pago de
lunes y jueves con la próxima fecha el lunes 7 y un pendiente del jueves 3:

| Gesto | Antes | Después |
|---|---|---|
| Descartarlo | salta el lunes 7 | salta el jueves 3 |
| Aprobarlo | la próxima fecha pasa al lunes 14 | se queda en el lunes 7 |
| Barrido con el lunes 7 saltado | lo archiva | lo deja (el jueves no está saltado) |
| Barrido con el jueves 3 saltado | lo deja | lo archiva |
| Fundir idénticos | clave de ocurrencia: lunes 7 | clave: jueves 3 |

## Pruebas

`YalaTests/PagosPlanificadosAtrasados/`: la lógica pura (el jueves retiene el jueves, descartarlo y aprobarlo, un
miércoles y un jueves posterior siguen siendo la próxima fecha, un solo día como antes, cada dos semanas, y paridad día a
día con el calendario de Planificación cada 1, 2 y 3 semanas) y el ViewModel y los servicios (asociar la atrasada, la
vigente, una ya saltada, la fecha de pago que no retrocede; lunes y jueves: asociar, rechazar y aprobar el jueves, y
asociarlo con un registro pagado tarde; lunes y martes: el registro del martes no cubre el lunes). Diez rojas antes del
arreglo; cuatro mutantes (invertir el día elegido, invertir «avanza», fecha de pago del registro y ventana de ±1 día)
las tumban. Banco del selector: caso
18 de `qa/scripts/checklist-elegir-test.sh` con la checklist real.

## Fuera

- **El avance de un pago semanal de varios días salta una semana entera** (`advanceToNextDueDate`): la próxima fecha de un
  pago de lunes y jueves va de lunes en lunes y los jueves nunca llegan solos a la Bandeja. Ticket
  `2026-12-04-pago-semanal-varios-dias-avanza-una-semana`, con card.
