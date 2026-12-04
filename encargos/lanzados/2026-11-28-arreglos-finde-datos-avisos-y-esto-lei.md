Yala
# Arreglos 2.3 (1 de 3): Vaciar datos limpia «Pagos que se repiten», aviso del pago del día 1 y «Esto leí» con texto grande
---
toca: Yala/Utils/DataWipeService.swift,Yala/App/Logic/PagosRecurrentes/RecurringProposalPreferences.swift,Yala/Services/ScheduledPaymentNotificationService.swift,Yala/App/Views/Voice/VoiceDraftReviewCard.swift,Yala/App/Views/Voice/MultiDraftReviewList.swift,Yala/App/Views/Image/ImageSelectionView.swift,YalaTests/ArreglosFinde23Datos/,YalaUITests/ArreglosFinde23Datos/,tickets/backlog/2026-11-27-arreglos-finde-datos-avisos-y-esto-lei.md,tickets/done/2026-11-27-arreglos-finde-datos-avisos-y-esto-lei.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/ci-ui-rojo-y-testflight-2-3-build-12, #1211
---

Decisión de Jürgen (27-nov-2026, ~13:50 Lima; t2021u): encolar **después** del TestFlight de la build 12 los tres bugs reales de la app y todos los arreglos menores del backlog de 2.3, en lotes acotados, para lanzar 2.3 el lunes sin cards de 2.3 abiertas y no arrastrarlos a 2.4. Este es uno de tres lotes que se reparten las zonas de código para no chocar.

## Contexto
Tres cards del backlog de 2.3 (títulos exactos en el tablero):
1. **«Vaciar datos y eliminar cuenta no borran lo descartado de "Pagos que se repiten"»** (bug real, privacidad). Las claves `recurringProposals.*` de UserDefaults (interruptor, descartados con el nombre del comercio, pospuestos), definidas en `Yala/App/Logic/PagosRecurrentes/RecurringProposalPreferences.swift`, no están en `Yala/Utils/DataWipeService.swift` (verificado el 27-nov en `origin/2.3`). Tras vaciar, la siguiente persona ve ocultos los comercios que la anterior descartó.
2. **«El aviso "N días antes" de un pago planificado del día 1 puede no llegar»** (bug real). `ScheduledPaymentNotificationService.notifyUpcomingPayments` (`Yala/Services/ScheduledPaymentNotificationService.swift`) solo mira las fechas del mes en curso (`paymentDatesInMonth(month: today)`): el 30 de noviembre no ve el pago del 1 de diciembre y su aviso «1 día antes» no sale. Visto por lectura, sin medir en un aparato.
3. **«2.3 · "Esto leí" con texto al máximo: el monto queda más chico que la descripción y los chips se cortan»**. Pase de estrés del 25-nov, iPhone SE (3.ª gen) e iPhone 17 Pro, Dynamic Type accessibility-extra-extra-extra-large, recibo fingido (`-uitest-image-result single`). En el SE: «251.81» sale más chico que «S/» y que la descripción; los chips de fecha y cuenta se quedan en el icono y media letra; la flecha de «Ver todo» asoma por el borde derecho. En el 17 Pro: descripción y categoría con «…», chip de cuenta solo icono, flecha sobre el borde.
   - **Ojo:** estas vistas las cambió el PR #1211 («Grupos sin gastos con los botones arriba y "Esto leí" en grande con fondo de card y deslizar»), que al encolar este lote seguía abierto con una sesión de arreglo de conflicto en cola. Antes de tocar `Yala/App/Views/Voice/` o `ImageSelectionView.swift`, confirma que #1211 está mergeado en `origin/2.3`; si no lo está, haz primero los puntos 1 y 2 y espera en tramos cortos con aviso.

## Qué se pide
1. **Vaciar datos y Eliminar cuenta** borran también todas las claves `recurringProposals.*` (mejor con un listado único expuesto por `RecurringProposalPreferences` que `DataWipeService` recorra, para que una clave nueva no vuelva a quedar fuera). Prueba unitaria: siembra las claves, vacía y comprueba que no queda ninguna.
2. **Aviso del día 1:** que el cálculo de los avisos «N días antes» mire también las fechas del mes siguiente cuando la antelación cruza el fin de mes (y el caso del 31 → día 1 y febrero). Prueba unitaria con fecha fija (30-nov con pago el 1-dic y aviso 1 día antes; 28-feb con aviso 3 días antes) y que no duplique avisos.
3. **«Esto leí» con texto grande:** el monto conserva la jerarquía (≥ descripción, como el Panel), la flecha de «Ver todo» queda dentro de la tarjeta y los chips de fecha y cuenta pasan a una segunda fila legible con tamaños de accesibilidad. Sin cambiar el aspecto con texto normal. XCUITest o snapshot en `YalaUITests/ArreglosFinde23Datos/` que lo fije.
4. Crea el ticket del lote `tickets/backlog/2026-11-27-arreglos-finde-datos-avisos-y-esto-lei.md` con lo hecho y muévelo a `tickets/done/` al cerrar; actualiza `docs/TICKETS.md` al final, después de rebasear.

## Cómo trabajar
- Este encargo corre **después** de la subida a TestFlight de la build 12 (`depende:` en la cabecera). Arranca sobre `origin/2.3` actualizado, en tu worktree. Dependencias: la sesión arranca ya sobre la rama base, sin esperar CI ni merge del PR anterior; justo antes de abrir el PR, `git fetch` y un solo rebase sobre `origin/2.3`, y build y simulador una vez después. Solo si dos sesiones tocan el mismo archivo o una necesita el código de la otra, la segunda espera el merge.
- Antes de cada arreglo, comprueba en `origin/2.3` que el problema sigue ahí (desde que se anotó entraron muchos PR). Si ya está resuelto, no lo toques: anótalo en el cierre como «ya estaba hecho» con la evidencia y mueve su card a done.
- Pipeline serial: limpiar (simuladores muertos, DerivedData y cachés de worktrees cerrados), build `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, pruebas, apagarlo y limpiarlo.
- Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva).
  - Antes de compilar en iOS mira la carga: si otra sesión compila en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
- **Dispositivos:** en la Mini, un solo simulador. Tienes permiso explícito para usar un segundo simulador en la Max (además del de otra sesión; tope 2 allí) si lo necesitas, o el **iPhone 14** («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP. El iPhone tiene candado de flota (ADR-132): si sale «el iPhone 14 está ocupado por …», sigue con un simulador y no reintentes en bucle (`python3 ~/.claude/hooks/candado_dispositivo.py estado` para ver quién lo tiene).
- Sin cambios de esquema de SwiftData, CloudKit ni Supabase; si crees que hace falta uno, es pregunta vital para Jürgen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Modelo: Opus. Fable está prohibido en este encargo.
- Cards del tablero de Yala 2.3: búscalas por título con `tablero listar --proyecto yala --version 2.3 --buscar "<texto>"`; al terminar, muévelas a «in qa» con nota del PR (o a done si ya estaban hechas).

## Qué NO hay que tocar
- Nada fuera de `toca:`. En paralelo puede correr «Arreglos 2.3 (2 de 3)» (Flujo de caja, Panel, cuentas, éxito y `Localizable.strings`): no toques esos archivos. Este lote no necesita textos nuevos; si uno lo pidiera, no edites `Localizable.strings`: anótalo en «Saltado o asumido sin preguntar».
- No cambies qué se propone en «Pagos que se repiten» (el caso de dos suscripciones de la misma marca ya se resolvió el 22-nov con el lote S2).

## Cómo se sabe que está bien
- Pruebas unitarias nuevas verdes (borrado de `recurringProposals.*` y aviso que cruza fin de mes) y las existentes de Pagos que se repiten y avisos siguen verdes.
- Captura en el SE con texto al máximo de «Esto leí»: monto ≥ descripción, flecha dentro de la tarjeta, chips legibles; texto normal sin cambios.

## Cierre
- Capturas antes/después de «Esto leí» con texto al máximo (SE y 17 Pro) en un **artifact visual de Claude** enlazado en el cierre. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- Base 2.3, un solo PR, **sin firma de IA en commits ni PR** (el hook la rechaza), con auto-merge activado; cierra sin quedarte esperando: los conflictos los relanza el vigía.
- Lo vital, según el modo fijado al arrancar: en semiautónomo preguntas y esperas con la sesión viva; en nocturno dejas un checkpoint recuperable y una card «Espera decisión» para Jürgen, sin mergear ni subir lo incompleto. Lo menor, con la opción recomendada, en «Decidido sin consultar».
- Cierre autónomo con `/cerrar-total` cuando el trabajo esté completo y el modo lo permita, con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con su motivo o «Nada», y el link del artifact. `BLOQUEANTE:` solo si algo de verdad no puede seguir sin Jürgen. Español neutro latinoamericano.

## Paso 0 — decisiones (resueltas por la sesión en modo semi, sin consulta: ninguna es vital)

1. **¿Siguen los tres bugs en `origin/2.3`?** Sí, medido: ningún barrido nombra `recurringProposals.*`; `notifyUpcomingPayments` llama a `paymentDatesInMonth(month: today)`; la prueba nueva de texto grande sale roja con la tarjeta vieja en el SE y el 17 Pro. El PR #1211 está mergeado (27-nov 20:21 UTC), así que «Esto leí» se toca ya.
2. **¿Qué borra cada borrado?** Comercios descartados y pospuestos (`rowDerived`) en todo borrado de filas, también en el «Vaciar datos» que conserva ajustes: describen movimientos que ya no existen. El interruptor (`personPreferences`) va con las preferencias de la persona. Es el criterio escrito en `DataWipeService` («¿seguiría siendo verdad si no se hubiera borrado nada?»). Listado único en `RecurringProposalPreferences.Keys.all`.
3. **La copia en memoria tras borrar:** se recarga del disco (`reloadFromDisk`) dentro de `wipeAllUserData`, en los dos alcances.
4. **Aviso que cruza el mes:** se calcula el día avisado y se piden las fechas del mes de ESE día, no la unión de dos meses (un mes por llamada, sin duplicados). Lo pagado se lee del mes de la fecha avisada. Se conserva el tope de 7 días aunque el editor ofrezca 14 y 30: cambiarlo no se pidió; va a «Encontrado».
5. **«Esto leí» a AX:** moneda encima del monto con `AnyLayout` (mismos hijos), chips uno por fila con `minimumScaleFactor(0.7)`, glifo de «Ver todo» topado en AX1. Solo con tamaños de accesibilidad; con el texto normal, igual al píxel. El chip compartido de Nuevo registro no se toca (fuera de `toca:`).
6. **`MultiDraftReviewList` e `ImageSelectionView`:** no hace falta tocarlos; la fila de varios usa la misma tarjeta.
7. **Pruebas:** unitarias en `YalaTests/ArreglosFinde23Datos/`, XCUITest en `YalaUITests/ArreglosFinde23Datos/` con `-UIPreferredContentSizeCategoryName`. SE creado en la Max para la captura.
