Yala
# Pruebas viejas en rojo de 2.4: Más, Tendencias «Mes pasado», banco de widgets, «Guardar» de Apple Pay y arranque del Panel
card: YAL-413
toca: YalaUITests/Flows/RecordsLote8UITests.swift, YalaUITests/Flows/TrendsInsightCardUITests.swift, YalaUITests/LiveActivities24/LiveActivities24UITests.swift, YalaTests/EficienciaFotoWidgetsArranque/EmpujonFinDeArranqueTests.swift, qa/widget-render/prepare-sources.sh, qa/widget-render/render.sh, qa/widget-render/README.md, qa/cuarentena.json, tickets/backlog/2026-12-12-mas-prueba-registros-debajo-de-panel.md, tickets/backlog/2026-12-12-prueba-mas-registros-debajo-de-panel-vieja.md, tickets/done/2026-12-12-mas-prueba-registros-debajo-de-panel.md, tickets/done/2026-12-12-prueba-mas-registros-debajo-de-panel-vieja.md, tickets/done/2026-12-14-lote-pruebas-viejas-rojo-2-4.md
cierre: cierra-sola
esfuerzo: high
pruebas-ui: si

Tanda nocturna del 14-dic (rutina de las 21:00, autorizada por Jürgen el 11-dic: que ninguna máquina quede vacía de noche). Lote de cinco arreglos chicos de pruebas, un PR y un cierre. Ninguno cambia lo que ve quien usa Yala: son pruebas que caen en 2.4 sin que la app esté rota, o que se caen solas a ratos.

## Qué se pide
1. YAL-413 (cubre también YAL-383, YAL-414 y YAL-419, que son la misma) · RecordsLote8UITests.test_more_recordsCardSitsRightUnderPanel falla siempre en 2.4 (140 no es mayor que 140): espera Registros debajo de Panel, y desde el rediseño de Más (opción B, 11-dic) Panel y Registros son las dos tarjetas grandes de arriba, en la misma fila. Reescribe la aserción para el diseño B: Registros a la derecha de Panel en la misma fila, las dos visibles sin desplazar (y una por fila con texto grande de accesibilidad, si así lo pinta la vista). Si VistaMas24UITests ya cubre exactamente eso, retírala con su porqué en el cierre. Tickets: tickets/backlog/2026-12-12-mas-prueba-registros-debajo-de-panel.md y tickets/backlog/2026-12-12-prueba-mas-registros-debajo-de-panel-vieja.md (pasan a done).
2. YAL-418 · TrendsInsightCardUITests.test_free_lastMonth_addsTheComparisonBullet (YalaUITests/Flows/TrendsInsightCardUITests.swift, cerca de la línea 71) da por hecho que el saldo del mes de la semilla cambia más de un 5 % frente al anterior. El 12-dic noviembre dio S/ 103,981 frente a S/ 100,231 de octubre (+3,7 %) y TrendInsightLogic.bullets omite .comparison cuando la comparación es .stable (umbral 0,05): la prueba cae según el día. Que la prueba cree su propio escenario con más de un 5 % de cambio (seam de UI test o datos propios), o que afirme el bullet que corresponde según la variación real. Si el seam necesita un archivo de la app fuera del toca, amplía el toca solo con ese archivo y anótalo.
3. YAL-416 · El banco de capturas de widgets (qa/widget-render) no compila desde las Live Activities del 12-dic: prepare-sources.sh copia YalaWidgets entero, arrastra la carpeta LiveActivities24 y sus tipos (TarjetaVivaEstado, TarjetaPagoAtributos…) viven fuera de lo que copia. Que prepare-sources.sh excluya LiveActivities24 (o copie los archivos de donde salen esos tipos), sin el rodeo a mano de borrar Generated/Widget/LiveActivities24. No toques YalaWidgets/: en la cola hay otra sesión que lo toca.
4. YAL-425 · LiveActivities24UITests.test_applePay_saveFromTheCard_takesTheExpenseOutOfTheInbox cayó 2 de 5 el 13-dic sobre una rama; sobre origin/2.4 dio 4 de 4 y en el barrido de la build 2 pasó. Córrela sobre la rama de esta sesión detrás de una clase de calentamiento (es la primera de su clase y su primer arranque suele morir en uitest_ready), 3 veces. Si cae, lee la consola de la app en el .xcresult para ver por qué aprobar() no guarda y arréglalo en la prueba; si el fallo está en la app y no en la prueba, no lo arregles aquí: crea ticket y card nuevos y métela en qa/cuarentena.json con su causa, dueño frank y fecha.
5. YAL-52 · EmpujonFinDeArranqueTests.panelCargado_elEmpujonNoRecalcula() fue rescatada al repetirla en la nocturna del 6-dic, fuera de la cuarentena. Que espere a una condición con tope en vez de relojes fijos, como las tres familias arregladas el 7-dic (PR #1365). No la metas en la cuarentena: si no logras que discrimine, déjalo dicho en el cierre.

En paralelo corren o esperan sesiones de la Bandeja, del conflicto del PR 1481 y de la mascota (Mascota, Chat, Grupos, Live Activities, InfoHintButton…): no toques sus archivos.

## Cómo se sabe que está bien
- Las cinco pruebas pasan en local, con un mutante que demuestre que cada una sigue fallando si se rompe lo que cuida (Registros fuera de la fila de arriba; sin la frase de comparación con más de un 5 %; «Guardar» que no guarda; el empujón que recalcula).
- render.sh build sobre 2.4 compila sin pasos a mano.
- Nota de cierre en tickets/done/2026-12-14-lote-pruebas-viejas-rojo-2-4.md, y los dos tickets de backlog de Más pasan a done.

## Qué NO hay que tocar
- Código de la app, salvo un seam de UI test si hace falta (punto 2), y anotado.
- Datos reales de Jürgen. Nada en el esquema de iCloud de producción.
- Simuladores solo con Debug-Dev. En el iPhone 14 de QA no se instala nada encima de la Yala de TestFlight: solo Debug-Dev. Nunca el iPhone personal de Jürgen. Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. En el iPhone 14: no modificar datos existentes, datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar, nada en grupos reales.
- Nada fuera del toca. Si la causa vive en un archivo fuera, amplía el toca solo con ese archivo y anótalo en el cierre; si crece a más de unos 15 archivos, cierra lo estable con PR parcial y deja un encargo de continuación.
- Si aparece una decisión de diseño visible para el usuario que no está tomada, no la inventes: deja la propuesta con la recomendada marcada en el artifact y sigue con lo demás.

## Pruebas y dispositivos
- Compilar UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id y -derivedDataPath propio) y correr los tests filtrados con test-without-building, sin recompilar; se recompila solo cuando cambia el código. Si ya está qa/scripts/pruebas-rapidas.sh en la rama base, úsalo.
- Permiso explícito para un segundo simulador o el iPhone 14 de QA por DeviceMCP, solo Debug-Dev. Si el iPhone 14 está ocupado, sigue con simulador.
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.

## Entrega
- Artifact visual de Claude con cada caso: qué fallaba, la causa en lenguaje simple y la prueba antes y después. Nunca Markdown ni PDF como entregable.
- Cada card del lote (YAL-413, YAL-383, YAL-414, YAL-419, YAL-418, YAL-416, YAL-425 y YAL-52) queda cerrada o movida con motivo.

## Reglas de la sesión
- Nadie contesta preguntas: elige lo recomendado. Lo menor y reversible lo decides y lo anotas; lo que solo Jürgen puede decidir queda en el artifact con la recomendada marcada. Siempre la opción más robusta aunque tome más tiempo.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge de otro PR. Rebasa una sola vez antes de abrir el PR.
- Todo ticket nuevo lleva su card creada o enlazada.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Más: ¿reescribir o retirar RecordsLote8?** Reescribir. `VistaMasUITests` cubre lado a lado y AX5, pero no el orden
   (Registros a la derecha) ni «sin desplazar». Se renombra a `test_more_recordsCardSitsRightOfPanelInTheTopRow` y lanza
   con `-moreTopAccesses panel,records`. AX5 no se duplica: ya lo fija `VistaMasUITests.test_pasadaAX5`.
2. **Tendencias: ¿seam o afirmar según la variación real?** Seam. Una prueba que afirma «lo que toque» no discrimina.
   `DevSeedComparativaMesPasado` (nuevo, `#if DEBUG`, solo con `-uitest`) + 4 líneas en `AppBootstrapper`. Amplía el
   toca con esos dos ficheros y con `qa/coverage/trends-insight-card.json`.
3. **Widgets: ¿excluir LiveActivities24 o copiar sus tipos?** Excluir en el `find` de `prepare-sources.sh`: el banco
   pinta widgets, no Live Activities. `render.sh` resuelve solo simulador y DerivedData, que tampoco funcionaban.
4. **Apple Pay: ¿app o prueba?** Medido: prueba (consulta demasiado amplia que casa con el Panel de fondo). Sin ticket
   ni cuarentena.
5. **Empujón: ¿qué condición?** `StoreRemoteChangeCounter` tras guardar y Panel asentado (`runs >= ventanas` y nada
   cargando), con `EsperaConTope.hasta`. Cambia los ayudantes de todo el fichero.
6. **Gate con el presupuesto de interfaz pasado:** se corre entero, va a «Decidido sin consultar».
