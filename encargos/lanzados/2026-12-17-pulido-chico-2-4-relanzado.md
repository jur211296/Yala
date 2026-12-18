Yala
# Pulido chico de 2.4 (relanzado): chip de Planificación a la vista, hoja de la cuenta con texto grande, prueba de cambio de moneda, regla del reloj de la nube y gancho de fin de turno
---
toca: Yala/App/Views/Planning/PlanningView.swift, Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift, YalaUITests/SoloGastosDecididas/SoloGastosDecididasUITests.swift, .claude/rules/swiftdata-cloudkit.md, .claude/settings.json, YalaUITests/PulidoChico24/, YalaTests/PulidoChico24/, tickets/backlog/2026-12-10-hoja-cuenta-saldo-recortado-en-ax5.md, tickets/done/2026-12-10-hoja-cuenta-saldo-recortado-en-ax5.md, tickets/backlog/2026-12-10-solo-gastos-cambio-de-moneda-uitest-elige-cuenta-bloqueada.md, tickets/done/2026-12-10-solo-gastos-cambio-de-moneda-uitest-elige-cuenta-bloqueada.md, tickets/backlog/2026-12-16-pulido-chico-2-4.md, tickets/done/2026-12-16-pulido-chico-2-4.md
cierre: cierra-sola
esfuerzo: medium
card: YAL-521
escrito: 2026-12-17
pruebas-ui: si
---

Escrito: 2026-12-17 11:05 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó relanzarlo el 17-dic hacia las 10:55 Lima, en el chat de Frank (decisión t2447u: «Si»). Lote de cinco arreglos chicos, todos ya claros y sin decisión pendiente. Lo encargó originalmente el 16-dic («Encola todo lo que tengas en 2.4 que pueda salir ya»).

## Por qué se relanza (léelo primero)
La primera sesión de este mismo encargo arrancó el 16-dic en la Max y se cortó sola a las 18:41 Lima, a los 12 minutos, sin commit ni PR. Dejó trabajo a medias SIN COMMITEAR en su worktree de la Max:
`/Users/max-jur/Claude/worktrees/Yala-2026-12-16-pulido-chico-2-4-planificacion-cuenta-y-ganchos`
Cambios que quedaron ahí: `.claude/settings.json`, `Yala/App/Views/Planning/PlanningView.swift`, `YalaUITests/SoloGastosDecididas/SoloGastosDecididasUITests.swift`, y las carpetas nuevas `YalaTests/PulidoChico24/` y `YalaUITests/PulidoChico24/`, más `tickets/backlog/2026-12-16-pulido-chico-2-4.md`.
- Al empezar, mira ese diff (en la Max: `git -C <ruta> diff` y los archivos sin seguir; desde la Mini, lo mismo con `ssh max '…'`). Úsalo solo como punto de partida: nada de eso está probado, así que revisa y prueba todo lo que rescates como si fuera tuyo. Si no te sirve, ignóralo y haz el trabajo desde origin/2.4.
- No trabajes dentro de ese worktree viejo: tu sesión trabaja en el suyo. Cuando tu PR ya esté abierto en auto-merge, borra ese worktree viejo, su rama local `encargo/2026-12-16-pulido-chico-2-4-planificacion-cuenta-y-ganchos` (no tiene commits propios ni PR) y su DerivedData, sin preguntar, y dilo en el cierre.
- Revisado el 17-dic: ninguna de las cinco cards entró por otro PR. El PR 1513 que menciona el punto 4 ya está mergeado en origin/2.4: parte de lo que hay hoy en `.claude/rules/swiftdata-cloudkit.md`.

Cards (lee cada una con `tablero ver <id>` antes de empezar; su «Contexto» trae la evidencia):
- **YAL-521** (card del lote, prioridad Baja): https://linear.app/yala-pe/issue/YAL-521
- YAL-133 (Baja): el chip elegido de Planificación queda fuera de pantalla. https://linear.app/yala-pe/issue/YAL-133
- YAL-125 (Baja): la hoja de la cuenta corta fechas e importes con el texto más grande. https://linear.app/yala-pe/issue/YAL-125
- YAL-129 (Baja): una prueba de cambio de moneda elige una cuenta bloqueada. https://linear.app/yala-pe/issue/YAL-129
- YAL-57 (Media): la regla del reloj de la nube quedó desfasada. https://linear.app/yala-pe/issue/YAL-57
- YAL-128 (Baja): el gancho de fin de turno falla en worktrees sin carpeta de sesiones. https://linear.app/yala-pe/issue/YAL-128

Revisado el 16-dic y de nuevo el 17-dic contra los PR recientes de jur211296/Yala y contra tickets/done de origin/2.4: ninguna de las cinco está hecha. Fuera de este lote, a propósito: las otras cards de 2.4 que piden una decisión de Jürgen o son de otra índole.

## Contexto y qué se pide

### 1. YAL-133 · Planificación: el chip elegido queda fuera de pantalla
Planificación tiene cuatro chips (Presupuestos, Planificados, Cuotas y Metas) en una barra con scroll horizontal (`navigationChipsBar` en `Yala/App/Views/Planning/PlanningView.swift`). En el iPhone 17 Pro, al tocar Metas la barra vuelve al principio y el chip elegido queda fuera de la pantalla. En el iPhone SE con texto XXL solo caben Presupuestos y Planificados, sin ningún trozo del tercero que invite a deslizar. Evidencia en `~/Claude/entregas/2026-12-11-barrido-qa-2-4-parte-a/capturas/` (17pro-oscuro/25-metas.png y se-xxl-claro/25-metas.png; si no están en esta máquina, están en la Max).
- Al elegir un chip, la barra se desplaza para dejar ese chip a la vista (ScrollViewReader con `scrollTo` y ancla centrada, sin animación brusca ni rebote del encabezado).
- En el SE con texto XXL se tiene que notar que hay más chips: lo mínimo es que el último chip visible asome cortado. Si eso exige cambiar el diseño de la barra, hazlo solo lo necesario y anótalo en «Decidido sin consultar».
- Prueba de interfaz en `YalaUITests/PulidoChico24/`: tocar Metas y comprobar que el chip está dentro de la pantalla (frame del chip contenido en la ventana), en iPhone 17 Pro y en SE con texto XXL.

### 2. YAL-125 · Hoja de la cuenta: «Así se forma tu saldo» corta fechas e importes con el texto más grande
Con el texto de accesibilidad al máximo (AX5) la hoja corta «Saldo al 27…» e importes como «S/5,5….00». Ya pasaba antes del conciliador. Ticket: `tickets/backlog/2026-12-10-hoja-cuenta-saldo-recortado-en-ax5.md` (trae la causa y el sitio). Dónde: `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift`, `balanceEquation` (cerca de la línea 400). Las filas ponen etiqueta e importe lado a lado; con texto grande el importe debe bajar bajo la etiqueta con `AdaptiveRowStack` (`Yala/App/Views/Shared/AdaptiveRowStack.swift`, ya existe; no lo cambies), como en el resto de filas de concepto más importe.
- A tamaño normal la hoja queda idéntica (compara capturas antes y después).
- Prueba de interfaz en `YalaUITests/PulidoChico24/` a AX5 que compruebe que las cuatro filas (saldo inicial, entró, salió, saldo hoy) se leen enteras (sin «…»).

### 3. YAL-129 · La prueba del aviso de cambio de moneda con «Solo gastos» elige una cuenta bloqueada
`SoloGastosDecididasUITests.test_cambioDeMoneda_conSoloGastos_hablaDeLosGastos` (`YalaUITests/SoloGastosDecididas/SoloGastosDecididasUITests.swift`) usa la semilla minimal: la «Cuenta Principal» tiene transferencias y su moneda sale bloqueada. Ticket: `tickets/backlog/2026-12-10-solo-gastos-cambio-de-moneda-uitest-elige-cuenta-bloqueada.md`. Arreglo: que la prueba use la cuenta «PRUEBA-Cambio de divisa» de la semilla `-uitest-seed-cambio-divisa` (`Yala/Seed/DevSeedCambioDeDivisa24.swift`, ya existe; no la cambies), sin transferencias. Solo se toca la prueba. Hecha cuando el caso pasa en el simulador comprobando el aviso de los gastos.

### 4. YAL-57 · Actualizar la regla del reloj de la nube
`.claude/rules/swiftdata-cloudkit.md` (líneas 586 a 599 el 11-dic) sigue diciendo «con la guarda de deriva, no sin ella» y que un teléfono atrasado más de 4 minutos no integra. Desde el lote de nube 2.4 (PR 1411), `observePulled` integra sin la guarda de deriva y `send` mide contra max(hora de pared, último sello del servidor). Reescribe ese apartado para que describa el comportamiento actual, con la referencia del servidor y por qué ya no hay guarda al integrar. Antes, comprueba el comportamiento en el código de origin/2.4 (`CloudSyncEngine` y vecinos) en vez de fiarte de esta descripción; si el código dice otra cosa, escribe lo que dice el código y anótalo. Solo documentación. El PR 1513, que también tocaba ese fichero, ya está mergeado: parte de la versión de origin/2.4 y conserva lo suyo.

### 5. YAL-128 · Gancho de fin de turno sin carpeta de sesiones
En `.claude/settings.json`, el hook «Stop» corre `echo "[…] Sesion terminada" >> .claude/sessions/activity.log` con ruta relativa; en un worktree sin esa carpeta falla con «No such file or directory». Arreglo mínimo: crear la carpeta antes (`mkdir -p` sobre la ruta absoluta del proyecto con `CLAUDE_PROJECT_DIR`) y escribir ahí. No cambies los otros hooks. Comprueba en un worktree temporal sin `.claude/sessions` (créalo y bórralo tú) que el hook ya no falla, y que el JSON sigue siendo válido.

## Cómo se sabe que está bien
- YAL-133: al elegir cualquiera de los cuatro chips queda a la vista; en el SE con texto XXL se nota que hay más. La prueba nueva pasa.
- YAL-125: a AX5 se leen enteras las cuatro filas; a tamaño normal, igual que hoy. La prueba nueva pasa.
- YAL-129: el caso pasa en el simulador.
- YAL-57: la regla describe el comportamiento real del código.
- YAL-128: el hook no falla en un worktree sin carpeta de sesiones.
- Pruebas nuevas en verde y la suite completa una sola vez antes del PR.

## Qué NO hay que tocar
- El diseño de Planificación más allá de lo dicho (orden de chips, nombres, contenido de cada vista). `AdaptiveRowStack` ni la semilla del cambio de divisa. El resto de la hoja de la cuenta.
- La Bandeja (`Yala/App/Views/Inbox/`), las piezas de la mascota, lo de iCloud y cierre de sesión (`Yala/Services/CloudSync/`) y los campos de monto: los tienen otras sesiones.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (va solo a Development; un despliegue a producción solo lo hace Dan con autorización). Nada de producción, App Store Connect, gateway, web ni Supabase. Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros: fuera del toca, solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido. Después enciende el simulador, corre cada prueba filtrada con `test-without-building -only-testing:…` y apágalo. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. La suite completa, una sola vez antes del PR.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador y no reintentes en bucle. Reglas del iPhone 14 (cuenta real de Jürgen con TestFlight):
  - Nunca instales un build Debug encima del Yala de TestFlight: solo Debug-Dev.
  - No toques datos reales ni modifiques los existentes. Los datos de prueba se llaman «PRUEBA-…» y se borran antes de cerrar (la lista de lo creado y borrado va en el cierre).
  - Nada en Compartido ni en grupos. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight. No conectes ni desconectes integraciones reales. Ningún pago real.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
  - Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Las contraseñas y los códigos nunca van a un chat ni a un archivo.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después de las cards con cambio visible: el chip de Planificación a la vista (iPhone 17 Pro y SE con texto XXL) y la hoja de la cuenta a AX5, con capturas reales y una de control a tamaño normal; las otras tres (prueba, regla y gancho) con una línea y la evidencia. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-16-pulido-chico-2-4.md` (cards YAL-521, YAL-133, YAL-125, YAL-129, YAL-57, YAL-128). Al cerrar, pásalo a `tickets/done/2026-12-16-pulido-chico-2-4.md` con su nota: qué se hizo, capturas y «Decidido sin consultar». Los dos tickets de YAL-125 y YAL-129 también pasan a `tickets/done/` con su nombre.

## Cierre de las cards en Linear (para que no se traben)
YAL-521 la mueve el arranque a «En curso»; se cierra con `tablero cerrar YAL-521 …` (mira `tablero cerrar --help`). Las otras cinco son hijas del lote: ciérralas con `tablero cerrar <card> --veredicto done …` aunque estén en Backlog y sin encargo; no las pases por Lista ni les escribas encargo. Repetir `tablero cerrar` con los mismos datos es seguro. Si sale «ATASCADA ·», no muevas la card a mano: corre `tablero-desfase --reparar`. Si alguna de las cinco no se pudo (o ya estaba hecha), ciérrala con el veredicto que corresponda y dilo en el cierre.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o la más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Lo que pueda gastar dinero (API de pago, créditos de uso, servicios con cobro) NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre. Si algo ya no pasa o ya está hecho en origin/2.4, no lo toques y dilo en el cierre con la evidencia.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Part of` con cada card.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`qa/coverage/*.json`, `tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.