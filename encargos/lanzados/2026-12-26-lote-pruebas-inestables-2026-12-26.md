Yala
# Lote nocturno 2026-12-26: pruebas automáticas que fallan sin que falle la app
---
card: YAL-784
escrito: 2026-12-26
toca: YalaTests/VolverAPro/VolverAProSandboxTests.swift, YalaTests/ResumenAproximadosYEstabilidad/CursorDelMontoEnLosDemasCamposTests.swift, YalaUITests/CalendarioPagosOpcionA/CalendarioPagosOpcionAUITests.swift, qa/scripts/guion-tanda-check.py, qa/scripts/guion-tanda-check-test.sh, qa/cuarentena.json, tickets/backlog/volver-a-pro-sandbox-sin-producto-en-suite-completa.md, tickets/done/volver-a-pro-sandbox-sin-producto-en-suite-completa.md, tickets/backlog/2026-12-25-dos-pruebas-inestables-calendario-y-volver-a-pro.md, tickets/done/2026-12-25-dos-pruebas-inestables-calendario-y-volver-a-pro.md, tickets/done/2026-12-26-lote-pruebas-inestables.md
esfuerzo: high
cierre: cierra-sola
pruebas-pesadas: si
pruebas-ui: si
---

## Contexto
Tanda nocturna sin choques del 26-dic-2026 sobre `2.4`. Son pruebas que caen a ratos sin que falle la app, y si nadie las mira el CI se pone rojo de forma intermitente. Revisado a las 21:10 Lima: no hay PR trabados, las dos máquinas estaban vacías y nada de esto tiene PR abierto ni otra sesión encima.

1. **YAL-603 y YAL-604 · «Volver a Pro» con StoreKit: `VolverAProSandboxTests` cae en la suite completa y pasa sola**
   - Medido el 18-dic en la Max (19.633 casos, 3 rojos: `Product.products` vacío en las líneas 50 y 63; `proHistory != .refunded` en la 82) y otra vez el 25-dic en la Mini (20.590 casos, 3 rojos en la línea 50) y en la Max (2 de 3). Solas, 3 de 3 en verde sobre el mismo binario.
   - El commit c29f7d778e (22-dic) ya hizo que espere la compra y el reembolso; lo que falta es el producto que no llega. Tickets: `tickets/backlog/volver-a-pro-sandbox-sin-producto-en-suite-completa.md` y la mitad de `tickets/backlog/2026-12-25-dos-pruebas-inestables-calendario-y-volver-a-pro.md`.
   - Sospecha inferida: otra suite deja sucio el `SKTestSession` o el StoreKit del proceso. Salida barata: esperar también al producto con el mismo techo de 30 s. Mejor: encontrar qué suite lo ensucia y aislarla.
2. **YAL-553 · Cursor del monto: aviso «Main Thread Checker: UI API called on a background thread»**
   - `YalaTests/ResumenAproximadosYEstabilidad/CursorDelMontoEnLosDemasCamposTests.swift` llama a UIKit fuera del hilo principal desde el PR 1519. Falta `@MainActor` en esa suite (hoy no lo tiene). La otra mitad de YAL-553 es el punto 1.
3. **`CalendarioPagosOpcionAUITests` arrastra de más** (mitad del ticket `2026-12-25-dos-pruebas-inestables-calendario-y-volver-a-pro.md`)
   - 1 rojo en la tanda del gate (esquema `Yala Dev`) y 3 de 3 verdes sola. El día 3 empieza en y=660; `bringToMiddle` solo arrastra hacia arriba y, si el primer arrastre se pasa, los siguientes lo alejan más. Qué hacer: arrastrar hacia abajo cuando el día queda por encima de la franja, como `subirSobreLaBarra` en `ConciliadorUITests`.
4. **YAL-669 · El comprobador de la tanda de QA no lee Linear y da «nada fuera» con 0 cards**
   - `qa/scripts/guion-tanda-check.py --tablero` dijo «tablero in qa: 0» el 21-dic con 17 cards de Yala en QA en Linear.
   - Qué hacer: que lea las cards en QA con `tablero listar --proyecto Yala --estado qa --json` y que falle si la lectura no se puede hacer o vuelve vacía sin motivo. `qa/scripts/guion-tanda-check-test.sh` cubre los dos casos (cuenta las cards de hoy; exit 1 si una no está en el guion). Solo lectura del tablero: no cambies ninguna card.

## Qué se pide
1. Arreglar los cuatro puntos en un solo PR contra `2.4`, sin tocar código de la app (solo pruebas y scripts de QA).
2. Si tras el arreglo `VolverAProSandboxTests` sigue cayendo en la suite completa, llévala a `qa/cuarentena.json` con dueño (frank) y fecha (5-ene-2027), y deja en el cierre qué suite la ensucia o qué se midió.
3. Mover a `tickets/done/` los dos tickets resueltos y dejar la nota del lote en `tickets/done/2026-12-26-lote-pruebas-inestables.md`.
4. Al cerrar con `/cerrar-total`, cerrar también YAL-603, YAL-604, YAL-553 y YAL-669 con `tablero cerrar`, junto con la card del lote.

## Qué NO hay que tocar
- Ningún archivo de `Yala/` ni de `YalaWidgets/`: si una prueba revela un fallo real de la app, déjalo con ticket y no lo arregles aquí.
- No cambiar los flujos del CI (`.github/`) ni el tablero.
- No desplegar nada ni tocar producción.

## Cómo se sabe que está bien
- La suite completa de `YalaTests` pasa con `VolverAProSandboxTests` dentro en tres corridas seguidas, sin el aviso de hilo de la prueba del cursor del monto (o la prueba está en cuarentena con dueño y fecha, explicando por qué).
- `CalendarioPagosOpcionAUITests` pasa en tres corridas filtradas seguidas.
- `qa/scripts/guion-tanda-check-test.sh` en verde y el comprobador cuenta las cards de Yala que hoy están en QA.
- PR contra `2.4` en auto-merge, sin firma de IA, y las cards cerradas.

## Reglas de trabajo
- **Tanda nocturna autónoma:** nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». Si algo exige de verdad una decisión de producto o de UI de Jürgen, no la inventes: deja ese punto fuera, con su ticket, y sigue con el resto.
- **Una sesión Yala/marketing por máquina:** respeta el límite de la flota.
- **Simuladores y seguridad del iPhone 14 / Yala Dev:** tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP si hiciera falta (tope: 2 simuladores en la Max y 1 en la Mini). Solo en Yala Dev o staging; nunca datos reales, nunca producción ni el dispositivo personal de Jürgen. Al terminar, apaga y limpia los simuladores que usaste.
- **Sin firma de IA:** commits y PR van sin firma de IA (ni Co-Authored-By de IA); el hook la rechaza.
- **Descripciones de comandos:** da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- **Compilar una vez, probar muchas:** compila una vez con `build-for-testing` (simulador por id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building` sin recompilar; recompila solo si cambia el código.
- **Auto-merge sin esperas:** trabaja sobre `origin/2.4`, rebasa una sola vez antes de abrir el PR, deja el PR contra `2.4` en auto-merge y cierra sin esperar el CI ni otros PR.
- **Límite de compactaciones:** si la sesión pasa de 5 compactaciones, cierra lo estable con un PR parcial y deja un encargo de continuación.
- **DerivedData y cachés:** al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- **Entregable visual y cierre:** termina con `/cerrar-total`. La entrega final es un artifact visual de Claude (con capturas de antes y después si el cambio se ve); no Markdown ni PDF. El cierre incluye **«Saltado o asumido sin preguntar»**, **«Decidido sin consultar»** y **«Lección»**.
- **Encargo viejo:** si alguno de los puntos ya está resuelto en `origin/2.4`, no lo rehagas: ciérralo con la evidencia (commit o prueba) y sigue.

## Paso 0

**D1 · «Volver a Pro»** → primero medir dentro de la suite completa, con una sonda temporal, cuánto tarda el producto; después, esperar con el techo de 30 s. Descartado: la cuarentena de entrada, que solo tapa.
**D2 · Cursor del monto** → `@MainActor` en la suite entera. Descartado: solo en los casos con `TextSelection`, que deja la puerta abierta al siguiente caso.
**D3 · Calendario** → el arrastre mide lo que falta, va en los dos sentidos y suelta sin inercia; si no llega, falla diciéndolo. Descartado: copiar los pasos fijos de `subirSobreLaBarra`, que pueden oscilar alrededor de la franja.
**D4 · Comprobador de la tanda** → una lista vacía solo vale si el proyecto entero sí devuelve cards y ninguna está en QA; una card sin `estado` es error. Descartado: fallar siempre con la lista vacía, que daría rojo el día que la cola quede a cero.
**D5 · Cómo se nombra una card en el guion** → por su id de Linear (`YAL-406`), con o sin comillas. El sufijo de cuatro letras del tablero anterior deja de contar.
