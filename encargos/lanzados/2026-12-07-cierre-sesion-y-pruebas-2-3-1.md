Yala
# Cierre de sesión sin congelarse ni esperar sin tope, y dos pruebas de interfaz desactualizadas (Panel y guía «viven en Más») de 2.3.1
---
toca: Yala/Services/CloudSync/PersonalExportPendingCounter.swift, Yala/Services/CloudSync/CloudSessionSignOut.swift, Yala/Services/CloudSync/Groups/PushTokenSignOutSeam.swift, Yala/Services/CloudSync/PersonalContainerSwap.swift, Yala/App/ContentView.swift, YalaTests/CierreSesion231/, YalaUITests/Flows/AdaptiveNavigationUITests.swift, YalaUITests/GuiasSenalanBien/GuiasSenalanBienUITests.swift, qa/cuarentena.json, tickets/backlog/2026-12-07-cerrar-sesion-congela-yala-al-contar-los-cambios-sin-subir.md, tickets/backlog/2026-12-06-fallas-visibles-2-3-1.md, tickets/backlog/2026-12-05-uitest-panel-header-tus-finanzas-rojo-en-2-3-1.md, tickets/backlog/2026-12-07-uitest-guia-viven-en-mas-no-encoge-la-barra.md, tickets/done/
esfuerzo: high
cierre: cierra-sola
---

Pedido de Jürgen (7-dic, 09:12 Lima): «Encola el lote de cerrar sesión y pruebas», para cerrar hoy el tablero de 2.3.1. Son cuatro cards: dos arreglos del cierre de sesión que se notan en la app y dos pruebas de interfaz que quedaron desactualizadas por cambios de diseño.

## Contexto
Cards del lote (tablero, versión 2.3.1; léelas con `tablero ver <id>`). Cada una tiene su ticket en `tickets/backlog/`, con lo medido y la causa: léelos enteros antes de tocar código.
1. `tablero-cerrar-sesion-congela-yala-mientras-cuen-d9fc` · ticket `2026-12-07-cerrar-sesion-congela-yala-al-contar-los-cambios-sin-subir.md`. Al cerrar la sesión privada, durante «Subiendo tus cambios a iCloud», `PersonalExportPendingCounter.pendingChangeCount` (`@MainActor`) recorre el historial persistente en el hilo principal en cada vuelta de la espera (llamado desde `CloudSessionSignOut.personalHistoryPendingCount`, ~línea 870). La app deja de responder segundos (más de 30 en el CI). Cuatro casos de interfaz están en `qa/cuarentena.json` por esto: `UXAudit22Lote04UITests.test_privateSignOut_waitShowsTheUploadCard_andTheNoticeOffersExportFirst`, `SignOutProgressScreenUITests.test_signOut_showsItsOwnScreen_andGivesAjustesBackWhenItStops` y los dos de la celda C de `SessionExitsPerCellUITests`. Esas pruebas están bien: no las edites.
2. `tablero-esperas-sin-techo-del-cierre-de-sesion-q-2un0` · ticket `2026-12-06-fallas-visibles-2-3-1.md`. Dos huecos: (a) `PushTokenSignOutSeam.clearForSignOut` no corta a los 4 s porque el `withTaskGroup` espera a todas sus tareas al cerrar (afecta a «Cerrar sesión» de Ajustes); molde sugerido: una continuación que se reanuda con lo primero que llegue, como `AttestSessionTokenLogic.refreshStallCeiling` (regla `gateway-attest.md`). (b) Tras armar el borrado, el cambio de almacén en caliente (`PersonalContainerSwap.attemptSignOutSwap` → re-arranque) puede tardar minutos con el progreso en pantalla; hace falta un techo con salida en `ContentView`/`PersonalContainerSwap`. El techo de la puerta de Grupos ya entró (PR #1362): no lo toques.
3. `tablero-la-prueba-de-la-cabecera-del-panel-busca-ks7n` · ticket `2026-12-05-uitest-panel-header-tus-finanzas-rojo-en-2-3-1.md`. `AdaptiveNavigationUITests.test_panelHeader_putsYourFinancesBesideTheBalance_inWideWindow` compara «Tus finanzas» con `fab_new_transaction`, que desde el 2-dic es el «+» flotante de abajo. Hay que compararlo con el saldo (`panel_hero_figure`), en iPhone y en ancho. El Panel está bien.
4. `tablero-la-prueba-de-la-guia-tus-presupuestos-vi-ejhh` · ticket `2026-12-07-uitest-guia-viven-en-mas-no-encoge-la-barra.md`. `GuiasSenalanBienUITests.test_avisoVivenEnMas_despliegaLaBarra_yTocarMasSigue` no consigue encoger la barra de pestañas porque el Panel progresivo casi cabe en pantalla. Hay que arrastrar hasta que «Más» desaparezca, con tope de intentos y sin perder el mazo de vista, o sembrar más contenido desde la prueba.

Relacionado, fuera del lote: la card «Soltar la cuenta de grupos lee el historial entero en el hilo principal» es de la misma familia pero otro recorrido. No la toques; si el arreglo del punto 1 sirve igual para ella, anótalo en «Encontrado».

En la cola corren antes el flujo de caja opción A y el pulido de 2.3.1 (tocan Flujo de caja, presupuesto y textos). Este lote no comparte archivos con ellos. Arranca sobre `origin/2.3.1`.

## Qué se pide
0. **Paso 0, confirmar.** Para cada card, reproduce el problema (prueba roja o muestreo del hilo principal en el simulador) antes de arreglar. Si una ya no pasa, no la toques: anótalo en el cierre con la prueba y su card pasa a done con ese comentario.
1. **Recuento sin congelar.** El recuento de cambios pendientes no bloquea el hilo principal más de lo que dura un cuadro: léelo fuera del main actor o por tramos que cedan el hilo (molde `PanelViewModel.fetchTransactionsInSlices`). Cuenta lo mismo que antes: si cambias la lógica de qué cuenta como pendiente, para y pregunta. Test en `YalaTests/CierreSesion231/` que fije que el recuento devuelve lo mismo y que el hilo principal queda libre durante un historial grande. Saca los cuatro casos de `qa/cuarentena.json` solo si pasan en local 2 de 2.
2. **Baja de avisos a los 4 s.** El desregistro del token corta de verdad a los 4 s aunque la petición no atienda la cancelación. Test que cuelgue la petición y mida el corte.
3. **Techo tras el arm.** Tras armar el borrado, la pantalla de progreso termina en la de reabrir o en la app como mucho en un techo fijo, con test. Si eliges el valor del techo, anótalo en «Decidido sin consultar» con el motivo. No cambies qué se borra ni cuándo se arma: solo el tope de la espera.
4. **Prueba de la cabecera del Panel.** Compárala con el saldo en iPhone y en ancho; sácala de la cuarentena cuando pase 2 de 2.
5. **Prueba de la guía.** Que encoja la barra de forma fiable; sácala de la cuarentena cuando pase 2 de 2.
6. **Capturas antes y después** del cierre de sesión (la tarjeta «Subiendo tus cambios a iCloud» respondiendo mientras espera, y la salida tras el techo si se puede provocar en el simulador). Van en `capturas/` del worktree.
7. Cada card queda en done con un comentario (`tablero comentar <id> "…" --agente frank`), o con qué falta y por qué. Los cuatro tickets pasan a `tickets/done/` con el arreglo y las cifras.

Presupuesto de pruebas de interfaz:
- Corre solo las pruebas que toca el cambio y los cuatro casos que salen de cuarentena; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue (y no la saques de la cuarentena).
- Tope total de 40 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance; nada de bucles de 10 min ni comandos que queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Máquina y dispositivos
- La que asigne el coordinador. Tienes permiso para un segundo simulador si la carga y el disco lo permiten (tope 2 en la Max y 1 en la Mini). Tienes permiso para el iPhone 14 por DeviceMCP solo con Yala Dev y cuentas de staging, si una prueba lo necesita. No abras ni actualices el TestFlight.

## DATOS REALES SIN RASTRO (regla de Jürgen, obligatoria en el iPhone 14)
El iPhone 14 de QA tiene la cuenta REAL de Google de Jürgen, con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente: registros, cuentas, presupuestos, pagos, categorías, ajustes.
- Datos de prueba solo si hace falta, siempre con el texto `PRUEBA-` al inicio. Antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos.
- Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales el TestFlight. Las pruebas de cierre de sesión van en el simulador, nunca en el iPhone 14.
- En Yala Dev nunca entres con la cuenta de Jürgen; usa las cuentas de prueba de staging (`test@yala-app.pe`). Si no tienes su contraseña, no la pidas ni la busques: sigue con el simulador.
- El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
- Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`. Si está ocupado, sigue con otra cosa o con el simulador; no reintentes en bucle.

## Qué NO hay que tocar
- Solo lo de `toca:`. Nada de qué se borra al cerrar sesión, ni del arm, ni del techo de la puerta de Grupos (PR #1362), ni de Flujo de caja, presupuesto o textos.
- Las cuatro pruebas de cierre de sesión en cuarentena no se editan: solo salen de `qa/cuarentena.json` si pasan.
- Nada del TestFlight ni de App Store Connect.

## Cómo se sabe que está bien
- Cada card arreglada o anotada como que ya no pasa, con su prueba.
- Tests en verde en `YalaTests/CierreSesion231/`; los casos que salen de cuarentena, 2 de 2 en local.
- Capturas antes y después de lo que se ve.
- Un PR contra 2.3.1 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI.

## Cómo trabajar (común a los lotes de 2.3.1)
- Base y PR a `2.3.1`. Trabaja en tu worktree; no hagas checkout en ~/Yala ni toques sus `.ckdb` sin commitear.
- Pipeline serial: limpiar (simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen) → build con `xcodebuild -jobs 2` sin simulador encendido → encender → probar → apagar y borrar los datos del simulador.
- DerivedData y cachés: al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar. No toques los de una sesión viva. Si el borrado falla, dilo en el cierre.
- Gate después del CI del PR anterior: justo antes del gate mira si el PR anterior a 2.3.1 sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si 2.3.1 no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue.
- Tests nuevos en `YalaTests/CierreSesion231/`. Cada ticket nuevo es un archivo en `tickets/backlog/` con su nombre, declarado en el cierre, y cada ticket nuevo lleva card en el tablero (crea la card o enlaza la que ya exista; `tablero listar --proyecto Yala --version 2.3.1`).
- Toma el turno de merge con `turno_merge.py`. Commits y PR sin firma de IA. Deja el PR en auto-merge y cierra sin esperar el CI. Nunca «mergea si está verde».
- No te saltes pasos ni inventes accesos o credenciales: si te falta algo, `preguntar-bot`. Lo menor y reversible lo decides tú y lo anotas.
- Ningún despliegue desde la sesión (servidor, Supabase, CloudKit, Worker, Sentry, App Store Connect, Vercel). Si un arreglo necesita uno, deja en el cierre una línea «Despliegue para Dan: …» con el comando exacto.
- Entrega: artifact visual de Claude (no Markdown, PDF ni texto plano), con antes y después de cada punto, capturas cuando se ve, y lo que queda para Jürgen. Capturas en `capturas/` del worktree (`antes.png`, `despues.png` por punto) con sus rutas en el resumen.

## Cierre
Cierra sola con `/cerrar-total`. El cierre incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo, o «Nada»), y por cada card del lote: hecha, ya no pasaba, o qué falta y por qué. Al cerrar, apaga y limpia los simuladores que usaste.

## Paso 0 — decisiones (resueltas en semi, sin consulta: ninguna es de producto)

1. **Recuento sin congelar: lectura gruesa fuera del hilo principal + tramo nuevo en él.** `PersonalExportPendingCounter.scanHistory` lee el historial en otro hilo (contexto propio); `pendingChangeCount(…, since:)` suma en el hilo principal solo lo llegado desde 5 s antes de esa lectura. Misma lógica de qué cuenta (conjuntos por objeto: leer dos veces no suma dos). Descartado leer por tramos en el hilo principal: el coste está en recorrer todo el historial sin ancla, y por tramos seguiría siendo segundos de hilo ocupado. El recuento pegado al arm sigue síncrono y sin `await` delante: la lectura de fondo se hace justo antes.
2. **Sin tocar `PrivateSignOutExportGateLogic` ni los tests de escaneo existentes**: las firmas que fijan (`personalHistoryPendingCount(context:) -> Int?`, `pendingPersonalExportCount`) se conservan; el parámetro nuevo es opcional.
3. **Desregistro a los 4 s**: continuación que se reanuda con lo primero que llegue (molde `AppAttestClient.awaitRefresh`), y la petición se cancela al vencer.
4. **Techo tras el arm: 60 s dentro de `PersonalContainerSwap.attemptSignOutSwap`**, para que los cuatro cierres lo hereden sin cambiar sus llamadas (los escaneos fijan `== .swapped`). Vencido: con el almacén nuevo montado → `.swapped` (entra en la app, el re-arranque sigue detrás); sin él → `.ceilingReached` (pantalla de reabrir). `ContentView` no hace falta tocarlo: ya arma la de reabrir al apagarse `inPlaceSwapInFlight`.
5. **Pruebas de interfaz**: cabecera del Panel contra `panel_hero_figure`; la guía arrastra hasta que «Más» desaparezca, con tope y sin perder el mazo.
6. **Reproducción**: 1 y 2 con tests unitarios que miden el bloqueo y el cuelgue (control del camino viejo dentro del test); 3 no tiene medición en aparato (el ticket lo dice): test con un cambio atascado; 4 y 5 corriendo la prueba roja.
