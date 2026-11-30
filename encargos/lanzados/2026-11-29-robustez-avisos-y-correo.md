Yala
# Robustez de avisos y correo: borrar dos dígitos seguidos, aviso «Deshacer» que se lleva otro, correo perdido por saturación, aviso de correo de otro teléfono, oferta Pro en iPhone SE, prueba de Siri intermitente y card de la IA ya no solo Pro
---
toca: Yala/App/ViewModels/NewTransactionViewModel.swift,Yala/App/Views/Inbox/DraftDiscardUndoNotice.swift,Yala/App/Views/Planning/ScheduledPaymentDetailView.swift,Yala/App/Views/Panel/SetupChecklistCard.swift,Yala/App/Logic/NotificacionesQueSeLimpian/NotificacionesQueSeLimpian.swift,Yala/App/Logic/NotificacionSinDuplicar/AvisosDeBandeja.swift,Yala/Services/CloudSync/RemoteWipeSharedSurfaces.swift,Yala/App/Logic/RobustezAvisosYCorreo/,gateway/src/mail/email.ts,gateway/src/mail/store.ts,gateway/test/robustez-avisos-y-correo.test.ts,YalaTests/CloudSync/RemoteWipeSharedSurfacesTests.swift,YalaTests/RobustezAvisosYCorreo/,YalaUITests/OfertaProMazoCentrado/OfertaProMazoCentradoUITests.swift,YalaUITests/RobustezAvisosYCorreo/,tickets/done/2026-11-27-aviso-banco-push.md,tickets/backlog/2026-11-29-robustez-avisos-y-correo.md,tickets/done/2026-11-29-robustez-avisos-y-correo.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/arreglo-pr-1223-conflicto-1, Yala/arreglo-pr-1225-conflicto-1, Yala/arreglo-pr-1227-conflicto-1, Yala/compartido-estandar-boton-y-hoja
---

Lote aprobado por Jürgen (29-nov-2026, 07:36 Lima). Son siete hallazgos que dejaron los cierres de la noche del 28 al 29 de noviembre. El objetivo es dar más robustez a los avisos y al correo del banco antes de lanzar la 2.3. Encargo de IMPLEMENTACIÓN: cada arreglo va a la causa, no a esconder el síntoma.

## Contexto
Cada punto dice de qué cierre sale. Lee el PR de origen antes de tocar nada.
1. **Dos ⌫ seguidos en el monto dejan uno sin efecto.** Viene del PR #1226 («Pulido 2.3», ya en `2.3`): «Dos ⌫ en la misma ráfaga (más rápido que un dedo) dejaron uno sin efecto 1 de 2 corridas». El borrado de dígitos está en `NewTransactionViewModel.deleteLastDigit()`.
2. **El aviso con «Deshacer» se lleva otro aviso pedido desde su propia acción.** Viene del PR #1224 (Estadísticas y planificación, ya en `2.3`). Cuando se toca el botón de `DraftDiscardUndoNotice`, el aviso se cierra justo después de correr la acción, y si esa acción mostró un aviso nuevo (por ejemplo «Eliminaste … · Deshacer» después de «Apuntaste … · Deshacer»), ese aviso también desaparece. Hoy `ScheduledPaymentDetailView.swift` lo esquiva pidiendo una vuelta del main actor (comentario «Una vuelta del main actor después…»). Arréglalo en el componente: el cierre del aviso tiene que quitar solo ESE aviso, nunca uno que se haya pedido durante su acción. Después de eso, quita el rodeo del detalle si ya no hace falta.
3. **Correo del banco perdido si la base del servidor se satura después de marcarlo como visto.** Viene del PR #1223 («Cuenta y gateway 2.3», abierto): en `gateway/src/mail/email.ts`, si la saturación de D1 agota sus reintentos después de `markSeen`, el aviso queda visto y sin borrador, y una reentrega se descarta como repetida. El reintento de #1223 lo hace menos probable, pero no lo elimina. Queremos que un correo visto sin borrador creado no cuente como repetido (por ejemplo: marcar visto solo cuando el borrador quedó guardado, o deshacer la marca si falla), con prueba en el gateway.
4. **Prueba de Siri intermitente después de un vaciado remoto.** Viene del PR #1224: `RemoteWipeSignalSurfacesTests` (en `YalaTests/CloudSync/RemoteWipeSharedSurfacesTests.swift`) falló 2 de 4 veces en el árbol del lote y pasó sola y en la base. Busca la causa (estado compartido entre pruebas, orden o tiempo) y hazla determinista sin debilitar lo que comprueba. Si la causa está en `RemoteWipeSharedSurfaces.swift`, arréglala ahí.
5. **La oferta de Pro al final del mazo falla en el iPhone SE.** Viene del PR #1226: `OfertaProMazoCentradoUITests/test_final_conDerecho_ofertaEnLaTarjeta` cae en el iPhone SE (3.ª generación) con «El botón cabe sin bajar» y pasa en el 17 Pro. Es por tamaño de pantalla. Haz que el botón de la oferta (`setup_deck_offer_cta`, en `SetupChecklistCard.swift`) quepa sin desplazar en el SE, con texto normal. Con texto grande se acepta desplazar; documéntalo en la prueba.
6. **El aviso de un correo creado en otro teléfono no se limpia en este al resolverlo.** Viene del PR #1227 («Notificaciones 2.3», abierto): el localizador del aviso del correo es por dispositivo (`mailDraftId` + localizador). Cuando se aprueba, rechaza o borra en este teléfono un borrador de correo que creó otro, su aviso entregado tiene que desaparecer igual. Hazlo con la identidad que comparten los dos teléfonos (por ejemplo `mailDraftId`), sin campos nuevos de CloudKit.
7. **La card «Pro: la IA propone categoría y cuenta en lo que llega por correo del banco y Apple Pay» ya no es solo de Pro.** El 29-nov (t2063u), Jürgen decidió que todo lo del correo del banco sea gratis y sin límite, también la categoría que propone la IA. En Pro se cobra solo lo que de verdad cuesta. El PR #1225 lo implementa en el correo. Comprueba en el código (después de #1225) que la propuesta de categoría y cuenta del correo del banco no pide Pro. En `tickets/done/2026-11-27-aviso-banco-push.md`, ajusta la línea de QA «IA con categorías en Pro»: en el correo es gratis, y Apple Pay con IA queda como estaba salvo que el código diga otra cosa. Actualiza la card con `tablero editar tablero-pro-la-ia-propone-categoria-y-cuenta-en-wzha --nota "…" --agente frank`, explicando la decisión. Si `tablero` no está disponible en tu sesión, déjalo escrito en el cierre como pendiente para Frank.

## Qué se pide
1. Arregla los siete puntos de arriba en un solo PR contra `2.3`. La lógica nueva va en funciones puras, en `Yala/App/Logic/RobustezAvisosYCorreo/` cuando no le corresponda a un archivo que ya existe en `toca:`.
2. Pruebas. Las unitarias van en `YalaTests/RobustezAvisosYCorreo/`: la ráfaga de dos ⌫ deja dos dígitos menos; el aviso que se cierra no se lleva al nuevo; el aviso del correo de otro teléfono se limpia. La prueba del gateway va en `gateway/test/robustez-avisos-y-correo.test.ts`: con saturación después de visto, la reentrega crea el borrador y no se descarta. La prueba de interfaz va en `YalaUITests/RobustezAvisosYCorreo/` solo si hace falta: dos ⌫ seguidos y «Apuntaste → Deshacer → Eliminaste» sin perder el segundo aviso. La de la oferta Pro se corre en el SE. Presupuesto de pruebas de interfaz:
   - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
   - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
   - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
   - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
   - Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
3. `RemoteWipeSignalSurfacesTests`: córrela al menos 10 veces seguidas después del arreglo y anota el resultado.
4. Gateway: despliega en staging y pruébalo ahí. Despliega en producción solo siguiendo el procedimiento vigente del repo para el gateway, como lo hizo «Cuenta y gateway 2.3»: base desplegada más tu archivo, comparada byte a byte, con rollback anotado. Si no puedes asegurar eso, deja producción como pendiente en el cierre, sin `BLOQUEANTE:`.
5. Ticket: crea `tickets/backlog/2026-11-29-robustez-avisos-y-correo.md` con lo hecho y muévelo a `tickets/done/` al cerrar.

## Cómo trabajar
- Arranca sobre `origin/2.3` actualizado, en tu worktree. Dependencias: la sesión arranca ya sobre la rama base, sin esperar CI ni merge del PR anterior. Justo antes de abrir el PR, haz `git fetch` y un solo rebase sobre `origin/2.3`, y después build y simulador una vez. Solo si dos sesiones tocan el mismo archivo o una necesita el código de la otra, la segunda espera el merge. Por eso este encargo espera a los arreglos de los PR 1223, 1225 y 1227 (correo, gateway y avisos) y a «Un solo botón Compartido», que toca `NewTransactionViewModel.swift`. Si al arrancar alguno de esos PR sigue sin mergear, rebasa sobre lo que haya en `2.3` y anota en el cierre qué quedó sin cubrir.
- Pipeline serial: 1) limpiar (simuladores muertos, DerivedData y cachés de XcodeBuildMCP de worktrees cerrados), 2) build `xcodebuild -jobs 2` sin simulador encendido, 3) encender un simulador, 4) pruebas, 5) apagarlo y limpiarlo. Prohibido solapar build, simulador y pruebas de interfaz.
- DerivedData y cachés: al arrancar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen. No toques los de otra sesión viva. Si el borrado falla, dilo en el cierre.
- **Dispositivos:** en la Mini, un solo simulador. En la Max tienes permiso explícito para usar un segundo simulador si lo necesitas, además del de otra sesión (allí el tope es 2), o el **iPhone 14** («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP. El iPhone tiene candado de flota (ADR-132): si sale «el iPhone 14 está ocupado por …», sigue con un simulador y no reintentes en bucle (`python3 ~/.claude/hooks/candado_dispositivo.py estado` para ver quién lo tiene). Para el punto 5 usa un iPhone SE (3.ª generación) por UDID.
- Si agregas archivos nuevos, van en las carpetas propias de `toca:`. El proyecto usa carpetas sincronizadas, así que no debería hacer falta tocar `project.pbxproj`; si hace falta, anótalo como fuera de `toca:`.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Modelo: Opus. Fable está prohibido en este encargo.

## Qué NO hay que tocar
- Nada fuera de `toca:`. En particular: `Yala/Resources/`, `Localizable.strings`, `NewTransactionView.swift`, el esquema de SwiftData y CloudKit, la extensión `YalaNotificacionSinDuplicar/` y `docs/TICKETS.md`. Si algo pide otro archivo, anótalo en el cierre.
- No cambies precios ni qué es Pro, salvo la línea del ticket y la card del punto 7.
- No reordenes la cola ni encoles nada.

## Cómo se sabe que está bien
- Dos ⌫ en ráfaga siempre borran dos dígitos (prueba en verde).
- El aviso «Deshacer» que se cierra ya no se lleva al aviso pedido desde su acción, y el rodeo del detalle de pagos quedó quitado o justificado.
- En el gateway, un correo visto sin borrador por saturación se puede reentregar y crea su borrador (prueba en verde y staging probado).
- `RemoteWipeSignalSurfacesTests`: 10 de 10 en verde.
- La oferta de Pro en el iPhone SE se ve completa, con su botón, sin desplazar (prueba en verde en el SE y en el 17 Pro).
- El aviso de un correo creado en otro teléfono se limpia al resolverlo aquí (prueba en verde).
- El ticket y la card de la IA del correo dicen que en el correo es gratis.
- PR abierto contra `2.3` con auto-merge activado.

## Cierre
- Base `2.3`, un solo PR, **sin firma de IA en commits ni PR** (el hook la rechaza), con auto-merge activado. Espera como máximo unos 5 minutos solo para ver si choca con otro PR (si hay conflicto, arréglalo) y cierra sin esperar el CI completo.
- Lo vital, según el modo fijado al arrancar: en semiautónomo preguntas y esperas con la sesión viva; en nocturno dejas un checkpoint recuperable y una card «Espera decisión» para Jürgen, sin mergear ni subir lo incompleto. Lo menor lo decides con la opción recomendada y lo anotas en «Decidido sin consultar».
- Cierre autónomo con `/cerrar-total` cuando el trabajo esté completo y el modo lo permita, con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con su motivo o «Nada». `BLOQUEANTE:` solo si algo de verdad no puede seguir sin Jürgen.
- Al cerrar, deja la Mini limpia: apaga y borra los simuladores que usaste, y si el PR ya está mergeado quita el worktree, su DerivedData y las cachés de XcodeBuildMCP. Todo en español neutro latinoamericano.

## Paso 0 — decisiones (resueltas en semiautónomo; lo menor, con la recomendada)

Medido antes de decidir (Mini, 29-nov-2026, base `origin/2.3` en el merge del PR 1225): los cuatro PR de `depende:` ya están en `2.3`.

1. **⌫ en ráfaga.** La premisa del encargo no casa con el código: el monto de Nuevo registro es un `TextField` con el teclado del sistema y el reformateo de miles vive en el `onChange` de `NewTransactionView` (`reformatAmountKeepingCaret`, PR 1226); `deleteLastDigit()` es del teclado numérico propio, que ese campo no usa. Decisión: reproducir primero en el simulador (dos ⌫ en un solo `typeText`) y arreglar en la causa. Si la causa exige tocar `NewTransactionView.swift` (en «Qué NO hay que tocar»), se pregunta a Jürgen antes, porque es un paso fuera del alcance autorizado.
2. **Aviso «Deshacer».** Cada `show` lleva un turno (contador); el botón y ⌘Z cierran solo si el aviso que se ve sigue siendo el de su turno. Lógica pura en `Logic/RobustezAvisosYCorreo/`. Se quita el `Task { @MainActor in … }` del detalle de pagos.
3. **Correo con D1 saturada.** El «visto» de un movimiento se escribe en el MISMO batch atómico que su borrador (`insertDraftOnce`), con el borrador condicionado a que el aviso no estuviera visto; antes de leer solo se comprueba (`isSeen`, sin escribir). Los avisos sin borrador (no es movimiento, ilegible) siguen marcando visto. Se descarta «deshacer la marca si falla»: con D1 saturada la marcha atrás también falla. Coste aceptado: dos repartos simultáneos del mismo aviso pagan las dos lecturas de IA; el segundo no crea borrador.
4. **Prueba de Siri intermitente.** Reproducir con la suite acompañada y buscar el estado compartido; arreglar sin debilitar la aserción. 10 corridas seguidas al final.
5. **Oferta Pro en el SE.** Medir en el SE cuánto falta y compactar SOLO con poco alto y texto normal (márgenes y piezas de la tarjeta final), sin cambiar el iPhone 17 Pro. Con texto grande se acepta desplazar y la prueba lo dice.
6. **Aviso del correo de otro teléfono.** La identidad compartida es el id del correo del servidor (`mailDraftId`): el borrador del correo nace con `syncID = mailDraftId` (el correo solo existe con los datos en la nube, donde `syncID` es la identidad de la fila en los dos teléfonos; sin campos nuevos). Cada teléfono aprende `mailDraftId → su clave` al ver el borrador pendiente (`AvisosDeBandeja`), y la limpieza de siempre lo retira al resolverlo. Toca `BankEmailDraftService.swift` (una línea, fuera de `toca:`): se anota en el cierre.
7. **IA del correo.** Medido: `AvisoBancoIALogica.usaCategoriaDeIA` no mira Pro y el gateway lee para todos; Apple Pay sigue con Pro (`ApplePayIASugerencia`). Se ajusta la línea del ticket y la card.

Menores: ticket nuevo en `tickets/backlog/` y a `done/` al cerrar; un solo PR; capturas antes/después de la oferta en el SE.
