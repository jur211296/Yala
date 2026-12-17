Yala
# Bandeja: tocar el aviso de algo que está en la Bandeja abre la Bandeja con el registro a la vista, y la IA limpia los prefijos de pasarela del comercio
card: YAL-364
toca: Yala/Services/NotificationService.swift, Yala/App/Views/Inbox/InboxView.swift, Yala/App/Logic/AvisoBancoPush/AvisoBancoPush.swift, Yala/App/Logic/Avisos24/Avisos24PagoAutomatico.swift, Yala/App/Views/Inbox/BandejaDesdeNotificacion/, YalaTests/BandejaAbreDesdeAviso/, gateway/src/mail/read.ts, gateway/test/prefijoPasarela/, Yala/App/Logic/BandejaIA/BandejaIALogica.swift, Yala/App/Services/MerchantCanonicalizer.swift, YalaTests/PrefijoPasarela/, tickets/backlog/2026-12-14-bandeja-aviso-abre-la-bandeja.md, tickets/done/2026-12-14-bandeja-aviso-abre-la-bandeja.md, tickets/backlog/2026-12-14-prefijo-de-pasarela-en-el-comercio.md, tickets/done/2026-12-14-prefijo-de-pasarela-en-el-comercio.md
cierre: cierra-sola
esfuerzo: medium
pruebas-ui: si

Escrito el 14-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 (git log y los archivos del toca) antes de construir.

Jürgen autorizó encolarlo el 14-dic (en chat, tras «Sino encolemos»). Son dos tareas chicas de la Bandeja en un solo PR y un solo cierre: la card YAL-364 (la principal, arriba) y la card YAL-363. Unas 2 h de trabajo.

## Contexto

### Tarea 1 · YAL-364 · Tocar el aviso de algo en la Bandeja abre la Bandeja, no el registro suelto
Pedido de Jürgen del 10-dic: hoy, al tocar la notificación de algo que está en la Bandeja, la app abre ESE registro suelto (la hoja de edición del borrador). Si hay varios registros relacionados que se deberían unir, desde la hoja de un solo registro no se puede unir y es fácil aprobar uno sin unir el otro. Quiere que el toque abra la Bandeja, con el registro de la notificación a la vista o resaltado, para poder unirlos antes de aprobar. La alternativa que él mismo dio (validar antes y abrir el registro solo si no hay nada que unir) es solo un respaldo: la decisión vigente es abrir la Bandeja.

Estado hoy en origin/2.4 (verificado el 14-dic, no está hecho):
- NotificationService.routeTap lleva «inbox/mail/<id>» (aviso del banco) y «inbox/draft/<clave>» (aviso del pago automático) a la Bandeja, pero además pide abrir el borrador: AvisoBancoApertura.shared.pedir(mailDraftID:) y Avisos24AperturaBorrador.shared.pedir(clave).
- En InboxView, openRequestedBankEmailDraft() y openRequestedAutoPaymentDraft() consumen esa petición y llaman a openDraftAfterDelay(draft), que presenta la hoja del registro suelto. Eso es lo que hay que cambiar.
- El commit fa95d84f13 (6-dic, «el aviso del banco busca el movimiento y lo abre en cuanto llega») fue en el sentido opuesto: hizo que el toque busque el movimiento unos 30 s (BusquedaAvisoBanco, «Buscando el movimiento del banco…») y lo ABRA. Esa búsqueda y su mensaje se quedan, porque la Bandeja tiene que actualizarse y traer el movimiento al llegar; lo que cambia es el final: en vez de abrir el registro suelto, la Bandeja se queda abierta con ese registro a la vista (la lista se desplaza hasta su fila) y resaltado de forma discreta unos segundos. El ticket 2026-12-06-bandeja-no-se-actualiza-desde-notificacion (en tickets/done) explica por qué existe la búsqueda.

### Tarea 2 · YAL-363 · La IA no limpia el prefijo de la pasarela en el comercio («IZI* Beik Cafe»)
Registro del 10-dic, S/ 16.00, Restaurantes, BCP Crédito: el nombre quedó «IZI* Beik Cafe» y debería quedar «Beik Cafe». Jürgen lo reportó con captura el 10-dic.
Estado hoy en origin/2.4 (verificado el 14-dic, no está arreglado): el prompt ya le pide al modelo quitar los prefijos (DP*, IZI*, MP*, PAYPAL *, SQ *) en gateway/src/mail/read.ts (campo merchant_name) y en Yala/App/Logic/BandejaIA/BandejaIALogica.swift, y MerchantCanonicalizer tiene su propia lista (DP*, IZI*, SQ *, PAYPAL *, MPOS*, TSP*, PAY*, POS , PAGO*). Pero depender solo del modelo no basta: el caso real salió sin limpiar. VisionNoteCleaner.swift tiene una lista distinta de prefijos (sq, tst, sp, py, dlo, dl, mp, iz, wpy, pp): hay tres listas que no coinciden.

## Qué se pide

### Tarea 1 (YAL-364)
1. Al tocar la notificación de un movimiento del banco o de un pago automático que está en la Bandeja: se abre la Bandeja (en Pendientes, como hoy con Avisos24ChipPedido), NO la hoja del registro suelto. Con el registro a la vista: la lista se desplaza hasta su fila y la fila queda resaltada unos segundos. Con «Reducir movimiento», sin animar el desplazamiento y el resalte se quita sin transición. Para VoiceOver, el foco va a esa fila.
2. Si el registro aún no llegó (aviso del banco), se mantiene la búsqueda de BusquedaAvisoBanco con su mensaje «Buscando el movimiento del banco…»; cuando llega, la lista se desplaza a su fila y la resalta (sin abrirlo). Si no llega, queda la Bandeja con el mensaje que ya existe.
3. Si el registro ya no está pendiente (se unió a otro, se aprobó o se archivó): queda la Bandeja, sin resaltar nada, como hoy.
4. Quitar el camino que abre el registro suelto desde el toque del aviso. Los demás usos de openDraftAfterDelay (por ejemplo, pasar al siguiente borrador tras aprobar uno) NO cambian.
5. Los botones del aviso del pago automático («Aprobar», «Recordar») no cambian ni abren Yala.
6. Si hace falta algún texto nuevo (por ejemplo, la etiqueta de accesibilidad de la fila resaltada), va en los 16 .lproj de Yala/Resources en una tabla propia con su archivo L10n+<Nombre>.swift (como L10n+PrestamoFila.swift), español neutro latinoamericano en es-419; anota en el cierre esas rutas como ampliación del toca. Si no hace falta texto nuevo, mejor.
7. Pruebas existentes que fijen el comportamiento viejo (por ejemplo YalaTests/BandejaDesdeNotificacion/BusquedaAvisoBancoTests.swift, que fija el orden de pedir y buscar; YalaTests/AvisoBancoPush/AvisoBancoPushTests.swift y las de interfaz en YalaUITests/BandejaDesdeNotificacion/ y YalaUITests/AvisoBancoPush/): ajústalas de forma puntual a «abre la Bandeja con el registro a la vista», y anótalo en el cierre. Las pruebas NUEVAS van en YalaTests/BandejaAbreDesdeAviso/: el toque no presenta la hoja del registro; la fila se desplaza y resalta; si ya no está pendiente no se resalta nada; la búsqueda sigue funcionando al llegar tarde.

### Tarea 2 (YAL-363)
1. Quitar de forma determinista el prefijo de pasarela del nombre del comercio, sin depender solo de lo que devuelva el modelo: tanto en el gateway (gateway/src/mail/read.ts, al armar merchantName) como en la app (BandejaIALogica.nombreValido y el nombre que se guarda en el registro). «IZI* Beik Cafe», «IZI*Beik Cafe», «izi* beik cafe» → «Beik Cafe». Debe quitar también un espacio después del asterisco, y no quitar nada si el nombre queda vacío (en ese caso, queda como está).
2. Revisar otros prefijos del mismo tipo: parte de las tres listas que existen (el prompt, MerchantCanonicalizer.paymentPrefixes y VisionNoteCleaner.descriptorPrefixes) más los que haya en los datos de prueba de gateway/test y en gateway/bench/results (solo leer). Deja UNA lista compartida en MerchantCanonicalizer para la app y la misma lista en el gateway, con una prueba que verifique que las dos coinciden. Cuidado con falsos positivos: «Pay» en «PAY*» solo cuenta como prefijo con el asterisco; «POS » solo al inicio; una marca real como «Pago Efectivo» o «Mercado Pago» no se toca.
3. El comportamiento actual de canonicalize (la clave de gastos hormiga y memoria de comercios) no debe cambiar para los nombres que ya salían bien. VisionNoteCleaner.swift NO está en el toca: si conviene que use la lista compartida, anótalo para otro encargo en lugar de tocarlo.
4. Pruebas nuevas: en YalaTests/PrefijoPasarela/ y gateway/test/prefijoPasarela/ (el include de vitest es test/**/*.test.ts). Incluye el caso real «IZI* Beik Cafe» → «Beik Cafe» y una tabla de otros prefijos con sus negativos.
5. Los registros que ya quedaron con el prefijo NO se migran ni se editan (datos reales de Jürgen). Solo los nuevos salen limpios; anótalo en el cierre.
6. Cambios en el gateway: déjalos en el PR y anota en el cierre que falta desplegar el gateway. NO despliegues a producción desde esta sesión.

## Qué NO hay que tocar
- Datos reales de Jürgen. Nada en el esquema de iCloud de producción; si hiciera falta un cambio de esquema, solo Development y se anota en el cierre.
- Las sesiones vivas y las pendientes: bandeja-convertir-en-transferencia (toca InboxDraftEditSheet.swift, InboxDraftRowView.swift y su view model: no edites esos archivos) y mascota-construir-bandeja (toca InboxView.swift, GroupDraftFinalizationScaffold.swift y BandejaEncabezado/; va ANTES de este encargo en la cola). Tu cambio en InboxView.swift es puntual (los dos métodos de apertura y el desplazamiento/resalte, mejor en archivos nuevos de BandejaDesdeNotificacion/): haz un solo rebase sobre origin/2.4 al final, justo antes de abrir el PR, y si el encabezado de la Bandeja ya cambió por la mascota, respétalo tal cual está en 2.4. No esperes a que se haga merge de ningún PR.
- El acto de aprobar, unir, archivar y editar un registro de la Bandeja, y la búsqueda del movimiento (BusquedaAvisoBanco) salvo su desenlace final. El router y los demás destinos de notificaciones (presupuestos, pagos planificados, informes, grupos).
- VisionNoteCleaner.swift, las carpetas docs/propuestas/ y las rutas de tickets de otras cards.
- Nada fuera del toca salvo ampliaciones puntuales anotadas en el cierre; si crece a más de unos 15 archivos, cierra lo estable con PR parcial y deja un encargo de continuación (con su card). Nunca declares ni toques Yala/, YalaTests/ ni tickets/ enteros.

## Cómo se sabe que está bien
- Tarea 1: con un simulador Debug-Dev y datos ficticios sembrados (sin datos reales), tocar el aviso del banco y el del pago automático abre la Bandeja con la fila a la vista y resaltada, en claro y oscuro, con texto grande y con un registro lejos del inicio de la lista; con dos registros relacionados, se ven ambos y se pueden unir antes de aprobar; con el aviso de un movimiento que aún no llega, sale «Buscando…» y después la fila resaltada. Pruebas nuevas en verde.
- Tarea 2: «IZI* Beik Cafe» sale como «Beik Cafe» por el camino del gateway y por el de la app; la tabla de prefijos y sus negativos en verde en vitest y en Swift Testing; la prueba de que las dos listas coinciden en verde.
- Compilar UNA vez con xcodebuild -jobs 2 (simulador por su id, DerivedData propio) y correr cada prueba filtrada con test-without-building; la suite completa una sola vez antes del PR. Los tests del gateway con npm test dentro de gateway/ (solo los filtrados y luego la suite una vez).

## Pruebas y dispositivos
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev. Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14. Si el iPhone 14 está ocupado, sigue con simulador.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Nunca el iPhone personal de Jürgen. En el iPhone 14: no modificar datos existentes, datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar, nada en grupos reales, no cerrar sesión, no restaurar, no desinstalar ni actualizar TestFlight, no conectar ni desconectar integraciones reales, ningún pago real.
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después de cada tarea: capturas reales de Yala Dev del toque del aviso (antes: registro suelto; después: Bandeja con la fila resaltada) en claro y oscuro, y la tabla de nombres de comercio antes/después.
- Al empezar, crea tickets/backlog/2026-12-14-bandeja-aviso-abre-la-bandeja.md (card YAL-364, https://linear.app/yala-pe/issue/YAL-364) y tickets/backlog/2026-12-14-prefijo-de-pasarela-en-el-comercio.md (card YAL-363, https://linear.app/yala-pe/issue/YAL-363); al cerrar, pásalos a tickets/done/ con su nota (qué se hizo, capturas, «Decidido sin consultar»). Cada card que cubre el lote queda cerrada o movida con motivo; la de YAL-363 se enlaza en el cierre y se comenta en su card.

## Reglas de la sesión
- Nadie contesta preguntas. Ninguna sesión inventa diseño: el resalte de la fila es sobrio, con los colores y componentes del DS real de Yala; si necesitas decidir algo de UI que no está aquí, déjalo como propuesta en «Decidido sin consultar» (lo menor y reversible, con la opción más robusta) o en «Saltado o asumido sin preguntar», y no lo construyas si es de diseño.
- Supuestos ya anotados de Frank, que la sesión repite en su cierre: (a) el toque del aviso del pago automático también abre la Bandeja con la fila resaltada, porque es otra notificación de algo que está en la Bandeja; (b) el desplazamiento hasta la fila va en Pendientes.
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo (son las decisiones de Jürgen); anota la contradicción en el cierre.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge de otro PR.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

Ficheros (nota, no pregunta): `InboxView.swift` (los dos métodos de apertura, `ScrollViewReader` en la lista, resalte en `listItem`), nuevo `BandejaDesdeNotificacion/BandejaFilaALaVista.swift`, `MerchantCanonicalizer.swift` (lista compartida + `quitarPrefijoPasarela`), `BandejaIALogica.swift`, `gateway/src/mail/read.ts` (+ módulo de prefijos), pruebas nuevas en `YalaTests/BandejaAbreDesdeAviso/`, `YalaTests/PrefijoPasarela/`, `gateway/test/prefijoPasarela/`, ajustes puntuales de las pruebas que fijaban «abre el registro», los dos tickets.

1. **Dónde vive la petición de fila**: un `@Observable` propio de la Bandeja (`@State`), no singleton: el toque es de esa Bandeja. Las peticiones de siempre (`AvisoBancoApertura`, `Avisos24AperturaBorrador`) no cambian; la Bandeja las consume igual y pide la fila en vez de abrir la hoja.
2. **Fila de pareja o de «¿Es tu pago?»**: se resalta la tarjeta que contiene el borrador (así se ven los dos y se pueden unir).
3. **Resalte**: contorno de 2 pt del acento (`.thAccent`) sobre la tarjeta, 4 s, fundido con `DS.Animation.appear` (en seco con Reducir movimiento). Sin texto nuevo: VoiceOver recibe el foco en la fila.
4. **Petición que no encuentra su fila**: caduca a los 10 s (evita un resalte sorpresa mucho después).
5. **Tocar un aviso DENTRO del chip Avisos de la Bandeja** (`openAviso24`): sigue abriendo el borrador. No es la notificación del sistema y el encargo habla del toque de la notificación. Anotado como asumido.
6. **Prefijos**: una lista en `MerchantCanonicalizer.prefijosPasarela`, la misma en `gateway/src/mail/prefijosPasarela.ts`, con prueba de paridad que lee el fichero TS desde Swift. `canonicalize` sigue con su lista de siempre (no cambia la clave de nadie); la limpieza nueva es aparte.
7. Supuestos de Frank (a) y (b) del encargo: se aplican tal cual.
