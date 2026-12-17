Yala
# Arreglo de la prueba de deshacer una importación de 3.000 registros: su tope de tiempo falla en el CI y frena el auto-merge de todos los PR de 2.4
---
toca: YalaTests/LoteL30MilesDeRegistros/LoteL30DeshacerTests.swift, YalaTests/LoteL30MilesDeRegistros/LoteL30MedicionTests.swift, YalaTests/LoteL30TopeRelativo/, tickets/backlog/2026-12-16-prueba-deshacer-importacion-falla-en-ci.md, tickets/done/2026-12-16-prueba-deshacer-importacion-falla-en-ci.md
cierre: cierra-sola
esfuerzo: high
card: YAL-514
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 18:07 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 16-dic a las 17:58 (Lima), en el chat: «Encola todo lo que tengas en 2.4 que pueda salir ya». Va primero de los encargos de esta tanda, antes del destrabe de las 21:00, porque esta prueba roja frena a todos.

Cards:
- **YAL-514** (principal, prioridad Alta): https://linear.app/yala-pe/issue/YAL-514 · lee su contexto con `tablero ver YAL-514`.
- YAL-515 (el vigía de PR no resuelve los índices de cobertura) NO va aquí: es de la herramienta de la flota (`~/.claude/scripts`, casa), no de Yala. No lo toques.

Revisado el 16-dic contra los PR recientes de jur211296/Yala y contra tickets/done de origin/2.4: nadie lo ha arreglado todavía. El PR 1517 dejó verde el job de la web, pero este rojo sigue.

## Contexto
La prueba `YalaTests/LoteL30MilesDeRegistros/LoteL30DeshacerTests.swift` (lote L30, PR 1509) mide editar, deshacer, borrar e importar 3.000 registros y exige que cada paso termine en menos de 3 segundos (`static let tope: Duration = .seconds(3)`). En la Max, con el mismo código de 2.4, las 7 pruebas pasan. En el CI de GitHub, que corre en una máquina más lenta y cargada, cae sin que el código esté mal:
- Corrida 49878789433 (PR 1492), «Unit tests (tanda 1)»: `editarCuenta_yDeshacer_dejaTodoComoEstaba` falla en la línea 74 (`editar < Self.tope`) y `importar_yDeshacer_dejaTodoComoEstaba` en la línea 172 (`importar < Self.tope`), con 7,9 s la importación; en un reintento también la línea 183 (`deshacer < Self.tope`).
- Corrida 49854678725 (PR 1501): las tres vueltas fallaron en esta prueba.
Es un check requerido, así que frena el auto-merge de los PR de la mascota (1492, 1493, 1494, 1496, 1498) y de todos los demás que esperan en 2.4 (entre ellos 1511, 1513 y 1510). Jürgen autorizó adelantar el arreglo en lugar de esperar al destrabe de las 21:00.

## Qué se pide
Decisión ya tomada (la recomendada en la card): el tope de tiempo se mide contra una referencia de la MISMA máquina, no contra segundos fijos. La parte que compara los datos (dueños, conteos, «dejaTodoComoEstaba») se queda exactamente igual.
1. Antes de cambiar nada, confirma que el rojo sigue en origin/2.4: mira los últimos runs del CI en 2.4 y de los PR abiertos con `gh run list -R jur211296/Yala --branch 2.4` y `gh run view --job <id> --log` (solo lectura). Si ya está arreglado, no toques nada y ciérralo explicándolo.
2. Reemplaza el tope fijo por uno relativo. Una forma que sirve (recomendada; si encuentras una más robusta, úsala y anótala): medir en la misma corrida un trabajo de referencia con el mismo código (la misma operación sobre una cantidad pequeña, por ejemplo 300 filas) y exigir que la de 3.000 no pase de un múltiplo de esa referencia que deje pasar un crecimiento lineal con margen (10 veces la cantidad cuesta unas 10 veces el tiempo) y que falle con el crecimiento que tenía el código de antes (relaciones fila a fila: editar 3.000 tardaba 6 s, deshacer 5,7 s, borrar 8,8 s). Añade además un tope absoluto muy holgado (por ejemplo 60 s) solo para cazar cuelgues.
3. El ayudante común (medir referencia, comparar, mensaje de fallo con las dos cifras) va en `YalaTests/LoteL30TopeRelativo/`. Aplícalo a todos los pasos de `LoteL30DeshacerTests` con `Self.tope` (editar, deshacer, etiquetar, quitar etiqueta, borrar, importar) y, si `LoteL30MedicionTests.swift` tiene el mismo tope fijo, ahí también.
4. Prueba que la prueba sigue discriminando (mutante): vuelve temporalmente a la forma lenta del código de antes (o mete una espera proporcional en el camino bajo medida) y comprueba que la prueba falla; revierte el mutante y anótalo en el ticket. No dejes el mutante en el PR.
5. Prueba que ya no es frágil: corre las pruebas del lote L30 tres veces seguidas con la máquina cargada a propósito (por ejemplo 6 procesos `yes > /dev/null` en segundo plano, que tú creas y matas al terminar; no mates procesos que no sean tuyos) y tres veces sin carga. Pasan 6 de 6.

## Cómo se sabe que está bien
- Las pruebas de `LoteL30DeshacerTests` pasan tres corridas seguidas con la máquina cargada y tres sin carga, sin quitar ni debilitar ninguna comprobación de los datos.
- Con el mutante (forma lenta) la prueba falla; con el código real, pasa.
- La suite completa, una sola vez antes del PR, sin rojos nuevos.

## Qué NO hay que tocar
- El código de producción (`RecordsViewModel`, el importador, el servicio de transacciones): el lote L30 ya mejoró esos tiempos; aquí solo se arregla la medida de la prueba. Importar 10.000 filas (YAL-102) sigue abierta por otra razón; no la toques.
- Las comprobaciones de datos de la prueba. Los workflows de CI, el vigía de PR, `qa/coverage-index.json` ni nada de la herramienta de la flota.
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
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con la medición: los tiempos de cada paso en la Max y en la Mini (con y sin carga), la referencia y el múltiplo elegido, y el resultado del mutante (falla) frente al código real (pasa). El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-16-prueba-deshacer-importacion-falla-en-ci.md` (card YAL-514). Al cerrar, pásalo a `tickets/done/2026-12-16-prueba-deshacer-importacion-falla-en-ci.md` con su nota: qué se hizo, el mutante y «Decidido sin consultar».

## Cierre de la card en Linear (para que no se trabe)
La card YAL-514 queda en «Lista para lanzar» con su encargo completo antes de arrancar. Al cerrar: `tablero cerrar YAL-514 …` (mira `tablero cerrar --help`). Si falla, no lo repitas: dilo en el cierre.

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
## Paso 0 — decisiones (resueltas en semi, sin consulta: todas menores y reversibles)

- **¿Sigue el rojo?** Sí, medido: `tope = .seconds(3)` en origin/2.4 y la corrida 49878789433 (19:00) cayó en las líneas 172, 183 y 74. Es intermitente (2.4 pasó a las 21:46).
- **Forma del tope**: referencia de 300 filas con la misma operación, en la misma prueba y la misma máquina, medida antes y después de la de 3.000; se toma la mayor de las dos (absorbe la carga que cambia durante la prueba). Límite = máx(múltiplo × referencia, piso pequeño), más un tope absoluto de 60 s para cuelgues. El múltiplo se fija con la medición (lineal ≈ 10×, cuadrático ≈ 100×).
- **Pasos cubiertos**: los 7 `Self.tope` de `LoteL30DeshacerTests`, incluido «leer etiquetas» de la hoja (el encargo no lo nombra, pero usa el mismo tope fijo).
- **`LoteL30MedicionTests`**: no afirma tiempos (solo imprime): no se toca.
- **Mutante**: `RelacionesEnLote.reasignar`/`ponerEtiquetas`/`soltarAntesDeBorrar` vueltos a fila a fila (forma de antes del lote L30); para importar, si su forma vieja no discrimina con 3.000 (ya pasaba el tope fijo de 3 s, ticket del L30), una espera proporcional a las filas al cuadrado en el camino medido.
- **Máquina**: la Mini (aquí corre la sesión). La Max no la uso: otra sesión de Yala puede estar allí; la tabla del artifact lleva la Mini con y sin carga.
