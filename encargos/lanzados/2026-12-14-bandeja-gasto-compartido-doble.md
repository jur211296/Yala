Yala
# Bandeja: el mismo gasto compartido de un grupo entra dos veces a Pendientes
card: YAL-442
toca: Yala/App/Services/InboxArrivalJoin.swift, Yala/App/Logic/InboxMatchLogic.swift, Yala/App/Logic/InboxJoinRecord.swift, Yala/App/Logic/BandejaGrupoGuardado/BandejaGrupoGuardadoLogic.swift, Yala/Services/InboxGroupDraftsHiddenHere.swift, Yala/App/Logic/InboxGroupDraftHiddenHereLogic.swift, Yala/Services/Groups/GroupBridgeRaceCleaner.swift, Yala/Services/Groups/GroupBridgeSystemEntities.swift, Yala/App/ViewModels/GroupExpenseViewModel.swift, YalaTests/BandejaGastoCompartidoDoble/, tickets/backlog/2026-12-14-bandeja-gasto-compartido-doble.md, tickets/done/2026-12-14-bandeja-gasto-compartido-doble.md
cierre: cierra-sola
esfuerzo: high

Reporte de Jürgen (14-dic, 16:00 Lima, 2.4 build 2 de TestFlight, con capturas): «Este gasto compartido me apareció doble en bandeja.»
- En la Bandeja (Pendientes, 23) salen DOS filas idénticas: «sip», S/ -510.00, chip «Gasto compartido», falta Categoría, 12 dic. 2026, ícono de grupo.
- En el grupo «Jurpi ❤️» (2 miembros) hay UN solo gasto «sip»: «Pia pagó S/ 510.00», estado «Debes».
Es decir, un único gasto de grupo pagado por la otra persona genera dos borradores en la Bandeja de Jürgen.

## Qué se pide
1. Reproducir en simulador (Yala Dev, datos ficticios) el camino por el que un gasto de grupo que pagó otro miembro llega a la Bandeja, y encontrar la causa real de la segunda fila. Candidatos a revisar, sin darlos por ciertos: el gasto entra por dos caminos (aviso push o de grupo y sincronización iCloud/CloudKit), un reintento o reaparición tras reabrir la app, dos dispositivos del mismo usuario creando cada uno su borrador, o la clave de unión de la Bandeja (InboxArrivalJoin / InboxMatchLogic) que no reconoce que es el mismo gasto de grupo.
2. Arreglarlo de raíz: un gasto de grupo genera como máximo un borrador por usuario, venga por donde venga y aunque llegue en varios dispositivos. Lo más robusto aunque tome más tiempo; nada de esconder la fila en la vista.
3. Reparar lo ya duplicado: al abrir, si hay dos o más borradores pendientes del mismo gasto de grupo, quedarse con uno sin tocar el gasto real del grupo, ni los saldos, ni los borradores que el usuario ya editó (si los dos tienen cambios, conservar el editado). Idempotente.
4. Pruebas en YalaTests/BandejaGastoCompartidoDoble/ que fallan antes del arreglo y pasan después (doble llegada, dos dispositivos, reparación de duplicados existentes sin perder ediciones).
5. Ticket en tickets/backlog/2026-12-14-bandeja-gasto-compartido-doble.md con la causa encontrada, y nota de cierre en tickets/done/2026-12-14-bandeja-gasto-compartido-doble.md (puedes moverlo de backlog a done; declara ambos). La card es YAL-442.

Si la causa vive en un archivo fuera del toca, amplía el toca solo con ese archivo y anótalo en el cierre; si fuera algo grande (más de unos 15 archivos o cambio de esquema), cierra con el diagnóstico, el arreglo mínimo seguro y un encargo de continuación.

## Contexto
- Antecedentes ya hechos (no rehacer): tickets/done/2026-12-11-pagos-registrados-reaparecen-en-bandeja.md, 2026-11-24-propuesta-bandeja-sin-duplicados.md, 2026-11-24-bandeja-unir-al-llegar.md, 2026-11-28-notificacion-sin-duplicar-entre-fuentes.md, 2026-12-04-bandeja-dos-cobros-misma-tanda-clave-propia.md, 2026-12-12-apple-pay-banco-sin-doble-aviso.md. Card relacionada abierta: YAL-434.
- Rama base: 2.4.

## Qué NO hay que tocar
- Datos reales de Jürgen. Nada en el esquema de iCloud de producción; si hiciera falta un cambio de esquema, solo Development y se anota en el cierre.
- Simuladores solo con Debug-Dev. En el iPhone 14 de QA no se instala nada encima de la Yala de TestFlight: solo Debug-Dev. Nunca el iPhone personal de Jürgen. Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. En el iPhone 14: no modificar datos existentes, datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar, nada en grupos reales.
- Nada fuera del toca (salvo la ampliación de un archivo descrita arriba).

## Cómo se sabe que está bien
- Las pruebas nuevas fallan sin el arreglo y pasan con él; las pruebas existentes de Bandeja y Grupos siguen verdes.
- En simulador, un gasto de grupo pagado por el otro miembro aparece una sola vez en la Bandeja, también tras reabrir la app y con dos dispositivos.
- Un duplicado existente se repara solo al abrir, sin tocar el gasto del grupo ni perder ediciones.
- Entrega visual: artifact de Claude con antes y después (capturas de simulador) y la causa explicada en lenguaje de usuario; nunca Markdown ni PDF como entregable.

## Pruebas y dispositivos
- Compilar UNA vez con `xcodebuild -jobs 2` y correr los tests filtrados sin recompilar.
- Permiso explícito para un segundo simulador o el iPhone 14 de QA por DeviceMCP, solo Debug-Dev. Si el iPhone 14 está ocupado, sigue con simulador.
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides y lo anotas; lo que solo Jürgen puede decidir queda en el artifact con la recomendada marcada.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge de otro PR.
- Todo ticket nuevo lleva su card creada o enlazada.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (modo semi, sin nadie delante): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · Tamaño** → cabe en un PR: un barrido de reparación en `GroupBridgeRaceCleaner`, su enganche al abrir la Bandeja,
una semilla DEBUG para el simulador y las pruebas. Unos 8 ficheros, sin cambio de esquema.

**D1 · Causa** → dos dispositivos de la misma cuenta puentean el mismo gasto remoto antes de ver el borrador del otro;
cada uno crea su borrador con identidad propia, los dos suben y bajan, y nada los junta (el puente solo borra los que ve
cuando vuelve a pasar por ESE gasto, y el gasto no vuelve a cambiar). Medido en código y reproducido en pruebas con dos
almacenes; que Jürgen tenga un segundo dispositivo activo consta en el ticket de YAL-380 (11-dic), no se midió hoy en
producción. Descartadas por lectura: la unión al llegar (excluye grupos), el puente en un solo teléfono (borra y rehace
en la misma pasada) y el reintento del arranque (pasa por el mismo borrar-y-rehacer).

**D2 · Arreglo de raíz** → convergencia, no identidad fija. Al sincronizar (los dos almacenes), al abrir la Bandeja,
los borradores pendientes de gasto de grupo del mismo gasto y la misma forma se funden con una regla que eligen igual los
dos teléfonos: se quedan los editados; si no hay editados, el más nuevo, desempate el menor `syncID`.
Por qué: es el molde de `GroupBridgeLeftoverLogic` (el puente borra y rehace, así que el más nuevo es el de la última
pasada) y la regla de `swiftdata-cloudkit.md` de fundir duplicados de dos dispositivos. Alternativa descartada: un
`syncID` derivado del gasto, que haría idéntica la fila en los dos teléfonos pero rompe la premisa del linaje del adopt
(«ninguna tabla personal tiene identidades fijas entre teléfonos»), y dos personas del mismo grupo compartirían identidad.

**D3 · Qué cuenta como editado** → `updatedAt` más de 1 s después de `createdAt` (el margen de `PagoYaRegistradoLogic`);
`DraftService.saveDraft` lo estampa. Con dos editados se conservan los dos (no se pierde ninguna edición) y solo salen los
sin editar.

**D4 · Qué es «la misma forma»** → mismo `splitExpenseID`, mismo motivo (`originReasonKey`), mismas peticiones
(`needsUserInput`) y mismo importe al céntimo. Fuera: los «Sí, registrar» (`optInPersonalOnly`) y todo lo que no sea
pendiente de gasto de grupo. Con importes distintos no se toca (uno es viejo y no se adivina cuál; la próxima pasada del
puente por ese gasto los rehace).

**D5 · Copia pendiente con una hermana ya aprobada** → se retira si nació antes de esa aprobación y no está editada (es el
borrador del otro teléfono que llegó tarde); si nació después, se queda (puede ser una pasada nueva del puente).

**D6 · Reparar lo ya duplicado de Jürgen sin botón** → automático. El encargo lo pide explícito («al abrir… quedarse con
uno»), y lo que sale es una copia sin editar e idéntica a la que queda. Contraste: la preferencia general de Jürgen
(«lo suyo con botón») cede ante la orden del encargo; se anota en el cierre.

**D7 · Dónde corre** → en `GroupBridgeRaceCleaner.autoRemoveLeftovers` (tras cada sincronización, con el almacén quieto)
y en `InboxViewModel.setContext` al abrir la Bandeja, antes de montar filas. Amplía el `toca` con `InboxViewModel.swift`
(una llamada). El arranque no se engancha: el primer tirón que aplica algo o abrir la Bandeja lo reparan, y
`AppBootstrapper` es un fichero que tocan muchas sesiones.

**D8 · Las patas en «Grupos»** → no se tocan. El encargo prohíbe tocar el gasto y los saldos; si el otro teléfono creó
también su pata, queda como hallazgo con su card.

**D9 · Simulador** → semilla DEBUG `-uitest-seed gasto-compartido-doble` (`DevSeedGastoCompartidoDoble.swift` + dos
líneas en `DevSeedService.swift`, fuera del `toca`, solo `#if DEBUG`): reproduce el estado con datos ficticios para las
capturas de antes y después. Dos simuladores con la misma cuenta contra staging no se montan: el cruce lo prueban los
tests con dos almacenes.
