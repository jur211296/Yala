---
card: YAL-722, YAL-127, YAL-703
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-25
pruebas-ui: si
toca: Yala/App/Services/InboxArrivalJoin.swift, Yala/App/Logic/InboxJoinRecord.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Puente.swift, Yala/Services/DraftService.swift, Yala/App/Views/Inbox/Avisos24/Avisos24ChipLista.swift, Yala/App/Views/Inbox/Avisos24/Avisos24InboxSection.swift, Yala/App/Views/Compartido/PrestamosHojas.swift, Yala/Services/WidgetDataCache.swift, YalaWidgets/Services/WidgetDataService.swift, YalaWidgets/Views/WidgetCategoryBreakdown.swift, YalaWidgets/Widgets/EnQueGastasWidget.swift, YalaWidgets/Widgets/BudgetsWidget.swift, YalaTests/LoteChicoBandejaPrestamosWidget/, tickets/done/lote-chico-bandeja-prestamos-y-widget.md
---
# Lote chico de 2.4: «Separar» y la tarjeta gemela con la fecha exacta, acciones del recordatorio de préstamo en la Bandeja y «≈» en el widget «En qué gastas»

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover ya el lote chico lanzable de 2.4: YAL-722, YAL-127, YAL-703, YAL-763 y YAL-769. Esta sesión hace los tres de la app (YAL-722, YAL-127, YAL-703); los dos de pruebas y CI (YAL-763, YAL-769) van en otra sesión, `lote-chico-pruebas-unit-y-nocturna`, sin archivos en común.

Revisado el 25-dic contra `origin/2.4`: los tres siguen abiertos. El `toca:` nombra los archivos probables; confirma en el código dónde vive cada caso y, si está en otro archivo concreto, tócalo y dilo en el cierre (nunca carpetas enteras). En paralelo corren la sesión de maquetas de la mascota flotante (YAL-771) y el lote de cinco detalles chicos (YAL-773), que no tocan estos archivos.

## Qué se pide

1. **YAL-722 · Bandeja: «Separar» y la tarjeta gemela buscan el aviso con una fecha redondeada.** Ticket `tickets/backlog/bandeja-separar-y-tarjeta-gemela-usan-la-fecha-redondeada.md`. Al unir dos gastos, la fecha del absorbido se guarda en milisegundos y en cerca de la mitad de los casos vuelve con un último dígito distinto, así que su clave ya no coincide. YAL-716 lo cubrió al guardar, descartar y borrar con `ClavesDeAbsorbidos` (`Yala/Services/DraftService.swift`, que suma las fechas vecinas). Quedan dos sitios:
   - **«Separar»** (`Yala/App/Services/InboxArrivalJoin.swift`, `separated.createdAt = member.createdAt`): el gasto recreado puede quedar con otra clave que la de su aviso o su tarjeta, y al resolverlo ese aviso no se iría. Salida anotada: guardar los bits de la fecha en el registro de unión (`Yala/App/Logic/InboxJoinRecord.swift`), con el campo opcional para leer los registros de antes.
   - **La tarjeta gemela** (`LiveActivities24Puente.borradoresRecientes`): arma las claves del absorbido con `ClaveBorrador.de($0.createdAt)` sin sus vecinas. Salida anotada: usar `ClavesDeAbsorbidos`.
   Reproduce primero cada caso con una prueba (una fecha que cambie al guardarse en milisegundos); si alguno no se reproduce, dilo con la evidencia.
2. **YAL-127 · Recordatorio de un préstamo con persona: «Mandarle recordatorio» y «Mover fecha» desde la Bandeja.** El tipo propio `prestamoPersona`, su interruptor «Préstamos con personas» y abrir la ficha de la persona ya entraron en #1650. Falta lo que pedía la maqueta de préstamos con personas (`tickets/done/2026-12-07-maquetas-prestamos-personas-2-4.md`): el aviso del día acordado queda en Bandeja › Avisos con las acciones «Mandarle recordatorio» y «Mover fecha». Hoy se hacen desde la ficha de la persona. Llévalas a la tarjeta de ese aviso en la Bandeja (`Avisos24ChipLista` / `Avisos24InboxSection`), reutilizando lo que ya existe en la ficha: «Recordarle» arma la imagen para compartir (`PrestamosHojas`, imagen para recordarle) y «Mover fecha» abre la hoja de fecha para devolver (`PrestamosHojas`). No cambies el diseño de las tarjetas de otros avisos ni el comportamiento de deslizar. Si el préstamo ya se saldó o se borró, las acciones no deben aparecer o deben avisar con claridad.
3. **YAL-703 · Widget «En qué gastas»: la marca ≈ falta en «Otros» y en el total cuando hay conversiones aproximadas.** 1) La fila «Otros» nunca lleva ≈, aunque junte categorías con conversiones aproximadas (`WidgetCategoryBreakdown.swift` lo dice: «Otros» y las subcategorías no la traen). 2) El total del círculo mide su ≈ contra la suma de movimientos y no contra el neto que enseña: con una devolución grande puede salir sin ≈ mientras Distribución, la pantalla que abre, sí la pone; lo segundo ya pasaba en los círculos de categorías y subcategorías. Además (comentario de Frank del 22-dic en la card), el mismo hueco está en los widgets de Presupuestos (pequeño, mediano y grande): lo que queda, lo gastado y el límite salen sin ≈ cuando hay conversiones provisionales, y el Panel sí la pone (`BudgetsViewModel.rowApproximateMarks`). Siguiente paso anotado: que la foto de la app (`WidgetDataCache` y su DTO en `YalaWidgets/Services/WidgetDataService.swift`) traiga una marca por desglose y lo aproximado de cada fila, medidos contra lo que se enseña. Los campos nuevos del DTO van opcionales, para que una foto vieja siga leyéndose. No cambies el significado de «≈»: solo marca una cifra estimada o salida de una tasa aproximada, con el mismo umbral que la app.

Pruebas nuevas en `YalaTests/LoteChicoBandejaPrestamosWidget/`. Nota del trabajo en `tickets/done/lote-chico-bandeja-prestamos-y-widget.md`; mueve a `tickets/done/` el ticket de YAL-722 si queda resuelto.

## Qué NO hay que tocar

- El tipo de aviso `prestamoPersona`, su interruptor y su destino, que ya están hechos.
- La limpieza de avisos al unir (YAL-716), salvo reutilizar `ClavesDeAbsorbidos`.
- Montos, saldos y el canal de la nube.
- Lo de YAL-763 y YAL-769, la mascota flotante y el lote de cinco detalles chicos.
- `gateway/`, `webapp/`, `Web/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- YAL-722: con una fecha que cambia al guardarse en milisegundos, tras «Separar» el aviso y la tarjeta del gasto recreado se van al resolverlo, y la tarjeta gemela reconoce que su gasto ya está unido; pruebas que lo fijan, con un registro de unión antiguo sin el campo nuevo.
- YAL-127: la tarjeta del recordatorio de préstamo en Bandeja › Avisos ofrece «Mandarle recordatorio» (abre la imagen para compartir) y «Mover fecha» (cambia la fecha y reprograma el aviso); capturas antes y después en claro y oscuro, y en iPhone SE con letra grande.
- YAL-703: «Otros» y el total de «En qué gastas» y de los círculos llevan ≈ con la misma regla que Distribución, incluida una devolución grande; los widgets de Presupuestos también; prueba con una devolución.
- Pruebas nuevas en verde; PR a `2.4` en auto-merge. Al cerrar, deja el resultado en las tres cards (YAL-722, YAL-127, YAL-703).

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que cada punto sigue vigente; si alguno ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros. El catálogo de textos (`Yala/Resources`) no se reserva: textos nuevos en su bloque, en los 16 idiomas.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

Modo semi, nadie delante para lo menor. Los tres puntos siguen vigentes en `origin/2.4` (`ef3d4398a0`), medido en el código.

| Decisión | Respuesta |
|---|---|
| YAL-722: ¿cómo se guarda la fecha exacta? | `createdAtBits: String?` (hex, el formato de `ClaveBorrador`) en `InboxJoinRecord.Member`. Texto y no número: un entero de 64 bits en JSON puede perder precisión. Se usan solo si difieren menos de 1 ms de `createdAt`. Registro antiguo: sin campo, la fecha de siempre. |
| YAL-722: ¿tarjeta gemela? | `ClavesDeAbsorbidos.de(joinRecordRaw:)`, que ya añade las vecinas. |
| YAL-127: ¿dónde van las acciones? | En una fila de botones bajo el aviso, como la maqueta aprobada. La fila conserva su id y sigue abriendo la ficha. |
| YAL-127: ¿cómo se sabe el préstamo? | Por el id del aviso (`prestamo-<uuid>`). Si no existe o está saldado, no hay acciones y el aviso queda como hoy. |
| YAL-127: ¿y si cambia entre pintar y tocar? | Se vuelve a leer al tocar; si ya no está pendiente, las acciones se van y no se abre nada. |
| YAL-703: ¿contra qué se mide cada total? | Contra el neto que enseña su círculo, en valor absoluto, con el umbral de siempre. Una marca por desglose. |
| YAL-703: ¿«Otros»? | Lo aproximado que no está en las filas mostradas, contra el importe de «Otros». |
| YAL-703: ¿filas de subcategoría? | Sin marca, como en la app. |
| YAL-703: ¿foto vieja sin campos? | El total cae a la marca anterior; «Otros» y Presupuestos, sin marca. |
