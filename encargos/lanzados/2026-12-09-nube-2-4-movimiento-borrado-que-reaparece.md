Yala
# Nube 2.4: un movimiento borrado en el segundo teléfono ya no reaparece tras activar la nube (opción B)
---
toca: Yala/Services/CloudSync/MigrationWorkExecutor.swift, YalaTests/CloudSync/MigrationWorkExecutorTests.swift, YalaTests/LoteMovimientoBorradoRelevo/, qa/coverage/cloud-migration-state-machine.json, tickets/backlog/row-deleted-during-the-relief-wait-comes-back-after-the-relief.md, tickets/done/row-deleted-during-the-relief-wait-comes-back-after-the-relief.md, tickets/backlog/2026-12-09-movimiento-borrado-relevo-2-4.md, tickets/done/2026-12-09-movimiento-borrado-relevo-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-un-movimiento-que-borro-en-el-segundo-te-9qh4
---

Lote propio de 2.4 (una pieza, un PR). Jürgen decidió el 2026-12-09 (t2325u, «lo recomendado hazlo y encolalo») y lo quiso como lote propio: **opción B** del ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief`, que ya había aprobado el 2026-12-08. La sesión del lote L23 (PR #1396) lo dejó medido y con el mapa escrito, pero sin implementar porque no cupo con su prueba.

## Qué vive la persona hoy y qué debe vivir
- Hoy: activa la nube en el segundo teléfono, borra un movimiento (o una cuenta, subcategoría, presupuesto, etiqueta…) mientras el primero está callado, y al terminar de activar ese borrado **reaparece**. Hay que repetir el borrado. No se pierde ningún dato.
- Debe: lo que la persona borró en este teléfono antes del relevo, en las tablas de identidad propia, sale del servidor con su borrado. Si no hay prueba clara de que fue un borrado de esta persona, **no se borra nada** (falla cerrado).

## Contexto y base
- Lee primero el ticket `tickets/backlog/row-deleted-during-the-relief-wait-comes-back-after-the-relief.md` (sección «Lote L23 … decidida la opción B») y el cuerpo del PR #1396 (`gh pr view 1396 -R jur211296/Yala`). El mapa de abajo sale de ahí; verifica cada nombre en el código antes de usarlo.
- El PR #1396 ya está en `2.4`. Parte de `origin/2.4`.

## Qué se pide (opción B, tal cual la aprobó Jürgen)
1. **Dónde.** En el relevo, tras `resolveLineageCoverage` (`MigrationWorkExecutor`): las filas vivas del backend que faltan aquí y no se explicaron (`unexplained`) en tablas de **identidad propia** (cuentas, subcategorías, presupuestos, etiquetas, avisos, flujo de caja, preferencias de puente). Solo esas tablas.
2. **Testigo.** Solo se borra con testigo positivo: un `DefaultHistoryDelete` de ese tipo en una transacción **sin** el autor del espejo, cuyo valor preservado de la identidad (`shortcutID` / `id`) sea el de la fila del backend. Sin testigo, no sale nada.
3. **Emisión.** Un tombstone en el outbox de la subida del relevo, por el mismo camino que el drain (`tombstoneReason`; mira `CloudSyncEngine.classifyTombstoneReason` y reusa su criterio, sin editar `CloudSyncEngine.swift`: si hace falta tocarlo, `BLOQUEANTE:` y di qué cambio).
4. **No tocar** lo que ya cubre el commit `624ce61df` (fila re-identificada y borrada tras el relevo) ni las filas sintéticas.

## Qué NO hay que tocar
- Nada de interfaz ni textos nuevos. Ningún despliegue (ni gateway ni SQL). Ningún otro lote del L23 (reloj atrasado, alta nacida en la nube y cruce de teléfonos van en otro encargo en paralelo: `nube-2-4-reloj-alta-y-cruce`; no toques sus archivos).

## Cómo se sabe que está bien
- Escena de relevo (en `YalaTests/LoteMovimientoBorradoRelevo/`; si necesitas un helper de `MigrationWorkExecutorTests.swift`, ábrelo ahí mínimamente) con una fila del líder borrada aquí antes del relevo: **sale su tombstone**.
- Controles que **no** emiten: fila borrada por el espejo (autor del espejo), fila sintética, tabla que no es de identidad propia, y fila sin testigo.
- Cada prueba nueva comprobada con su mutante (quitar el testigo o el filtro de tablas la pone en rojo).
- Ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief` backlog → done, con la card enlazada; el ticket del lote `tickets/backlog/2026-12-09-movimiento-borrado-relevo-2-4.md` → done.
- Corre la suite `YalaTests` entera una sola vez al final y las pruebas de interfaz de lo tocado (activación de la nube / migración), dentro del tope de 30 min.

## Decisión citada
Jürgen, 2026-12-09, t2325u: «2 lo recomendado hazlo y encolalo» sobre la decisión (d): «Un movimiento borrado que reaparece: ¿lo hacemos en un lote propio con la opción B?». Opción B = tombstone solo en las tablas de identidad propia y solo con testigo positivo del borrado en el historial, sin el autor del espejo.

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Rebasa una sola vez sobre `origin/2.4` justo antes de abrir el PR; nunca esperes el CI ni el merge de otro PR. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante (quitar el arreglo la pone en rojo).
- Tickets por archivo: cada card de este lote cierra su ticket (backlog → done) en el mismo PR. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano (si hay cambio visible, con capturas antes y después lado a lado). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Nadie va a contestar preguntas durante la sesión (Jürgen no puede): ante una duda o un menú, elige la opción recomendada, sigue y anótalo en «Decidido sin consultar».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **Base.** La rama nació de `origin/2.3.1`; se reapuntó a `origin/2.4` (85a9af74b) antes del primer cambio, como pide el encargo.
2. **Dónde se emite.** Dentro de `MigrationWorkExecutor.checkForwardLineage`, solo cuando la cobertura sale `.proven` (el relevo va a subir). Ni en `unproven`, ni en `accountRowsMissing`, ni en el adopt: el encargo pide el relevo.
3. **Qué filas.** Las vivas del servidor que faltan aquí en las tablas de identidad propia, calculado sobre TODAS esas tablas y no solo sobre las que tienen algo que subir (`lineageMissingRows` mira solo las que suben, y una cuenta borrada sin nada más que subir en `accounts` se quedaría fuera). En identidad propia no hay casado por clave, así que «sin explicar» = «falta».
4. **Tablas.** Las diez no sintéticas: cuentas, subcategorías, presupuestos, etiquetas, avisos, los tres de flujo de caja, preferencias de puente **y pagos programados**. El ticket no nombra `scheduled_payments`, pero su identidad es propia (`id` persistido con `.preserveValueOnDeletion`, la misma regla I12) y la decisión aprobada es «tablas de identidad propia». Va a «Decidido sin consultar».
5. **Testigo.** Un `DefaultHistoryDelete` de ese tipo, con la identidad preservada igual a la del servidor, en una transacción cuyo autor no empieza por el prefijo del espejo ni es el del motor (`CloudSyncOutbox`, que aplica lo que manda el servidor). Sin testigo no sale nada.
6. **Historial ilegible o fallo al encolar.** No para el relevo: sale `.proven` igual, sin tombstones (hoy ya pasa así), con rastro. Parar el relevo por esta mejora sería peor que el daño.
7. **Emisión.** Función nueva en `CloudSyncEngine` (`enqueueSnapshotTombstones`), gemela de `enqueueSnapshotRows` para borrados: aprobada por Jürgen (opción A) al salir del `toca:`. El `reason` lo calcula el ejecutor con el criterio de `classifyTombstoneReason` (autor de migración → `migration`; la transacción borra un padre de cascada → `cascade`; si no, `user`). La subida de la primera página empuja todo el outbox, así que el tombstone viaja con ella.
8. **Pruebas.** En `YalaTests/LoteMovimientoBorradoRelevo/`, con sus propios dobles (los de `MigrationWorkExecutorTests` son `private`; no los abro): escena con la fila borrada aquí (sale), y controles espejo, sintética, motor, sin testigo y fila que sigue aquí. Mutantes: quitar el testigo y quitar el filtro de tablas.
9. **Lo que no cubre B (dicho en el cierre):** un movimiento (`tx_items`) borrado sigue reapareciendo: es tabla sintética y queda para la opción C.
