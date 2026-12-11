Yala
# Que los pagos ya registrados no reaparezcan en la Bandeja como pendientes
---
toca: Yala/App/Services/ScheduledPaymentDraftService.swift, Yala/App/Services/InboxPlannedJoin.swift, Yala/App/Logic/BandejaPlanificadoMatchLogic.swift, Yala/App/Logic/InboxMatchLogic.swift, Yala/Services/InboxDuplicateCheck.swift, Yala/App/ViewModels/InboxViewModel.swift, Yala/Utils/ScheduledPaymentDateCalculator.swift, Yala/App/Logic/BandejaSinReaparecer/, YalaTests/BandejaSinReaparecer/, docs/qa/bandeja-reaparecen-2026-12-11/, tickets/backlog/2026-12-11-pagos-registrados-reaparecen-en-bandeja.md, tickets/done/2026-12-11-pagos-registrados-reaparecen-en-bandeja.md
esfuerzo: high
cierre: cierra-sola
card: YAL-380
pruebas-pesadas: no
---

Pedido de Jürgen (11-dic, t2364u): investigar y arreglar. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar».

## Lo que vio Jürgen (11-dic, 13:20 Lima)
En su teléfono con datos reales y con la versión 2.3.x (todavía no tenía 2.4), aparecieron «de la nada» en la Bandeja 7 pendientes que ya había registrado. Son suscripciones y pagos planificados:
- Del 11-dic: Disney+ $20.78 y Supabase $85.00.
- Del 10-dic: Prime Video $7.83 y SUNAT S/800, este dos veces.
En Planificación › Pagos planificados, esos mismos figuran como «Pagado» (Disney+ -$20.42, Supabase -$82.74, Prime Video -$7.68, todos de BCP Crédito en USD). SUNAT figura como «Vencido» por ≈ S/800. Los montos de la Bandeja son algo distintos de los pagados. Eso hace pensar que el pendiente se generó desde el pago planificado o desde el aviso del banco, y que no se unió con el registro que ya existía.

## Qué se pide
1. **Causa raíz**, sin parches. Reproduce en Yala Dev (`test@yala-app.pe`), con tests o con el simulador, cómo un pago planificado ya pagado o una suscripción ya registrada vuelve a crear un borrador en la Bandeja, y por qué SUNAT sale dos veces. Pistas, sin darlas por ciertas:
   - `ScheduledPaymentDraftService` y el cambio «el pago de hoy entra en la Bandeja al guardar» (commit cee538f989).
   - La unión con los planificados: `InboxPlannedJoin` y `BandejaPlanificadoMatchLogic`.
   - El chequeo de duplicados por diferencia de monto o de tipo de cambio.
   - La generación al abrir la app o al sincronizar entre dos teléfonos (commit 06719d5da6, `AppBootstrapper`). No tocar este último salvo que sea la causa: si hace falta, añádelo al `toca` y anótalo.
2. **Mide contra la versión publicada:** confirma que el fallo existe en `2.3.1` (la que tiene Jürgen) y si sigue en `2.4`. Anota si conviene llevar el arreglo también a 2.3.1 (solo anótalo, no abras otro PR).
3. **El arreglo:** un pago o suscripción que ya tiene su registro no genera borrador, y si ya lo generó, la Bandeja lo reconoce y lo quita solo. Para lo que ya está en los teléfonos, como los 7 de Jürgen, propone y aplica una limpieza segura al abrir la app: solo quita borradores cuyo registro existe con certeza, no borra nada dudoso y lo registra en el log. Si hay una decisión de producto, elige lo recomendado y anótala.
4. **Tests** en `YalaTests/BandejaSinReaparecer/`: planificado ya pagado, suscripción ya registrada con monto distinto por tipo de cambio, dos teléfonos, el mismo pago dos veces (SUNAT) y la limpieza. Compila una vez y corre los tests filtrados sin recompilar (`qa/scripts/pruebas-rapidas.sh` si ya existe).
5. Ticket por archivo (backlog → done), card YAL-380 enlazada y movida según el cierre.
6. PR contra `2.4` en auto-merge, sin firma de IA; rebasa una vez antes de abrirlo y cierra sin esperar el CI ni el merge de otro PR.
7. **Entrega:** artifact visual de Claude con la causa, la línea de tiempo de cómo nace el pendiente fantasma, el arreglo, la limpieza y los tests.

## Seguridad
- Permiso para un segundo simulador o el iPhone 14 por DeviceMCP solo si hace falta. En el iPhone 14 (cuenta real de Jürgen con TestFlight):
  - No modificar datos existentes.
  - Datos de prueba solo como `PRUEBA-…`, borrados antes de cerrar y listados.
  - Nada en Compartido ni en grupos.
  - Nunca cerrar sesión, restaurar, desinstalar, reinstalar ni actualizar TestFlight.
  - No conectar ni desconectar integraciones reales y nada de pagos reales.
- El teléfono personal de Jürgen nunca se usa.
- Yala Dev solo con `test@yala-app.pe`.

## Reglas de siempre
- La máquina la asigna el coordinador. Unas 2 h. Si pasas de 5 compactaciones, cierra con PR parcial y deja un encargo de continuación. Borra tu DerivedData al cerrar y quita tu worktree tras el merge. Toma el turno de merge con `turno_merge.py`.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección» (o «Nada»).

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

**Causa medida** (producción, solo lectura, 11-dic): los 4 borradores (Disney+, Supabase, Prime Video y la 2.ª copia de SUNAT) los creó un SEGUNDO dispositivo de la cuenta (nodo HLC `069788…`, distinto del teléfono principal `180014…`) a las 11:27:56 Lima, en una sola pasada de `processDuePayments`, horas después de que el principal los pagara (Disney+ y Supabase a las 06:05–09:34; Prime el 10-dic). Ese dispositivo creó los borradores con lo que tenía en local, antes de bajar de la nube. Nada los quitaba al llegar al principal.

1. **Arreglo en la creación**: el paso 4 del arranque espera a que el almacén esté al día (`awaitPersonalStoreQuiescence`: primer tirón del motor en nube, import en iCloud; tope 120 s) antes de crear borradores, como sus vecinos. El primer plano no lo adelanta mientras espera. → toca `AppBootstrapper.swift` (añadido al toca: es la causa).
2. **Arreglo en la recepción** (y limpieza de lo que ya está en los teléfonos): barrido `retireDraftsOfPaidOccurrences` en cada `processDuePayments` y al abrir la Bandeja. Quita solo con las tres certezas de `PagoYaRegistradoLogic` (copia sin tocar ni unir, el pago dice que esa ocurrencia ya pasó y está pagada, y existe un movimiento enlazado en esa fecha). Lo dudoso no se toca.
3. **Quitar = borrar, no archivar** (recomendado): es una copia que hizo la app, no una decisión de la persona; archivada sería ruido y «Volver a pendientes» la devolvería al bucle. Mismo criterio que la fusión de idénticos. Se registra en el log (`com.yala` / `BandejaSinReaparecer`, solo conteos).
4. **SUNAT ×2**: dos pendientes idénticos de una ocurrencia sin pagar; ya los funde `mergeIdenticalPendingDrafts` (en la nube una copia ya está borrada). No se cambia; test que lo fija y que el barrido nuevo no toca el SUNAT legítimo.
5. **Residual aceptado**: al volver a primer plano (no arranque en frío) con horas sin bajar, el otro dispositivo aún puede crear una copia antes del tirón; el barrido la quita en la siguiente pasada. Ticket aparte si se quiere cerrar del todo.
6. **2.3.1**: tiene el mismo hueco (paso 4 síncrono y sin barrido). Conviene llevarlo; solo se anota.
