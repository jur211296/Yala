Yala
# Lote de conciliación y Bandeja después de TestFlight: intereses juntos, cuotas en la Bandeja, cobros parecidos, «≈» en presupuestos y una sola Gota
---
card: YAL-742
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
depende: Yala/cierre-2-4-y-testflight
toca: Yala/App/Logic/Conciliador/ConciliadorCuotas.swift, Yala/App/Logic/Conciliador/ConciliadorParejas.swift, Yala/App/Views/Inbox/, Yala/App/Views/Budgets/, Yala/App/DesignSystem/MascotaEsperas1/, Yala/App/DesignSystem/MascotaEsperas3/, YalaTests/LoteConciliacionBandejaPostTF/, tickets/done/lote-conciliacion-bandeja-post-tf.md
---

Escrito: 2026-12-23. Jürgen aprobó los hallazgos de cierres ese día en su 1:1 (t2562u). Esta sesión va **después del cierre de 2.4 y la subida a TestFlight**: la cola la hace esperar a esa sesión.

## Contexto

Seis hallazgos de cierres del 23-dic: conciliación de cuotas (PR #1682), conciliación inteligente con IA (PR #1680) y las sesiones 2 y 3 de la mascota (PR #1681 y #1683). El `toca:` nombra las zonas probables; confirma en el código dónde vive cada caso y, si está en otro archivo concreto, tócalo y dilo en el cierre (nunca carpetas enteras de `Yala/`).

## Qué hay que hacer

1. **Interés que junta varias compras** (`h-b79ab54c32`, card relacionada YAL-736, ticket `conciliacion-interes-junto-con-una-cuota-ya-registrada`): si el banco junta el interés de varias compras en una fila y una ya está en cuotas, puede contarse dos veces. Cuenta también las cuotas ya registradas al buscar la suma de intereses, para que se cuente una sola vez y la conciliación cuadre.
2. **La Bandeja pierde las cuotas** (`h-b66f6ba4d8`): una compra completa enviada a la Bandeja llega con su total y su fecha, sin las cuotas. Que conserve las cuotas hasta confirmarla.
3. **Ajuste del mes anterior** (`h-aa7a445fad`): si el mes anterior se cerró con «Ajustar» por un cobro sin asentar, el «Sí» de este mes no deshace ese ajuste.
4. **Cobros idénticos** (`h-98c1e2d9f8`): con varios cobros idénticos en pocos días y varios «No» cruzados, puede volver a preguntar por uno ya confirmado. No duplica dinero, pero molesta.
5. **«≈» al crear un presupuesto** (`h-1e00659813`): al crear un presupuesto, «Te quedan» no lleva «≈» aunque el gasto salga de una tasa provisional.
6. **Una sola Gota para las esperas** (`h-4a4ea18887`): la Gota de la sesión 3 de la mascota y la de la sesión de la Bandeja (PR #1679) hacen casi lo mismo, porque corrieron a la vez. Únelas en una sola pieza común, sin cambiar lo que se ve; revisa también si `GotaTrabajando` de la sesión 4 se puede unir.
7. Pruebas nuevas en `YalaTests/LoteConciliacionBandejaPostTF/` para los puntos 1 a 5. Nota del trabajo en `tickets/done/lote-conciliacion-bandeja-post-tf.md`.

## Qué NO hay que tocar

- El modelo y el esfuerzo de lectura de estados de cuenta (`gpt-6-luna` en razonamiento bajo).
- El diseño aprobado de la mascota: al unir las piezas no cambia lo que se ve.

## Cómo se sabe que está bien

Cada caso queda corregido con prueba nueva en verde; la Bandeja conserva las cuotas; hay una sola pieza de la Gota para esas esperas, con las mismas capturas de antes y después; PR en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

Verificado en `origin/2.4` (43f2da0e3): los seis casos siguen vigentes. `ConciliadorCuotas.swift`, `ConciliadorParejas.swift` y
`Views/Budgets/` no existen: lo de conciliar vive en `ConciliadorMotor.swift`, `ConciliadorModelo.swift` y `ConciliadorTarjeta.swift`, y
las tarjetas al crear un presupuesto en `FirstBudgetFlowView`, `AsistentePresupuestoView` y `ChatGuidedFlowCard`.

- **1 · Interés junto:** la suma cuenta también las cuotas ya registradas que entraron por el capital. Su parte sale de la fila del
  banco solo si Yala ya apuntó ese interés; si no lo apuntó, se queda como falta, porque es un cobro que Yala no tiene.
- **2 · Cuotas en la Bandeja:** el borrador las guarda en `evidence`, detrás de lo que escribe el banco. Una columna nueva pediría
  desplegar el esquema de iCloud y el servidor antes de publicar; `rawText` no sirve porque es parte del ancla de sincronización.
  `evidence` ya viaja por iCloud y por la nube y no se enseña en estos borradores. Una versión anterior ve el borrador como hoy.
- **3 · Ajuste del mes anterior:** solo se deshace el ajuste que creó «Ajustar» (a las 12:00 del último día del período anterior) y
  creado después del registro. La parte deshecha queda apuntada en el ajuste (`metaRef`) para no deshacerla dos veces; si queda en
  cero, se borra. La tarjeta de la pregunta lo avisa con una línea nueva en los 16 idiomas: el «Sí» cambia un registro de la persona.
- **4 · Cobros idénticos:** los «Sí» se aplican antes que los «No» al recalcular, así que lo confirmado no se vuelve a repartir.
- **5 · «≈»:** la regla de la fila de Planificación (`rowApproximateMarks`), en «Te quedan» y en «X de Y» de la misma tarjeta.
- **6 · Una sola Gota:** `GotaDeEspera`, con la luz de cada pantalla como parámetro para no mover un píxel. `GotaTrabajando` también
  se une. Las pruebas viejas que nombraban las piezas retiradas pasan a nombrar la nueva, sin aflojar lo que comprueban.
