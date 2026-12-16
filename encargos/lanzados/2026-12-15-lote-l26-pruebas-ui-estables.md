Yala
# Lote L26 · Pruebas de interfaz estables: salud financiera, campos, Grupos, monto en CHF, pagos que se repiten e iPad
---
toca: YalaUITests/SaludFinancieraDetalle/, YalaUITests/SaludFinancieraHojaLote/, YalaUITests/Flows/BulkEditUITests.swift, YalaUITests/Flows/RecordsLote8UITests.swift, YalaUITests/Flows/RecordsLote8BUITests.swift, YalaUITests/Flows/SettingsLote15UITests.swift, YalaUITests/Flows/TopPrimaryActionUITests.swift, YalaUITests/Flows/AccountCardReportsUITests.swift, YalaUITests/Flows/AdaptiveNavigationUITests.swift, YalaUITests/Flows/ReceiptDropUITests.swift, YalaUITests/PagosQueSeRepiten/, Yala/Seed/DevSeedCobrosSinPlan.swift, qa/cuarentena.json, tickets/backlog/2026-12-15-lote-l26-pruebas-ui-estables.md, tickets/done/2026-12-15-lote-l26-pruebas-ui-estables.md
cierre: cierra-sola
esfuerzo: high
card: YAL-114
escrito: 2026-12-15
pruebas-ui: si
pruebas-pesadas: si
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Es el lote L26 del roadmap de 2.4 (puesto 40). card YAL-114, https://linear.app/yala-pe/issue/YAL-114. Unas 2 h.

## Contexto
Cuatro cards: YAL-44 (estabilidad de pruebas de interfaz: panel de salud financiera, campos que borran al centro, Grupos de la tanda 6 y el cursor del monto en francos suizos con texto grande que pierde teclas: 1,249.50 quedó en 12.00; confirmar o descartar si es un bug real), YAL-34 (XCUITest de «Pagos que se repiten» con una semilla de cobros sin plan: Netflix y una suscripción en dólares), YAL-91 (en iPad caen BulkEdit, RecordsLote8, SettingsLote15, TopPrimaryAction, AccountCardReports y AdaptiveNavigation por diferencias de pantalla) y YAL-22 (ReceiptDropUITests.test_lockedPDF falla 2 de 5 en iPad: crash de UIKit al retirar la contraseña enfocada, y una vez el soltar no abre la hoja). Lee cada card con `tablero ver <card>` y su ticket si lo nombra (YAL-44, YAL-34, YAL-91, YAL-22), y mide primero en origin/2.4 que el problema siga: si una ya no pasa, no la toques y dilo en el cierre con la evidencia.

Revisado el 15-dic: ninguna está hecha. El PR #1488 (cinco pruebas viejas en rojo) ya arregló otras pruebas; no repitas lo suyo.

## Qué se pide
1. Cada prueba inestable pasa 5 de 5 en su simulador (iPhone y, las de iPad, en iPad Pro 13), o queda en cuarentena en `qa/cuarentena.json` con dueño, fecha y causa medida.
2. Las esperas son por condición, nunca por reloj.
3. YAL-44, monto en CHF: reprodúcelo; si es bug real del producto, no lo arregles aquí: card nueva en el backlog de 2.4 con la evidencia (`tablero crear --proyecto Yala --version 2.4 --relacionada-con YAL-114 --agente frank`).
4. YAL-22: si el crash pasa con la app (no solo en la prueba), igual: card nueva con evidencia; la prueba queda estable o en cuarentena.
5. YAL-34: semilla nueva `Yala/Seed/DevSeedCobrosSinPlan.swift` (solo DEBUG y con su argumento `-uitest`) y su prueba en `YalaUITests/PagosQueSeRepiten/`. Si la semilla necesita registrarse en el arranque de pruebas (por ejemplo `UITestHooks.swift`), cambio puntual y anotado.
6. Las pruebas de Grupos de la tanda 6 y de campos que borran al centro: si sus archivos no están en el toca, ampliación puntual y anotada.

## Cómo se sabe que está bien
- Tabla en el artifact: cada prueba, antes (x de 5) y después (5 de 5 o cuarentena con motivo).
- Prueba nueva de «Pagos que se repiten» en verde; si se rompe la tarjeta, cae (mutante probado y revertido).
- Cada card cerrada con `Part of` en el PR.

## Qué NO hay que tocar
- El código de producto: este lote arregla pruebas y semillas. Los bugs de producto que salgan van a cards nuevas.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización).
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nada de producción, App Store Connect, despliegues de gateway, web o Supabase: si algo necesita despliegue, queda anotado para Dan en el cierre.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido; después enciende, corre cada prueba filtrada con `test-without-building -only-testing:…` y apaga. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. La suite completa, una sola vez antes del PR.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev y con las reglas de arriba. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador; no reintentes en bucle.
- Simulador de iPhone y de iPad Pro 13; en la Max pueden ir los dos a la vez, en la Mini uno detrás del otro.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con la tabla de estabilidad de cada prueba antes y después, las cuarentenas con motivo y las cards nuevas si salieron bugs de producto. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-lote-l26-pruebas-ui-estables.md` (card YAL-114, https://linear.app/yala-pe/issue/YAL-114); al cerrar, pásalo a `tickets/done/2026-12-15-lote-l26-pruebas-ui-estables.md` con su nota (qué se hizo, capturas, «Decidido sin consultar»).
- En el cuerpo del PR, `Part of` con cada card que cierre.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo)

1. **Qué pruebas son las de YAL-44:** la card no las nombra; salen del cierre del 1-dic. Tabla en el ticket.
2. **Qué cuenta como «antes»:** la corrida local sobre 9d0716694 más siete corridas de interfaz del CI sobre 2.4.
3. **Lo que ya pasa no se toca:** Grupos, campos que borran al centro, BulkEdit, tres de TopPrimaryAction y el PDF con contraseña.
4. **Bug de la app en iPad (tutoriales):** `XCTExpectFailure` solo en iPad, no cuarentena, que taparía el iPhone.
5. **Monto en CHF:** bug real (YAL-483). La prueba mide si la fila cabe, así que comprueba lo escrito y repite si faltan teclas.
6. **Semilla:** va con el perfil `cuenta-con-movimientos`; `minimal` ya planifica un Netflix y la propuesta no saldría.
7. **Fuera del toca, puntual:** `AppBootstrapper.swift` (4 líneas), `PanelHealthCompactUITests`, `TextosGrandesPanelYRegistroUITests`, un archivo de cobertura, tres tickets, `docs/DECISIONS.md` y memoria.
8. **Presupuesto de interfaz:** se pasó de 30 min porque el encargo pide 5 de 5.
