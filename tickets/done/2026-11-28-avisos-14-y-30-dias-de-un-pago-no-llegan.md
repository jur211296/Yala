---
id: 2026-11-28-avisos-14-y-30-dias-de-un-pago-no-llegan
status: done
priority: medium
area: "planificación, notificaciones"
created: 2026-11-28
updated: 2026-11-29
---
# Los avisos de un pago a 14 y 30 días no llegaban

Hallazgo del lote «Arreglos 2.3 (1 de 3)» (28-nov-2026). El editor de un pago ofrece avisar 1, 2, 3, 5, 7, 14 y 30 días
antes. Las opciones 14 y 30 se guardaban, pero el cálculo del aviso (`ScheduledPaymentUpcomingNoticeLogic.dueDates`) tenía
un tope de 7 días heredado de la ventana del cálculo viejo, así que nunca avisaban.

## Qué se hizo (29-nov-2026)

- El tope sube a 30, la antelación más larga del editor (`maxDaysBefore`). No se quitó del todo: protege de un valor que no
  salió del editor. El cálculo no depende de él: siempre mira un solo mes, el del día objetivo.
- El aviso sigue saliendo como el de 1 a 7 días: cuando la app comprueba los pagos (al abrirla o en segundo plano). No se
  agenda nada nuevo.
- `AvisoQueCruzaFinDeMesTests.antelacionFueraDelTope_noAvisa_comoAntes` fijaba el bug con 14: ahora prueba 31.

## Pruebas

`YalaTests/ArreglosAvisosVaciarCorreoYCuentaLarga/AvisosCatorceYTreintaDiasTests`: 14 y 30 días avisan ese día y solo ese
día, cruzando mes, año y febrero; pago de una vez; semanal a 14 días; y una que ata el tope al picker del editor.
