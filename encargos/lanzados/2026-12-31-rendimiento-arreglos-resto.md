Yala
# Arreglar la fluidez al guardar, en Reportes, al volver al Panel y en grupos, y el gasto de la Gota
---
card: YAL-913
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
pruebas-pesadas: si
depende: Yala/rendimiento-arreglos-alta, Yala/paridad3-avisos-ia, Yala/paridad3-personas-grupos, Yala/paridad4-estadisticas-reportes, Yala/arreglo-pr-1804-conflicto-1
toca: Yala/Services/Spotlight/SpotlightIndexService.swift, Yala/App/Views/Reports/FinancialReportView.swift, Yala/App/Views/Panel/PanelView.swift, Yala/App/ViewModels/NewTransactionViewModel.swift, Yala/App/Logic/Rendimiento231/PaginaOcultaEspera.swift, Yala/App/Views/Reports/ReportComparisonViews.swift, Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift, Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift, Yala/App/Logic/ComparativeLabelsLogic.swift, Yala/App/Logic/PrediccionGasto/PrediccionGastoEntrada.swift, Yala/App/Models/AppRouter.swift, Yala/App/Views/Shared/RouterConsumer.swift, Yala/App/Views/Panel/BudgetsWidget.swift, Yala/App/Views/Groups/GroupDetailView.swift, Yala/App/ViewModels/GroupDetailViewModel.swift, Yala/Services/CloudSync/CloudAuthService.swift, Yala/App/DesignSystem/Mascota/MascotaGota.swift, Yala/App/Views/Shared/GotaVivaSobreElMas.swift, Yala/App/DesignSystem/Mascota/MascotaReglas.swift, YalaTests/RendimientoArreglosResto/, tickets/backlog/2026-12-29-rendimiento-lote-3.md, tickets/done/2026-12-29-rendimiento-lote-3.md, tickets/backlog/2026-12-29-rendimiento-lote-4.md, tickets/done/2026-12-29-rendimiento-lote-4.md, tickets/backlog/2026-12-29-rendimiento-lote-5.md, tickets/done/2026-12-29-rendimiento-lote-5.md, tickets/backlog/2026-12-29-rendimiento-lote-6.md, tickets/done/2026-12-29-rendimiento-lote-6.md, docs/rendimiento/2026-12-30-arreglos-resto/
---

## Contexto

Escrito el 2026-12-30 a las 08:50 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4, con prioridad media. Card YAL-913.

La medición de fluidez en el iPhone 14 de QA (29-dic-2026, PR #1788, card YAL-845, ya en `2.4`) dejó seis tickets de arreglo. Jürgen aprobó el 30-dic-2026 a las 08:45 (hora de Lima) encolarlos en dos sesiones. Esta es la segunda, con los cuatro restantes. La primera, «Arreglar la fluidez de Presupuestos y Estadísticas en el iPhone 14» (card YAL-912), va antes y esta espera a que termine.

- `tickets/backlog/2026-12-29-rendimiento-lote-3.md`: **Guardar un gasto: el Panel se congela justo mientras el gasto vuela a su fila.** El vuelo y lo que sigue miden 687 ms; abrir el formulario, 436 ms. Causas: Spotlight vuelve a leer todos los movimientos en el hilo principal (`SpotlightIndexService.readSlice`); Reportes, montada y oculta, evalúa su `body` (`FinancialReportView.swift`); `NewTransactionViewModel.loadData`; el Panel cuenta sus movimientos en cada `body` (`PanelView.userRecordCount`).
- `tickets/backlog/2026-12-29-rendimiento-lote-4.md`: **Reportes: entrar a Flujo de caja y a Comparativa se siente lento.** Flujo de caja, entrar: 473 ms. Comparativa, entrar: hasta 501 ms. Causas: el nombre del período comparado se arma de nuevo en cada lectura y crea un `DateIntervalFormatter` (`FinancialReportView.comparedPeriodName`, `ComparativeLabelsLogic.swift`); el pronóstico del mes corre de una vez en el hilo principal (`CashFlowMonthDetailView.cargarPrediccion`). El vidrio de los botones de Comparativa quedó descartado: no lo toques por fluidez.
- `tickets/backlog/2026-12-29-rendimiento-lote-5.md`: **Volver al Panel y abrir un grupo: pausas de 0,3-0,4 s y esqueleto encima de los gastos.** Volver al Panel, mediana 319 ms; abrir un grupo, 393 ms. Causas: `AppRouter.markReady` (desde `RouterConsumer.swift`); `SmallCardMinHeightLayout` mide dos veces cada tarjeta pequeña (`BudgetsWidget.swift`); `canCurrentUserParticipate` lee la sesión en el Llavero en cada `body` (`GroupDetailViewModel.swift`, `CloudAuthService.swift`); `.yalaSkeleton` se funde encima de los gastos del grupo (`GroupDetailView.swift`).
- `tickets/backlog/2026-12-29-rendimiento-lote-6.md`: **La Gota se duerme cuando nadie toca la app.** Con la app quieta, la Gota de ahora gasta 13,5 % de procesador (Yala más `backboardd`); sin Gota, 0,8 %. Jürgen dio su visto bueno el 30-dic-2026 a las 10:32 (hora de Lima), textualmente: «Yo creería que sí puede dormirse, ¿no?». La Gota se duerme cuando nadie toca la app y se construye sin clip previo. Esta decisión reemplaza la nota del ticket que lo dejaba esperando y la que pedía un clip antes de construir.

El informe, los datos y los scripts están en `docs/rendimiento/2026-12-29-iphone14/` (`index.html`, `datos/`, `scripts/`). Lee los cuatro tickets y el informe antes de tocar código. Las cifras son «peor congelamiento» del hilo principal, con 3.100 movimientos de muestra.

## Qué se pide

1. **Arregla los lotes 3, 4 y 5** siguiendo su propuesta, o una mejor si la medición lo justifica:
   - Lote 3: Spotlight espera a que la app esté quieta o lee en un contexto de segundo plano; si solo cambió un registro, indexa ese. Reportes oculta no se evalúa (`PaginaOcultaEspera`). El recuento del Panel se guarda con la carga y no se repite en el `body`.
   - Lote 4: los nombres de los períodos se calculan una vez por `body` y se pasan a las filas, con el formateador guardado por idioma. El pronóstico del mes va por tramos (`CesionDelHilo`) y llega después de la tabla.
   - Lote 5: `markReady` no avisa si no hay nada en cola. La medida de las tarjetas se guarda en el `cache` del `Layout`. La sesión se lee una vez por carga. Si el grupo ya tiene datos en el teléfono, entra sin esqueleto. Antes de tocar el desplazamiento del Panel, mídelo otra vez: las cifras del informe son con la Gota de antes.
2. **Implementa el lote 6 como dice su ticket.** Tras un rato sin tocar la pantalla, la Gota del «+» se queda quieta con los ojos cerrados y al primer toque se despierta. A los 10 s sin toques, la respiración termina su ciclo y la línea de tiempo se para. Con Reducir movimiento no cambia nada. Constrúyelo directamente, sin clip previo para Jürgen. Mide con `reposo.sh` el procesador de Yala más `backboardd` con el Panel quieto, antes y después.
3. **Mide cada arreglo antes y después en el iPhone 14 de QA** (UDID `00008110-001A35A6267A401E`, conectado a la Mini). Si la sesión corre en la Max, llega al teléfono por DeviceMCP o por Wi-Fi, como hizo la medición. Usa los scripts de `docs/rendimiento/2026-12-29-iphone14/scripts/` (`lanzar.sh`, `grabar.sh`, `ruta.py`, `analizar.py`, `parpadeos.py`, `reposo.sh`), la misma semilla de 3.100 movimientos, Yala Dev en Release-Dev con `-uitest-movimiento`, y mediana de 3 repeticiones. Mide el «antes» sobre la base actual antes de cambiar código. Anota junto a cada cifra la hora, si fue por cable o Wi-Fi y la batería. Antes de usar el teléfono, mira `python3 ~/.claude/hooks/candado_dispositivo.py estado`; si está ocupado, avanza con otra parte y no reintentes en bucle. Al terminar, libéralo.
4. **Simuladores.** Se permite un segundo simulador, con tope de 2 en la Max y 1 en la Mini. El simulador sirve para preparar o reproducir; sus cifras no reemplazan las del iPhone. Sigue el orden: limpiar, compilar con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar, apagar. Compila una vez con `build-for-testing` y corre las pruebas filtradas con `test-without-building`; la suite completa, una sola vez antes del PR.
5. **Pruebas.** Las pruebas nuevas van en `YalaTests/RendimientoArreglosResto/`. Un gasto nuevo sigue saliendo en la búsqueda de iOS (test de Spotlight), los textos de los períodos no cambian en los 16 idiomas, y los avisos y ofertas siguen saliendo (tests del router).
6. **Tickets.** Si un lote queda terminado, muévelo con `git mv` de `tickets/backlog/` a `tickets/done/`, con `status: done` y una breve resolución con las cifras de antes y después. Si queda a medias o espera una decisión, déjalo en backlog con una nota.
7. **Entrega.** Arranca ya sobre `origin/2.4`. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Abre un solo PR hacia `2.4` con `Part of YAL-913` en el cuerpo y déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).
8. **Cierre visual.** Un único artifact visual de Claude, en español neutro latinoamericano, con el antes y el después de cada arreglo: cifras, capturas o cuadros del vídeo del iPhone 14 (el esqueleto encima de los gastos del grupo), y el veredicto frente al criterio de cada ticket; incluye el antes y el después del lote 6. Nada de Markdown ni PDF como entregable. Revisa cada imagen: sin textos encimados ni cortados, y sin notificaciones personales. Guarda la copia, los datos y lo que agregues a los scripts en `docs/rendimiento/2026-12-30-arreglos-resto/`; las trazas `.trace` quedan fuera del repo.
9. **Tamaño.** Apunta a unas 2 horas. Si pasas de 5 compactaciones, cierra con un PR parcial de lo que esté estable y deja un encargo de continuación en «lista para lanzar».
10. **Preguntar, no saltar.** Si algo del encargo no se puede hacer, si una cifra no llega a la meta o si hay que decidir algo de producto, pregunta con `preguntar-bot`, dando 2 o 3 opciones y tu recomendación; no lo saltes ni lo asumas.

## Qué NO hay que tocar

- **Sin cambios de diseño.** Si un arreglo necesita cambiar cómo se ve o se comporta algo para la persona, no lo construyas: déjalo como propuesta en el artifact, con opciones y recomendación. La única excepción es el lote 6, que Jürgen aprobó el 30-dic-2026: impleméntalo como dice su ticket.
- **Qué pasa al tocar una gráfica.** Jürgen todavía no eligió entre las propuestas A, B y D; no cambies ese comportamiento en ninguna vista.
- **No uses el iPhone personal de Jürgen** ni datos reales; solo el iPhone 14 de QA y datos de muestra.
- Los lotes 1 y 2, la web, `gateway/`, `mcp/` y cualquier otro ticket fuera del `toca`. No despliegues nada.

## Cómo se sabe que está bien

- **Lote 3**, en el iPhone 14 con la misma semilla y mediana de 3: el tramo del vuelo ≤ 350 ms y abrir el formulario ≤ 300 ms; un gasto nuevo sigue saliendo en la búsqueda de iOS.
- **Lote 4**: entrar a Flujo de caja y a Comparativa ≤ 300 ms, y los textos de los períodos no cambian en los 16 idiomas.
- **Lote 5**: volver al Panel ≤ 250 ms desde las cinco páginas, abrir un grupo ≤ 300 ms, y en el vídeo de abrir un grupo con datos no aparece el esqueleto. Los avisos y ofertas siguen saliendo.
- **Lote 6**: medido antes y después con `reposo.sh`; en el iPhone 14 con el Panel quieto y pasados 15 s, el procesador de Yala más `backboardd` queda en ≤ 2 % y la Gota despierta en el primer toque. Con Reducir movimiento no cambia nada.
- El PR hacia `2.4` solo cambia rutas del `toca`, y el artifact muestra el antes y el después medidos en el iPhone 14.

## Cierre

Escribe la nota de cierre con el enlace al artifact y las cifras de antes y después. Cierra la card YAL-913 con `tablero cerrar --evidencia <carpeta>`, enlazando el PR y el artifact.

El resumen de cierre trae las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Al cerrar, apaga y limpia los simuladores que usaste y borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen. Termina con `/cerrar-total`.

## Paso 0

Decisiones tomadas antes y durante la construcción (31-dic-2026).

| Pregunta | Decisión | Por qué |
|---|---|---|
| El iPhone 14 no responde (ni cable ni Wi-Fi, en la Max y en la Mini). ¿Qué se hace? | **Opción B, contestada a las 13:03**: código y pruebas ahora; las cifras del simulador solo orientan; tickets 3-6 en backlog con nota; PR parcial; la medición de estos cuatro lotes queda preparada aparte de la de Presupuestos y Estadísticas. | Los criterios de tiempo son del iPhone 14 y no se dan por cumplidos sin medir. |
| Spotlight: ¿esperar a que la app esté quieta o leer en segundo plano? | Leer cada tramo fuera del hilo principal, en un contexto que nace y muere ahí. | Quita el trabajo del hilo principal en vez de moverlo; es el molde de `ImportFueraDelHilo`. |
| Spotlight: ¿indexar solo el registro que cambió? | No hace falta añadirlo: el plan ya escribe solo las diferencias. Lo caro era leer. | – |
| Reportes oculta: ¿congelar su `body`? | No. Se abarata: los nombres de los períodos se calculan una vez y con el formateador guardado. | Congelarla dejaría a sus vistas con registros o cuentas ya borrados, y leer uno borrado cierra la app en iOS 27. |
| Recuento del Panel | Se para en el primer registro; no se guarda aparte. | Quien lo usa solo mira si es cero. |
| Sesión del grupo | Se guarda quién soy, con una clave de todo lo que lo decide menos el Llavero; cada carga la olvida. | Un cambio de rol se ve en el acto. |
| Esqueleto del grupo | Las pestañas se montan con la carga ya hecha. El esqueleto queda para el grupo abierto desde su aviso. | No cambia la espera del aviso (card th4n). |
| La Gota: ¿qué cuenta como toque? | Cualquier toque que empiece en la ventana, y que su página aparezca. | «Al primer toque se despierta.» |
| Decisión pendiente del 31-dic 11:21 (fijar en la Max la sesión que republica la maqueta D) | No aplica a este encargo. | Es de cómo se lanza otra sesión. |
