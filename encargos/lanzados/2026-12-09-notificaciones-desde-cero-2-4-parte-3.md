Yala
# Notificaciones 2.4 desde cero (parte 3 de 3): el recordatorio de deuda cuenta desde que registraste el movimiento
---
toca: Yala/Models/SplitExpense.swift, Yala/Models/SplitSettlement.swift, Yala/App/Logic/SettlementReminderLogic.swift, Yala/Services/Groups/GroupSettlementReminderService.swift, Yala/Services/Groups/SettlementReminderTracker.swift, Yala/Services/CloudSync/Groups/GroupEntityEmissionMap.swift, Yala/Services/CloudSync/Groups/GroupsSyncClient.swift, Yala/Services/CloudSync/Groups/GroupMerkleProjection.swift, Yala/Services/CloudSync/Groups/GroupsSyncCapability.swift, Yala/Utils/SwiftDataConfiguration.swift, group_capability_manifest.json, Cloudkit Schemas/groups-development.ckdb, Cloudkit Schemas/groups-production.ckdb, Cloudkit Schemas/groups_dev-development.ckdb, Cloudkit Schemas/groups_dev-production.ckdb, gateway/src/groups/canon.ts, gateway/src/groups/manifest.ts, gateway/src/groups/routes.ts, gateway/src/groups/types.ts, gateway/src/groups/notice.ts, gateway/src/web/groupsReader.ts, gateway/src/web/groupsWriter.ts, gateway/scripts/generate-groups-merkle-fixtures.mjs, gateway/test/groups.capability.test.ts, gateway/test/groups.goldens.test.ts, gateway/test/groupsColumnsGuard.test.ts, gateway/test/groups.notice.unit.test.ts, gateway/test/web.groupsReader.test.ts, gateway/test/web.groupsWriter.test.ts, YalaTests/SettlementReminderLogicTests.swift, YalaTests/CloudSync/GroupsSyncCapabilityTests.swift, YalaTests/CloudSync/GroupMerkleTests.swift, YalaTests/CloudSync/GroupsSyncClientTests.swift, YalaTests/Avisos24Deuda/, capturas/2026-12-09-notificaciones-2-4-parte-3/, tickets/backlog/groups-settlement-reminder-stale-clock.md, tickets/done/groups-settlement-reminder-stale-clock.md, Yala/Resources/de.lproj/Avisos24Deuda.strings, Yala/Resources/en-GB.lproj/Avisos24Deuda.strings, Yala/Resources/en.lproj/Avisos24Deuda.strings, Yala/Resources/es-419.lproj/Avisos24Deuda.strings, Yala/Resources/es-AR.lproj/Avisos24Deuda.strings, Yala/Resources/es-ES.lproj/Avisos24Deuda.strings, Yala/Resources/es.lproj/Avisos24Deuda.strings, Yala/Resources/fr.lproj/Avisos24Deuda.strings, Yala/Resources/it.lproj/Avisos24Deuda.strings, Yala/Resources/ja.lproj/Avisos24Deuda.strings, Yala/Resources/nl.lproj/Avisos24Deuda.strings, Yala/Resources/pl.lproj/Avisos24Deuda.strings, Yala/Resources/pt-BR.lproj/Avisos24Deuda.strings, Yala/Resources/pt-PT.lproj/Avisos24Deuda.strings, Yala/Resources/pt.lproj/Avisos24Deuda.strings, Yala/Resources/zh-Hans.lproj/Avisos24Deuda.strings
esfuerzo: high
cierre: cierra-sola
card: tablero-el-recordatorio-de-deuda-dice-lleva-sema-lzss
---

Jürgen autorizó encolar esta parte el 9-dic (15:57 Lima, t2326u). Las partes 1 y 2 ya están mergeadas en `2.4`. Pedido original (8-dic, t2317u): todas las opciones recomendadas de las maquetas de notificaciones. La recomendada incluye: **el recordatorio de deuda cuenta desde que se registró el último movimiento, no desde la fecha tecleada, y dice la fecha del último movimiento** («Última actividad: 2 de noviembre»).

Cards (enlázalas al PR): `tablero-el-recordatorio-de-deuda-dice-lleva-sema-lzss` (la de arriba) y `tablero-redisenar-las-notificaciones-desde-cero-b4jc`. Ticket: `tickets/backlog/groups-settlement-reminder-stale-clock.md` (leerlo entero: tiene el problema medido, la solución y la checklist de esquema).

## Qué se construye
- `SplitSettlement.recordedAt` y `SplitExpense.updatedAt`, con valor por defecto explícito (CloudKit no admite propiedades sin valor) y lectura tolerante a registros viejos, en la app **y** en el servidor de Grupos. La actividad de la deuda pasa a ser `max(fecha del usuario, fecha del sistema)`.
- El texto del recordatorio dice la fecha del último movimiento, con la voz de marca (`docs/planning/BRAND-VOICE.md` y `docs/glosario.md`; fechas concretas, no «hace semanas»).
- **Despliegue de esquema y de servidor: solo Dan.** La sesión deja todo escrito y probado, con la nota «Para Dan», y la app tiene que seguir funcionando antes del despliegue.
- Revisor con la checklist de esquema del `/gate`.

## Dónde vive el cambio (verificado en `origin/2.4` el 9-dic; el ticket tiene una nota más nueva)
- La nota del ticket dice que **ya no es un cambio de esquema CloudKit**: Grupos va por el backend, y los campos nuevos entran en `group_capability_manifest.json` (`split_settlements` y `split_expenses`). El ticket `groups-canal-sin-capability-set` ya está cerrado, así que una columna nueva **no debería** pedir subir `canon_version`: compruébalo con `gateway/test/groupsColumnsGuard.test.ts` y `groups.goldens.test.ts` antes de decidir.
- Traductor de records (app ↔ servidor): `GroupEntityEmissionMap.swift`, `GroupsSyncClient.swift`, `GroupMerkleProjection.swift` y `GroupsSyncCapability.swift` en `Yala/Services/CloudSync/Groups/`. Servidor: `gateway/src/groups/` (`manifest.ts`, `canon.ts`, `routes.ts`, `types.ts`, `notice.ts`) y el lector y escritor de la web en `gateway/src/web/`. Si cambian las columnas del Merkle, regenera los fixtures con `gateway/scripts/generate-groups-merkle-fixtures.mjs`.
- Almacén local `YalaGroups`: `Yala/Utils/SwiftDataConfiguration.swift` (esquema de Grupos). Campos nuevos con valor por defecto, para que la migración sea ligera y sin pérdida.
- Esquema CloudKit `Cloudkit Schemas/groups*.ckdb`: tócalo **solo** si mides que Grupos todavía escribe esos campos a CloudKit; si no, no lo toques y explica el porqué en «Decidido sin consultar».
- Textos nuevos del recordatorio en una tabla propia, `Avisos24Deuda.strings`, en los 16 idiomas (no toques `Localizable.strings` ni `Avisos24.strings`). Voz de marca: `docs/planning/BRAND-VOICE.md` (§8 frases prohibidas; «registro» o «gasto», no «movimiento» para lo que anota la persona; nunca «Me trabé» ni «trabe») y `docs/glosario.md`. Ejemplo: «Última actividad: 2 de noviembre». Capturas antes y después del aviso, en claro y oscuro, en `capturas/2026-12-09-notificaciones-2-4-parte-3/`.
- **Para Dan (BLOQUEANTE de despliegue, no tuyo):** deja listo el cambio del manifest y del gateway (y del esquema si hiciera falta) con sus pruebas, más una nota «Para Dan» en el ticket y en el cierre que diga qué se despliega y en qué orden. **No despliegues nada.** La app tiene que seguir funcionando igual antes del despliegue: sin la columna nueva en el servidor, la actividad cae a la fecha de hoy (`date` y `createdAt`), sin errores.

## Criterios de aceptación
- [ ] Registrar hoy un pago con fecha de hace 45 días reinicia el reloj de esa deuda; editar hoy un gasto viejo, también.
- [ ] El recordatorio dice la fecha del último movimiento.
- [ ] Un teléfono con la versión anterior sigue sincronizando sin errores con los campos nuevos.

## Cómo trabajar
- Base: la rama `2.4`. Worktree propio desde `origin/2.4` y PR contra `2.4`. Antes de las pruebas finales, rebasa una sola vez sobre `origin/2.4` con el simulador apagado. **Nunca esperes a otro PR** ni a su CI. Al terminar, deja el PR en cola de auto-merge y cierra **sin esperar al CI**. Commits y PR van **sin firma de IA**.
- Simuladores permitidos (límite: 2 en la Max, 1 en la Mini). Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar y capturar, apagarlo. Antes de compilar mira la carga: si otra sesión compila en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- **iPhone 14 (si lo usas, por DeviceMCP):** tiene la cuenta REAL de Jürgen con TestFlight. No modifiques ni borres datos que ya existan. Todo dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre. Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Si está ocupado («el iPhone 14 está ocupado por …»), sigue con el simulador; no reintentes en bucle.
- El iPhone 18 Pro Max personal de Jürgen **no se usa nunca**.
- **Ningún despliegue** (CloudKit, Supabase, Worker, gateway): lo hace Dan. Si lo construido necesita un cambio de servidor o de esquema de CloudKit, déjalo escrito y listo (código, pruebas y una nota «Para Dan» en el ticket y en el cierre), sin desplegarlo, y haz que la app funcione sin él.
- Presupuesto de pruebas de interfaz: corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue. Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint. Ninguna espera de más de 3 min sin escribir avance.
- Si creas algún secreto en el Llavero, pásalo a 1Password antes de cerrar (no se espera ninguno).
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». **No inventes decisiones de producto**: lo que Jürgen ya eligió está arriba; lo demás, con la opción recomendada del artifact o del ticket.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. No toques nada fuera de la lista.
- Nada de Markdown como entregable para Jürgen: el cierre es un artifact visual.
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.

## Cierre
- Un solo PR. Informe de cierre como **artifact visual de Claude**, en lenguaje de usuario, con el antes y el después (las capturas), lo que cambia para quien usa Yala, y el link al PR. Secciones **«Saltado o asumido sin preguntar»**, **«Decidido sin consultar»** y **«Lección»** (lo que conviene recordar para la próxima vez), cada una con motivo o «Nada». Lista los datos `PRUEBA-…` si tocaste el iPhone 14, y lo que quede «Para Dan».
- Auto-merge al cerrar, sin esperar al CI. Comenta las cards con `tablero comentar` y muévelas según el cierre; la card de arriba pasa a «in qa» a nombre de Jürgen con el link del artifact del cierre.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (modo semi, nadie delante): las recomendaciones se dan por buenas. Se discuten en el PR.
> Medido en `origin/2.4` (92fe7525c7) el 2026-12-09.

**D1 · Nombre de los campos** → `SplitExpense.editedAt` ↔ `split_expenses.edited_at` y `SplitSettlement.recordedAt` ↔ `split_settlements.recorded_at`.
Por qué: `split_expenses.updated_at` ya existe en el servidor como columna del sistema (`not null default now()`, en `GROUP_SERVER_AUTHORED` de `gateway/src/groups/canon.ts`) y no puede viajar; el mismo nombre en la app y en el wire evita la trampa. Alternativa descartada: `updatedAt` en la app y otro nombre en el wire (dos nombres para lo mismo).

**D2 · Tipo y valor por defecto** → `Date?` con `nil` por defecto (nil = «no se sabe»: fila de antes del campo).
Por qué: `nil` ↔ NULL es coherente en el Merkle con las filas que el servidor ya tiene (la trampa de la v5 del canal personal: un no-opcional emite su default como NULL y diverge). El almacén de Grupos no tiene plan versionado: un opcional entra con la migración ligera, como `lastEditedByMemberID`. Alternativa descartada: `Date = .distantPast` (diverge el Merkle en cada fila vieja).

**D3 · Qué es la actividad** → gasto: `max(createdAt, editedAt ?? createdAt)`; liquidación: `max(date, recordedAt ?? date)`. El clamp a `now` de `lastActivityByPair` se queda.
Por qué: es la regla del ticket; sin el campo cae a lo de hoy (criterio «la app sigue funcionando antes del despliegue»).

**D4 · Quién estampa** → `recordedAt` en el `init` de `SplitSettlement` (toda alta local lo lleva); el apply del pull lo copia de la key o, en una fila nacida en remoto sin la key, lo deja en nil. `editedAt` en las ediciones de `GroupExpenseService` (editar gasto, editar y rehacer saldo inicial).
Por qué: con el init, la liquidación nacida en remoto antes del despliegue no se fecha con la hora del pull (eso era la alternativa descartada del ticket: «primera observación»).

**D5 · Manifest** → v5, las dos columnas con `since: 5`, `safe: true`, sin grupo de coherencia. `canon_version` no sube (lo dice el propio manifest desde la v2: el capability-set poda por versión). Se comprueba con `groupsColumnsGuard` y los goldens.

**D6 · Esquema CloudKit (`Cloudkit Schemas/groups*.ckdb`)** → no se toca.
Por qué: medido, el almacén de Grupos es `cloudKitDatabase: .none` en sus tres ramas (`SwiftDataConfiguration.groupsConfiguration`) y ningún código de Grupos crea records de CloudKit.

**D7 · Texto** → el cuerpo de hoy + salto de línea + «Última actividad: 2 de noviembre.», con el año solo si no es el año en curso, en el idioma de la app. Con varias personas, la fecha más reciente entre las deudas incluidas (todas llevan quietas desde entonces). Tabla nueva `Avisos24Deuda.strings`, 16 idiomas.
Por qué: fecha concreta (encargo); «actividad» y no «movimiento» (BRAND-VOICE §8).

**D8 · El clasificador de avisos de la parte 1 reconoce la deuda por el texto** → el servicio manda `tipo: .deuda` explícito a `sendNotification`.
Por qué: con la línea nueva el texto ya no casa con el formato; con el tipo explícito el clasificador no se consulta.

**D9 · Ficheros fuera del `toca:`** → preguntado al bot (`BLOQUEANTE`, opción A recomendada: `GroupExpenseService.swift`, `supabase-groups-staging.ddl`, `qa/cloud/g43_01_*`, `GroupsNextColumnPiecesTests.swift`, `gateway/test/config.test.ts`, `qa/coverage/groups-settlement-reminders.json`). Se avanza con lo de dentro mientras llega.
**Respuesta (9-dic, bot dueño):** opción A autorizada, con lo mínimo de cada fichero, columna opcional y compatible hacia atrás, migración separada con rollback y script remoto SIN aplicar, y la lista exacta en «Decidido sin consultar». Un octavo fichero de la misma naturaleza queda autorizado si se anota.

**D10 · Servidor** → la migración va numerada `g43_01` (la última es `g42_01`), con su marcha atrás, para Dan. No se despliega nada.

**D11 · Tests que asumían la v4 (octavo fichero y siguientes, misma naturaleza)** → subir el manifest a v5 rompe aserciones que fijaban «el cliente va por la v4» o «v3 conserva todo el gasto». Se ajustan lo mínimo, anotados: `YalaTests/CloudSync/GroupsSyncCapabilityTests.swift`, `YalaTests/CloudSync/GroupsChangeAuthorChannelTests.swift`, `YalaTests/CompartidoSeccionPersonas/CompartidoMarcaPersonaTests.swift`, `YalaTests/SettlementReminderLogicTests.swift` (una liquidación del fixture fija `recordedAt`), `gateway/test/groups.capability.test.ts` y `gateway/test/web.groupsWriter.test.ts`. Tests nuevos en `YalaTests/Avisos24Deuda/` (carpeta propia, no choca con nadie).
Por qué: son la red del mismo cambio; dejarlos rojos bloquea el gate. Alternativa descartada: no subir la versión (la columna no viajaría).

**D12 · Yala web también sella `recorded_at`** → `gateway/src/web/groupsWriter.ts` manda `recorded_at` con la hora del servidor al apuntar un pago desde la web.
Por qué: la fecha que se teclea en la web también puede ser de hace semanas; sin el sello, el pago web no movería el reloj. La función de la base (`web_add_group_settlement`) delega en `apply_group_delta` y no cambia.

**D13 · El ticket va a `qa`, no a `done`** → el reloj nuevo solo viaja entre teléfonos cuando Dan despliegue (migración → Worker → app); hasta entonces cada teléfono sella lo suyo. La card lzss va a «in qa» con el mismo criterio.
