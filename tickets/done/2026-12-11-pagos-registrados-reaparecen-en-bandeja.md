---
id: 2026-12-11-pagos-registrados-reaparecen-en-bandeja
status: done
priority: high
area: "scheduled-payments, inbox, cloud-sync"
created: 2026-12-11
updated: 2026-12-11
card: YAL-380
source: "Jürgen, 11-dic-2026 13:20 Lima, su teléfono con 2.3.x y datos reales"
---

# Pagos ya registrados reaparecen en la Bandeja como pendientes

Jürgen vio aparecer «de la nada» en la Bandeja pagos que ya había registrado: Disney+ $20.78 y Supabase $85.00 (11-dic),
Prime Video $7.83 y SUNAT S/800 dos veces (10-dic). En Planificación los tres primeros salían «Pagado» con otro importe
(-$20.42, -$82.74, -$7.68, los del banco).

## Causa (medida en producción, solo lectura, 11-dic)

- Los cuatro borradores los creó **otro dispositivo de la cuenta** (otro nodo de sincronización que el teléfono principal)
  a las **11:27:56 Lima**, en una sola pasada de «pagos que vencen» (`processDuePayments`), con el importe planificado y la
  fecha del vencimiento. El teléfono principal ya había pagado Disney+ y Supabase esa mañana (06:05–09:34 Lima) y Prime
  Video el día anterior, con el importe del banco.
- Ese dispositivo arrancó con lo que tenía guardado y creó los borradores **antes de bajar lo último de la nube**: el paso 4
  del arranque (`AppBootstrapper`) corría sin esperar al primer tirón del motor, a diferencia de sus vecinos que escriben.
- Las copias subieron a la nube y bajaron al teléfono principal, y **nada las quitaba**: los barridos que había solo miran
  ocurrencias saltadas y pendientes idénticos entre sí.
- SUNAT ×2: el pendiente legítimo del 10-dic y una copia idéntica del mismo pase; la fusión de idénticos ya la quita (en la
  nube está borrada). SUNAT sigue sin pagar: su pendiente es correcto.
- 2.3.1 tiene el mismo hueco (paso 4 síncrono y sin barrido).

## Hecho cuando

- Una copia de un pago que ya tiene su registro se quita sola: al arrancar, al volver a primer plano, al guardar un pago y
  al abrir la Bandeja. Lo dudoso (editado, unido a un aviso del banco, de grupo, sin registro enlazado en esa fecha) no se
  toca.
- El arranque no crea borradores antes de tener la nube al día.
- Tests en `YalaTests/BandejaSinReaparecer/`.

## Resolución (2026-12-11)

- **Creación**: el paso 4 del arranque (`AppBootstrapper`) crea los borradores de pagos que vencen después de
  `awaitPersonalStoreQuiescence` (primer tirón del motor en nube, import en iCloud; tope 120 s), y el primer plano no lo
  adelanta mientras espera (`bootDuePaymentsWaitingForStore`).
- **Recepción y limpieza**: `ScheduledPaymentDraftService.retireDraftsOfPaidOccurrences` borra la copia de una ocurrencia
  que ya tiene su registro, con las tres certezas de `PagoYaRegistradoLogic` (copia sin tocar ni unir y no de grupo; el
  pago dice que esa ocurrencia ya pasó y la fecha de pago llega a ella; un movimiento enlazado al pago en esa fecha, con
  ±1 día solo si las ocurrencias están a una semana o más). Corre en cada `processDuePayments` (arranque, primer plano,
  guardar un pago) y al abrir la Bandeja (`InboxViewModel`, antes de montar filas). Log: `com.yala` /
  `BandejaSinReaparecer`, solo el conteo. Limpia sola los de Jürgen al abrir la app con 2.4.
- **Pruebas**: `YalaTests/BandejaSinReaparecer/` (20 casos: regla pura con fechas fijas, dos teléfonos con importe
  distinto, apertura de la Bandeja, copia editada, pendiente sin pagar, SUNAT dos veces y cableado). Mutante: quitar el
  barrido de `processDuePayments` pone en rojo 2 casos.
- **Residual**: un dispositivo que vuelve a primer plano tras horas sin bajar la nube aún puede crear una copia antes del
  siguiente tirón; el barrido la quita en la pasada siguiente y el aviso «listo para aprobar» puede salir en ese
  dispositivo. 2.3.1 tiene el mismo hueco.
