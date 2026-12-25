Yala
# Grupos y saldo de tarjeta: pagos de grupo unidos a un cargo, repartos editados a la vez desde la web y saldo inicial con dos teléfonos sin conexión
---
card: YAL-748
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-24
pruebas-pesadas: si
toca: Yala/Services/DraftService.swift, Yala/App/Services/ScheduledPaymentDraftService.swift, Yala/App/Logic/GroupSplitLinesBridgeLogic.swift, gateway/src/web/groupsWriter.ts, Yala/App/Logic/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasLogic.swift, Yala/App/Logic/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasService.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorListoView.swift, Yala/App/Logic/Prestamos/PrestamosEnEstadisticas.swift, YalaTests/GruposYSaldoTarjeta24/, gateway/test/grupos-y-saldo-tarjeta-24/, tickets/backlog/cierre-2-4-hallazgos-del-revisor-de-la-integracion.md, tickets/backlog/editar-un-gasto-de-grupo-a-la-vez-desde-la-web-o-con-otra-gente.md, tickets/backlog/devolver-una-parte-y-pasar-otra-sin-conexion.md, tickets/done/grupos-y-saldo-de-tarjeta.md
---

Escrito: 2026-12-24. Jürgen pidió ese día, después de todo lo de 2.4, «un barrido y una subida nueva a TestFlight que asegure que tiene todo 2.4» (t2572u), y al preguntarle qué entra antes eligió «Sumar los 3 lotes de la mañana»: «Lanza también los 3 lotes de la mañana (grupos y saldo, detalles de conciliación y Bandeja, y revisión nocturna y CI) antes del barrido y TestFlight» (t2572s13927). Esta es la primera de las cinco sesiones: el lote de grupos y saldo de tarjeta, que va primero porque toca dinero. No depende de ninguna otra. Después vienen el barrido de 2.4 y el cierre con la nueva subida a TestFlight, que esperan a que cierren los tres lotes.

## Contexto

Hallazgos de cierres del 23 y 24-dic, en la bandeja de hallazgos de Frank (`~/Claude/flota/hallazgos/frank.jsonl` en la Max). Casi todos se leyeron en el código sin reproducirse: reprodúcelos primero con una prueba. El `toca:` nombra las zonas probables; confirma en el código dónde vive cada caso y, si está en otro archivo concreto, tócalo y dilo en el cierre (nunca carpetas enteras).

## Qué hay que hacer

1. **Pagos de grupo unidos a un cargo del banco** (`h-513ab542b2`, card YAL-748, `tickets/backlog/cierre-2-4-hallazgos-del-revisor-de-la-integracion.md`). Son cuatro casos:
   1. Descartar un gasto de grupo atrasado y ya unido a un cargo se salta la próxima fecha: la rama de descarte de `DraftService` sigue leyendo `draft.date`, que tras unir es la fecha del banco (vence el 20-nov, se descarta, vuelve a pendientes, absorbe el cargo del 21-nov y se descarta otra vez: diciembre no sale ni avisa). Arreglo propuesto: una función común «fecha de la ocurrencia del borrador» para aprobar, descartar, `restoreScheduledOccurrence` y `archiveDraftsOfDismissedOccurrences`. Va con el pago personal atrasado unido a un cargo que se come la próxima fecha (`h-a4659544e8`, `pago-personal-atrasado-unido-a-un-cargo-se-come-la-proxima-fecha`).
   2. Guardar un gasto de grupo que absorbió un cargo no quita la tarjeta ni el aviso del cargo: `ScheduledPaymentDraftService.handleGroupScheduledExpenseApproved` y `DraftService.handleDraftConvertedToGroupExpense` no pasan por el cierre que trajo #1678. Arreglo propuesto: leer `DraftService.draftKeys([draft])` antes de guardar y cerrar como en `approveDraft`.
   3. La pantalla «Listo» del conciliador enseña sin «≈» un saldo que la anterior marcó como aproximado, cuando se calculó el total de una compra en cuotas (`ConciliadorListoView.monto`): guardar `esAproximado` en `Resumen` y `ResumenLinea`.
   4. Si falla la primera lectura de las ventas, el Flujo de caja llama «Lo que te devuelven de una venta» a cualquier cobro con pago enlazado, hasta la siguiente lectura buena (`PrestamosEnEstadisticas`, el respaldo).
2. **Dos personas editan a la vez el mismo gasto de grupo y una lo hace desde la web** (`h-d1c7c838b9`, `tickets/backlog/editar-un-gasto-de-grupo-a-la-vez-desde-la-web-o-con-otra-gente.md`): los repartos pueden no sumar el total. Desde el lote de dinero 3 la app reutiliza el reparto de cada persona al editar, pero `gateway/src/web/groupsWriter.ts` borra los repartos vivos y crea otros con id nuevo (`editShareId`): si un teléfono editó sin conexión y su edición es posterior, al subir revive los suyos y quedan los dos juegos. También quedan casos con una versión anterior de la app, o si una persona añade a alguien y otra cambia el reparto sin él. Que la web reutilice el id del reparto de cada persona, y resuelve o acota el caso del añadido (el ticket propone que el reparto entero sea una unidad en el servidor, o que la app avise cuando los repartos no suman el gasto). Prueba del gateway en `gateway/test/grupos-y-saldo-tarjeta-24/`.
3. **Saldo inicial de tarjeta con dos teléfonos y uno sin conexión** (sesión del saldo inicial en cuotas, PR #1699, `tickets/done/saldo-inicial-tarjeta-cuotas-offline.md`, sección «Lo que no cubre»):
   1. Devolver una parte de las cuotas al saldo puede bajar la deuda (`h-6586d2204e`, `tickets/backlog/devolver-una-parte-y-pasar-otra-sin-conexion.md`): con 4.000 de saldo inicial y 1.000 ya en cuotas, un teléfono sin conexión devuelve esos 1.000 al saldo y otro, también sin conexión, pasa 500 a cuotas; si el segundo guarda el último, la deuda queda en 3.000 en vez de 4.000. Hoy una parte devuelta se borra y al sincronizar no se distingue de una borrada en Registros. Propuesta: que «Devolver al saldo inicial» deje constancia de que la parte volvió, sin registro a la vista ni campos nuevos (usa `metaRef`, que ya existe, como hizo #1699).
   2. Editar el saldo inicial en un teléfono mientras otro, sin conexión, pasa una parte a cuotas puede perder uno de los dos cambios (`h-1a83c2699a`). Que ninguno de los dos cambios se pierda.
   Sin cambiar el esquema de iCloud de producción. Si hiciera falta un campo nuevo en iCloud, no lo despliegues: usa lo que ya existe o deja `BLOQUEANTE:` con lo que haría falta.
4. Pruebas nuevas en `YalaTests/GruposYSaldoTarjeta24/`, al menos una por caso, incluidos los de dos teléfonos simulados y la sincronización posterior. Si arreglas un ticket del backlog, muévelo a `tickets/done/`. Nota del trabajo en `tickets/done/grupos-y-saldo-de-tarjeta.md`.

## Qué NO hay que tocar

- Los datos reales de Jürgen y el esquema de iCloud de producción.
- El modelo de lectura de estados de cuenta (`gpt-6-luna` en razonamiento bajo).
- No despliegues el gateway ni la web: los cambios entran por PR.
- Los detalles de conciliación y Bandeja (lote siguiente) y el CI.

## Cómo se sabe que está bien

- Descartar un pago de grupo (o personal) atrasado ya unido a un cargo no se salta la fecha siguiente; guardar un gasto de grupo que absorbió un cargo quita la tarjeta y el aviso del cargo; «Listo» marca con «≈» lo aproximado; el respaldo del Flujo de caja no llama venta a cualquier cobro.
- Con dos ediciones a la vez del mismo gasto de grupo, desde la app o desde la web, los repartos suman el gasto y hay uno por persona.
- Con dos teléfonos y uno sin conexión, devolver una parte al saldo y pasar otra no baja la deuda, y editar el saldo inicial no pierde el cambio del otro teléfono.
- Cada caso con su prueba nueva en verde; PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador (si aplica) una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

Decidido sin preguntar (sesión nocturna):

1. **Constancia de una parte devuelta y de una edición del saldo:** la fila del saldo inicial se reemplaza por otra. Se descartó un
   registro oculto y guardar el recuerdo solo en el teléfono que devolvió.
2. **Reparto de grupo:** manda la última edición entera, también si deja fuera a quien otra persona acababa de añadir. Se descartó
   resolverlo en el servidor: pide tocar la función que usan todas las versiones.
3. **Web:** el gateway reutiliza la cuota y, si la base no tiene `web8_03`, guarda como antes.
4. **Partes que llegan sin su gasto (versiones viejas de la app):** no se quitan. Podía borrar una buena.
