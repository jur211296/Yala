Yala
# Barrido QA de 2.4 antes de la build 2: la Live Activity con identidad, cuotas, préstamos, marcas ≈ y lo que entró desde la build 1
---
toca: docs/qa/barrido-2-4-build-2/, YalaUITests/BarridoQA24/Build2/, tickets/backlog/2026-12-13-barrido-qa-2-4-build-2-hallazgos.md, tickets/done/2026-12-13-barrido-qa-2-4-build-2-hecho.md
esfuerzo: high
cierre: cierra-sola
card: YAL-422
pruebas-ui: si
depende: Yala/live-activity-identidad-textos-y-monto, Yala/live-activity-identidad-tarjeta-indigo
---

Pedido de Jürgen (13-dic, t2384u): «Luego de esas dos implementaciones, quiero que metas un barrido y una subida a testflight.» Esta es la primera de las dos sesiones: el barrido. La subida (`Yala/subida-testflight-2-4-build-2`, card YAL-423) arranca cuando esta cierre y lee su informe. Usa la skill /barrido-qa. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar».

Esta sesión espera en la cola a que cierren las dos piezas de la identidad de la Live Activity (YAL-420 textos y monto, YAL-421 tarjeta índigo). No es un barrido de la app entera: el de la build 1 (`docs/qa/barrido-2-4-build-1/`) ya la recorrió. Este barrido se centra en **lo que entró desde la build 1** (PR #1441 en adelante) y en volver a mirar lo que esos cambios pudieron romper.

## Paso 0 · qué código se barre (sin esperar a nadie)
1. `git fetch`. Trabaja sobre `origin/2.4` actual en un worktree (no hagas checkout en ~/Yala).
2. Por cada sesión de `depende:` busca su PR (rama `encargo/…-<slug>` o `gh pr list --base 2.4 --state all --limit 80`) y comprueba con `git merge-base --is-ancestor` si ya está dentro. **No esperes el CI ni el merge de ningún PR.** Si alguno no está dentro todavía, barre lo que hay, anota exactamente qué PR faltó y qué áreas quedaron sin probar por eso (queda en el informe y en «Saltado o asumido sin preguntar»); la subida lo vuelve a medir.
3. Lista el inventario real de lo nuevo: `git log --first-parent origin/2.4 8c607ca325..origin/2.4` (8c607ca325 es el commit de versión de la build 1). Hoy son los PR #1441 a #1464 y las dos piezas de identidad; saca la lista real del log.
4. El job `gateway` del CI está rojo en 2.4 desde los merges de #1463 y #1464 (un test de `applepay-pendiente`: «el correo del mismo pago no avisa»). Es del servidor, no de la app; no lo midas ni lo arregles aquí, solo anótalo en el informe. El PR #1457 (cuotas con intereses) puede seguir abierto por ese mismo rojo: si no está dentro, barre sin él y anótalo.
5. Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`.

## Contexto: lo nuevo desde la build 1 (lo que se barre)
- **Live Activity de Apple Pay y sus hermanas**: la tarjeta enseña cuenta y categoría con la app cerrada y se va al vencer (YAL-405); el servidor no avisa dos veces el mismo gasto de Apple Pay y del banco (YAL-406); la tarjeta se actualiza y se cierra por push (YAL-408); la identidad de Yala (YAL-420: «Aprobar en Yala», «Poner el monto en Yala», «Falta la cuenta», «Falta la categoría», monto de la isla sin «S/» y sin decimales desde 1 000; YAL-421: tarjeta índigo con logo e ícono en pantalla bloqueada e isla, las cuatro tarjetas). Los textos en los 16 idiomas.
- **Cuotas**: editar una compra en curso conserva la primera cuota (#1462), pasar a cuotas una compra que ya iba en cuotas (#1454), la tarjeta en tres partes y la lista de cuotas de cada tarjeta (#1455), pasar a cuotas una parte del saldo inicial (#1456), chip de cuotas en el registro y la bandeja (#1449), cuotas en la tarjeta y el corte (#1447), fila, detalle y primera cuota (#1446), el arreglo del ×100 al editar precio y TEA (#1441, el que la build 1 dejó pendiente).
- **Préstamos**: fila en la lista (#1448), asistente y formulario (#1451), logo del banco (#1452), pantalla propia (#1453).
- **Bandeja**: pagos registrados que reaparecían (#1442).
- **Estadísticas, flujo y widget**: marcas ≈ y cifras que cuadran (lote L19, #1463).
- **Fondo de los campos** de los formularios con la tarjeta de Yala en Oscuro y Liquid Glass (#1464).
- Hallazgos de los barridos de la build 1 que decían «arreglado»: vuelve a probarlos (`docs/qa/barrido-2-4-build-1/parte-a/` y `parte-b/`).
- Cards de 2.4: `tablero listar --proyecto Yala --version 2.4`. Hallazgos: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`. No dupliques cards ni PR.

## Qué se pide
1. **Orden de las pruebas** (regla de Jürgen): primero todo lo que se pueda en **Yala Dev** (staging) y en simulador; después lo de un solo dispositivo con **TestFlight en el iPhone 14 de QA**; al final lo de dos dispositivos. El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
2. **Recorrido en Yala Dev y simulador**, con datos realistas, iPhone chico y grande, claro y oscuro, es-419, en, pt-BR y ja en lo que cambió, y texto grande (XXL) en lo nuevo:
   - Live Activity: las cuatro tarjetas (Apple Pay con cuenta y categoría, falta la cuenta, falta la categoría, el banco lo confirmó) con el ayudante de pruebas de la app (`LiveActivities24PruebaUI`), en pantalla bloqueada e isla; textos nuevos, monto corto con 42.90, 954.50, 1,254.90, 12,480.00 y US$, índigo y logo en claro y oscuro, y que nada se corte.
   - Cuotas: crear, editar (primera cuota conservada, precio y TEA sin ×100, también con región de punto de miles), pasar a cuotas una compra y una parte del saldo inicial, tarjeta en tres partes, chip en el registro y la bandeja, con intereses si ya entró.
   - Préstamos del banco: lista, asistente, formulario, logo y pantalla propia.
   - Estadísticas, Flujo de caja y widget: marcas ≈ y que las cifras cuadren entre sí; Panel y Registros alrededor.
   - Los formularios con el fondo nuevo (los siete editores y el del préstamo del banco): claro, oscuro, Liquid Glass.
   - Regresión corta de lo que sigue funcionando: entrada, Panel, Registros, Presupuestos, Pagos planificados, Bandeja, Planificación, Ajustes, exportar, volver del fondo. Lo que una prueba automática en verde cubre no se repite a mano, pero se mira una vez.
3. **iPhone 14 con TestFlight** (segundo bloque): comprueba en solo lectura qué versión y build trae instaladas (no actualices nada); lo que esa build no traiga no se prueba ahí: queda para la verificación posterior a la subida. Solo regresiones que el simulador no reproduce (cuenta real, widgets, notificación del banco). Un pago real de Apple Pay no se hace: la Live Activity con un pago real queda como guion de 3 a 5 pasos para Jürgen.
4. **Dos dispositivos** (último bloque): cuentas de staging, Compartido y grupos (solo staging), préstamos entre dos personas, sincronización de la Nube con cuotas editadas. Tienes permiso para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 por DeviceMCP, en Yala Dev. Lo que no se pueda reproducir, anotado para Jürgen con un guion de 3 a 5 pasos.
5. **Cards «in qa» de 2.4** que puedas probar tú: con evidencia, coméntalas y pásalas a done si funcionan. A Jürgen solo lo que exige una persona.
6. **Ante un fallo grave**: mídelo **antes de decidir si entra**: contra la versión publicada (la de la App Store; averigua cuál es con `asc`) y contra la build 1 de 2.4. Anota si viene de antes o entra desde la build 1 y con qué PR. Si ya estaba en la publicada o en la build 1, no frena por sí solo; si es nuevo, sí lo decides con la medición a la vista.
7. **Arreglos**: los **menores** (hasta unos 3 archivos y 60 líneas, sin servidor, sin esquema, sin tocar lo que otra sesión viva declara en su `toca:` — míralo en `python3 ~/.claude/scripts/coordinador.py estado`) van **en el mismo PR**, con su prueba filtrada y la lista de archivos tocados en el cuerpo del PR. Los **grandes**, o los que chocan con otra sesión, son card nueva (punto 8). Si un arreglo menor deja la app distinta a lo que el barrido midió, vuelve a probar esa área.
8. **Cada hallazgo no arreglado**: card propia en el backlog de 2.4 (`tablero crear --proyecto Yala --version 2.4 --cierre cierra-sola --relacionada-con YAL-422 --agente frank`) con gravedad y nota de **si frena la subida**; la card queda enlazada en el ticket y en el artifact. Un solo ticket, `tickets/backlog/2026-12-13-barrido-qa-2-4-build-2-hallazgos.md`, con una sección por hallazgo. La nota de cierre va aparte, en `tickets/done/2026-12-13-barrido-qa-2-4-build-2-hecho.md` (nombre distinto al del ticket de backlog).
9. Si un flujo determinista nuevo merece fijarse, una prueba en `YalaUITests/BarridoQA24/Build2/`; si no, la carpeta no se crea y lo dices.
10. **Entrega**: artifact visual de Claude (no Markdown, PDF ni texto plano) con lo probado por área, hallazgos con captura, gravedad, medición contra la publicada, si frenan la subida, arreglos hechos en el PR, cards creadas o pasadas a done, despliegues pendientes de Dan y lo que queda para Jürgen. Informe también en `docs/qa/barrido-2-4-build-2/`. En el cierre y el informe, una línea explícita: «La subida puede seguir: sí/no, porque…». Si hay `BLOQUEANTE:` o un hallazgo grave sin resolver que viene de 2.4, «no». Un despliegue pendiente de Dan no es «no» por sí solo: lo mide la subida.

## DATOS REALES SIN RASTRO (obligatoria en el iPhone 14)
El TestFlight del iPhone 14 tiene la cuenta REAL de Jürgen con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente.
- Datos de prueba solo si hace falta y con `PRUEBA-` al inicio; antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces restaurar, desinstales, reinstales ni actualices el TestFlight. Nunca conectes ni desconectes integraciones reales. Ningún pago real.
- Nunca el iPhone 18 Pro Max personal de Jürgen.
- En Yala Dev nunca con la cuenta de Jürgen; solo `test@yala-app.pe`. Si no tienes su contraseña, no la pidas ni la busques: sigue con el simulador.
- El esquema de iCloud va solo a Development; nunca a Producción.
- Si el iPhone 14 está ocupado (candado), sigue con otra cosa; no reintentes en bucle.

## Cómo trabajar
- La máquina la asigna el coordinador. En la Max, hasta dos simuladores; en la Mini, uno. Pipeline serial: `xcodebuild -jobs 2` sin simulador encendido, luego encender, probar y apagar. Borra tu DerivedData al arrancar y al cerrar; apaga y limpia los simuladores; borra las cachés de XcodeBuildMCP de worktrees que ya no existen. Sin preguntar.
- **Compila una sola vez y reusa**: `xcodebuild build-for-testing` con `-destination 'platform=iOS Simulator,id=<udid>'` y `-derivedDataPath` propio; cada tanda filtrada con `test-without-building -only-testing:…`. Recompila solo si cambia el código.
- Pruebas de interfaz: solo las de este barrido y las de lo nuevo; si una falla 2 veces por timeout, anótala como inestable y sigue; ninguna espera de más de 3 min sin avance; la suite completa no se corre.
- **Tope de 5 compactaciones**: si pasas de 5, cierra lo estable con un PR parcial y deja una continuación (card nueva en «lista para lanzar» con el resto del barrido) para que Frank la encole.
- Toma el turno de merge con `turno_merge.py`. Commits y PR **sin firma de IA**. PR contra 2.4 en **auto-merge**; cierra sin esperar el CI ni el merge de otro PR. No toques los `.ckdb` sin commitear de ~/Yala.
- Accesos que falten: `preguntar-bot`. No inventes credenciales, permisos ni decisiones de seguridad.

## Qué NO hay que tocar
- Fuera de `toca:` solo los arreglos menores del punto 7, con su lista en el PR. Nada de producción, App Store Connect, despliegues, servidor/gateway, esquemas de iCloud ni subir builds.

## Cómo se sabe que está bien
- Informe en `docs/qa/barrido-2-4-build-2/`, ticket de hallazgos, cards de cada hallazgo enlazadas con si frena la subida, artifact visual enlazado y la línea «La subida puede seguir: sí/no». Cero datos `PRUEBA-` en la cuenta real al cerrar.
- Un PR contra 2.4 en auto-merge, con la lista de archivos tocados; cierra sin esperar el CI.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección» (o «Nada»).

## Paso 0 (resuelto por la sesión, 13-dic 18:40)

- Código barrido: `origin/2.4` en `0ba37f412` (PR #1441–#1464) **más** las dos piezas de identidad fusionadas solo en
  un worktree local (`f3c7cab98`): #1465 (textos y monto) y #1466 (tarjeta índigo) siguen abiertos con auto-merge,
  frenados por el rojo de `gateway` (1 caso de `applepay-pendiente.test.ts`). Se fusionan limpias; se barren igual.
- #1457 (cuotas con intereses) no entra: abierto por el mismo rojo. Cuotas con intereses queda sin barrer.
- Publicada: 2.3.1 (`v2.3.1`). Build 1 de 2.4: `8c607ca325`. iPhone 14: TestFlight 2.4 (1) y Yala Dev 2.3.1 (5).
- Máquina: Max. Simuladores propios: Frank-B2-17Pro y Frank-B2-16e.
