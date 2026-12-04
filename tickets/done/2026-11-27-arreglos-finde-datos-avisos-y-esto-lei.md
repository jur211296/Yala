---
id: 2026-11-27-arreglos-finde-datos-avisos-y-esto-lei
status: done
priority: high
area: "datos, avisos, esto leí"
created: 2026-11-27
updated: 2026-11-28
---
# Arreglos 2.3 (1 de 3): Vaciar datos limpia «Pagos que se repiten», aviso del pago del día 1 y «Esto leí» con texto grande

Decisión de Jürgen (27-nov-2026, ~13:50 Lima): encolar tras el TestFlight de la build 12 los bugs reales y los arreglos
menores del backlog de 2.3, en tres lotes que no se pisan, para lanzar 2.3 sin cards abiertas. Este es el primero.

## Qué se hizo

1. **«Vaciar datos» y «Eliminar cuenta» borran lo contestado en «Pagos que se repiten».** Las claves
   `recurringProposals.*` no estaban en ningún barrido: la persona siguiente veía ocultos los comercios que la anterior
   descartó, con su nombre guardado en el teléfono. `RecurringProposalPreferences.Keys` expone dos listas: `rowDerived`
   (descartados y pospuestos, que describen movimientos) y `personPreferences` (el interruptor). `DataWipeService` borra la
   primera en `removeRowDerivedKeys` —también en el «Vaciar datos» que conserva los ajustes— y la segunda con el resto de
   preferencias. Tras el borrado, la copia en memoria se recarga (`reloadFromDisk()`): la app sigue abierta y sin eso
   ocultaba lo de antes hasta el siguiente arranque.
2. **El aviso «N días antes» de un pago del día 1 llega.** `notifyUpcomingPayments` buscaba la fecha solo en el mes de
   hoy: el 30 de noviembre no veía el pago del 1 de diciembre. `ScheduledPaymentUpcomingNoticeLogic.dueDates` calcula el
   día avisado (hoy + N) y pide las fechas de SU mes. Lo pagado se lee del mismo mes: con el de hoy, el cobro de noviembre
   habría callado el aviso del de diciembre. Un solo mes por llamada, así que una fecha no sale dos veces; el dedup del
   tracker no cambia.
3. **«Esto leí» con texto al máximo.** Con tamaños de accesibilidad la cápsula de moneda va encima del monto (el monto
   se queda la línea entera: en el SE pasó de 41,5 pt a 82 pt, frente a ~63 de una línea de la descripción), fecha,
   cuenta y # van uno por fila y pueden encoger un poco antes de cortarse, y el glifo de «Ver todo» se topa en AX1 para
   no crecer más que su columna. Con el texto de siempre la tarjeta queda igual al píxel (diff antes/después solo detrás
   de la hoja).

## Pruebas

- `YalaTests/ArreglosFinde23Datos/VaciarDatosBorraPagosQueSeRepitenTests` y `AvisoQueCruzaFinDeMesTests` (30-nov → 1-dic,
  31-dic → 1-ene, 26 y 28-feb → marzo, pago de una vez, semanal sin duplicar, tope de antelación), con las vecinas
  (`RecurringProposalPreferencesTests`, `ScheduledPaymentNotificationServiceTests`, `DataWipeServiceTests`): 51 verdes.
  Mutantes (mes de hoy; borrado sin las claves): 9 casos en rojo.
- `YalaUITests/ArreglosFinde23Datos/EstoLeiTextoGrandeUITests`: rojo con la tarjeta vieja en el SE y el 17 Pro, verde
  con el arreglo en los dos.

## Fuera de alcance, anotado

- El editor de un pago ofrece avisar 14 y 30 días antes, y esas antelaciones no avisan (tope de una semana del cálculo,
  anterior a este lote). Se conservó el tope.
- A AX5 en el SE, un nombre de cuenta largo («Cuenta Principal») se corta en su fila; VoiceOver lo lee entero. El chip
  es de Nuevo registro y no se tocó.
