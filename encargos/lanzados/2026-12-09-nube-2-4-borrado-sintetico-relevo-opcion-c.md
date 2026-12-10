Yala
# Nube 2.4: lo que borras en el segundo teléfono antes de activar la nube ya no vuelve tampoco en movimientos, categorías, borradores, favoritos y comercios (opción C)
---
toca: Yala/Services/CloudSync/MigrationWorkExecutor.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/LineageTwinKey.swift, YalaTests/LoteBorradoSinteticoRelevo/, qa/coverage/cloud-migration-journal-runner.json, qa/coverage/cloud-sync-capture.json, .claude/rules/swiftdata-cloudkit.md, tickets/backlog/row-deleted-during-the-relief-wait-comes-back-after-the-relief.md, tickets/done/row-deleted-during-the-relief-wait-comes-back-after-the-relief.md, tickets/backlog/2026-12-09-borrado-sintetico-relevo-2-4.md, tickets/done/2026-12-09-borrado-sintetico-relevo-2-4.md, YalaTests/CloudSync/MigrationWorkExecutorTests.swift
esfuerzo: high
cierre: cierra-sola
card: tablero-un-movimiento-categoria-borrador-favorit-80rt
---

Lote propio de 2.4 (una pieza, un PR). Jürgen decidió el 2026-12-09 (t2326u, «2. Lo recomendado») hacer la **opción C** del ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief`, encima de la opción B que ya hizo el PR #1410.

## Qué vive la persona hoy y qué debe vivir
- Hoy (con B): activa la nube en el segundo teléfono, borra algo mientras el primero está callado y, al terminar de activar, **cuentas, subcategorías, presupuestos, etiquetas, avisos, pagos programados, flujo de caja y preferencias de Grupos** ya no vuelven. Pero un **movimiento, una categoría, un borrador, un favorito o un comercio** que borró **sí vuelve** y hay que borrarlo otra vez. No se pierde ningún dato.
- Debe (con C): esas cinco cosas también salen del servidor con su borrado, **solo cuando hay prueba clara** de que la persona las borró aquí. Si hay duda, **no se borra nada** (falla cerrado): en el peor caso el movimiento vuelve y se borra otra vez, nunca se pierde uno que no se borró.

## Qué es la opción C (la del ticket, sección «Medido en 2.1 (triage 2026-10-08)»)
«B más las tablas de identidad **sintética** casando por `LineageTwinKey`». Lee antes: el ticket (en `origin/2.4` está en `tickets/backlog/`; en la rama de #1410 ya está movido a `tickets/done/`), el cuerpo del PR #1410 (`gh pr view 1410 -R jur211296/Yala`), `Yala/Services/CloudSync/LineageTwinKey.swift` (`syntheticTables`, la clave de cada tabla) y `MigrationWorkExecutor` (`resolveLineageCoverage`, `checkForwardLineage`, `reliefDeleteWitnesses`, `tombstoneReliefWitnessedDeletes`; el comentario que explica cuándo una clave «sale UNA vez»). Verifica cada nombre en el código antes de usarlo.

## Base: de qué rama nace (decide lo robusto y anótalo)
C reutiliza el código de B (testigo, emisión de tombstones con `enqueueSnapshotTombstones`). Al empezar, mira si #1410 ya entró en `origin/2.4` (`gh pr view 1410 -R jur211296/Yala --json state,mergedAt`):
- **Ya entró:** parte de `origin/2.4`. Nada más.
- **Sigue abierto** (su CI quedó en rojo por tope de tiempo y lo reintenta el destrabe de las 21:00): parte de la punta de `origin/encargo/2026-12-09-nube-2-4-movimiento-borrado-que-reaparece`. Antes de abrir el PR, rebasa **una sola vez** sobre `origin/2.4`; si en ese momento #1410 ya entró, usa `git rebase --onto origin/2.4 <último commit de B>` para llevar solo los commits de C. Si no entró, el PR de C incluye los commits de B (dilo en el cuerpo del PR) y abre contra `2.4` igual.
- **Nunca esperes el CI ni el merge de #1410.** La regla de «Reglas» de trabajar desde `origin/2.4` se aplica con esta excepción de base.

## Qué se pide
1. **Alcance.** En el relevo, solo con la cobertura `.proven` (como B), las filas vivas del backend que faltan aquí en las tablas **sintéticas** (`LineageTwinKey.syntheticTables`: movimientos, categorías, borradores, favoritos, comercios; confirma la lista real).
2. **Testigo positivo, con clave.** Una fila sintética del backend solo se tombstonea si en el historial hay un `DefaultHistoryDelete` de esa tabla, en una transacción **sin** el autor del espejo ni el del motor (igual que B), cuya clave `LineageTwinKey` sea la de la fila del backend. Recuerda por qué B las dejó fuera: un borrado hecho antes de que llegara la identidad deja un tombstone con `syncID` nulo, así que la clave es lo único que casa. Por eso la regla es **más estricta que la de B**:
   - La clave debe salir **una sola vez** entre las filas vivas del backend de esa tabla **y** una sola vez entre los borrados con testigo. Cualquier colisión (dos filas del backend con la misma clave, dos borrados con la misma clave, o una fila viva local con esa clave) = **ambigua, no sale nada**.
   - Si la clave de la tabla es débil (por ejemplo solo una fecha de creación sin más campos), documenta en el cierre qué tan débil es y aplica el filtro más estricto que permita el código. Si no hay manera segura de casar una tabla concreta, **déjala fuera**, dilo en el cierre y deja la tabla como residual medido.
3. **Emisión.** Igual que B: un tombstone en el outbox de la subida del relevo con `CloudSyncEngine.enqueueSnapshotTombstones` (ya existe en la rama de #1410), con `sendLocal(eventTime:)` y sin repetir un `syncID` que ya tenga tombstone vivo. Un historial ilegible o un encolado que falla **no paran el relevo**: dejan rastro y el relevo sigue.
4. **Lo que NO se toca:** lo que ya hace B en las tablas de identidad propia, lo que cubre `624ce61df` (fila re-identificada y borrada tras el relevo) y el adopt.
5. **Regla escrita.** En `.claude/rules/swiftdata-cloudkit.md`, la regla «Una fila que falta solo bloquea si aquí puede tener gemela» todavía dice que la fila borrada vuelve. Actualízala a lo que quede cierto después de B y C (solo ese párrafo).
6. **Servidor.** Si el backend (gateway o SQL) no acepta ese tombstone para tablas sintéticas, **no lo despliegues ni lo toques**: deja el cliente listo detrás de una comprobación que falle cerrado, marca `BLOQUEANTE:` con el cambio exacto que necesita Dan y deja la card en espera. Los despliegues los hace solo Dan.

## Qué NO hay que tocar
- Nada de interfaz ni textos nuevos. Ningún despliegue (ni gateway, ni Worker, ni SQL, ni CloudKit).
- Ningún otro lote de nube (reloj, alta y cruce ya entraron en #1411).
- Si hace falta tocar un archivo fuera del `toca:`, escribe `BLOQUEANTE:` y di cuál.

## Cómo se sabe que está bien
- En `YalaTests/LoteBorradoSinteticoRelevo/` (escena de relevo; si necesitas un helper de `MigrationWorkExecutorTests.swift`, ábrelo mínimamente): **sale** el tombstone de un movimiento, una categoría, un borrador, un favorito y un comercio borrados aquí antes del relevo, con clave única y testigo.
- **No sale** con: borrado por el espejo, borrado por el motor, fila sin testigo, clave repetida en el backend, clave repetida entre los borrados, fila viva local con la misma clave, historial ilegible, y tablas que no son sintéticas ni de identidad propia. Un reintento no duplica.
- Cada prueba nueva comprobada con su mutante (quitar la unicidad, quitar el testigo, quitar la exclusión del espejo, quitar el filtro de tablas) cae en rojo.
- Ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief`: su nota deja claro que B y C están hechas (o lo que quede como residual). Ticket nuevo del lote `2026-12-09-borrado-sintetico-relevo-2-4` en `tickets/backlog/` al empezar y en `tickets/done/` al cerrar, con la card enlazada.
- Corre `YalaTests` entera una sola vez al final y las pruebas de interfaz de activación de la nube y migración (las siete clases que usó #1410 son un buen punto de partida), dentro del tope de 30 min.
- Revisor con checklist del repo como en #1410 (lectura fallida no es vacío, reloj lógico y orden de subida, etc.).

## Decisión citada
Jürgen, 2026-12-09, t2326u: «2. Lo recomendado», sobre: «ya terminó el arreglo del borrado en la nube (opción B)… un movimiento, una categoría, un borrador, un favorito o un comercio que borres todavía vuelve, y para eso hace falta la opción C. ¿Hacemos la opción C?».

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

## Paso 0 — decisiones (semi, sin nadie que conteste: se toma la recomendada)

1. **Base.** #1410 seguía abierto al empezar: la rama nace de la punta de `origin/encargo/2026-12-09-nube-2-4-movimiento-borrado-que-reaparece` y rebasa una vez sobre `origin/2.4` antes del PR.
2. **Medido: la clave NO se puede leer del borrado.** Las cinco tablas sintéticas solo conservan `syncID` al borrar (`.preserveValueOnDeletion`); `createdAt`, `merchantCanonical` y los campos de la semilla de categoría no. Un borrado con `syncID` nulo no deja nada con qué casar. ⇒ C se hace con **testigo por identidad exacta** (el `syncID` conservado del borrado = el de la fila del servidor) y la clave como **filtro extra que falla cerrado**: la clave de la fila del servidor tiene que leerse, salir una sola vez en su tabla del servidor (con toda la tabla legible) y no estar en ninguna fila viva de aquí.
3. **Lo que se borró sin identidad queda como residual medido.** Cerrarlo pide conservar la clave al borrar en `Yala/Models/` (fuera del `toca:`): propuesta en un ticket aparte, sin bloquear el cierre.
4. **Tablas.** Entran movimientos, borradores, favoritos, comercios y categorías **semilla**. Fuera: categorías del usuario (sin clave por diseño) y tipos de cambio (sin clave de linaje).
5. **Lo recién casado por clave en la misma pasada no cuenta como borrado** (`rebinds` de la prueba): ya no falta.
6. **Servidor.** El drain normal ya sube tombstones de esas tablas: no hace falta cambio en el gateway ni en SQL.
7. La regla de `.claude/rules/swiftdata-cloudkit.md` se actualiza solo en el punto (7) del párrafo «Una fila que falta solo bloquea si aquí puede tener gemela».
