Yala
# Barrido QA de 2.3.1 en el iPhone 14 antes del primer TestFlight
---
toca: docs/qa/barrido-2-3-1-antes-primer-testflight/, YalaTests/BarridoQA231AntesPrimerTestFlight/, YalaUITests/BarridoQA231AntesPrimerTestFlight/, tickets/backlog/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md, tickets/done/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md
esfuerzo: high
cierre: cierra-sola
---

Pedido de Jürgen (4-dic): un barrido de QA de 2.3.1 para identificar más hallazgos antes de la primera versión de TestFlight. Va en la Mini, en el iPhone 14 por DeviceMCP. Usa la skill /barrido-qa. Esta sesión no arregla nada grande: reporta y crea cards.

## Contexto
- La versión publicada es la 2.3 (App Store). El trabajo de 2.3.1 está en `origin/2.3.1` (rama por defecto). Aún no hay TestFlight de 2.3.1.
- Barridos previos de 2.3 (no repetir lo que ya quedó probado y no cambió): `docs/qa/barrido-2-3-final-antes-build-16/`, `docs/qa/barrido-2-3-iphone-14-antes-build-15/`, `docs/qa/barrido-2-3-tras-arreglos-antes-build-15/`, `docs/qa/barrido-2-3-profundo-antes-build-14/`. El barrido final de 2.2 está en el encargo `2026-11-05-barrido-qa-2-2-final`.
- Lo nuevo de 2.3.1 ya mergeado que hay que tener en cuenta (confirma con `git log` y `gh pr list --base 2.3.1`): Solo gastos (lotes A–E), un solo «+» en Panel, Registros y Estadísticas (L01), primer uso sin tropiezos (L07), Bandeja (capa de IA liviana, emparejar y sugerir, sugerencias de descripción), Grupos y Dividir una boleta (L08), hallazgos lote A y E, y Compartido: se respeta la categoría que elegiste (PR #1311).
- PR abiertos a 2.3.1 al encolar (prueba sobre lo mergeado; si alguno entró al arrancar, inclúyelo; no los dupliques ni esperes su CI): #1318 pagos planificados atrasados; #1315 Sentry sin ciudad y favoritos en el iPhone SE; #1312 Yala IA no guarda a ciegas la deuda; #1310 recarga en caliente (solo desarrollo); #1319 y #1305 limpieza técnica; #1304 textos y marcas de Solo gastos (lote B); #1300 legal en nl, pl, ja y zh, manifiesto y Apple Pay sin IA sin el permiso. Los #1300, #1304 y #1305 estaban bloqueados o en conflicto: no abras cards por lo que ya cubren esos PR.
- Cards de 2.3.1 ya abiertas (no dupliques): el Panel se queda ~20 s en el esqueleto (iPhone 14); el esqueleto enseña «Crea tu primera cuenta»; Bandeja (aviso del permiso de IA, «Dejar para después» no guarda el grupo, dos cobros de la misma tanda comparten clave); el primer toque al «+» no abre el menú con el aviso mensual visible; pago planificado de lunes y jueves; Yala IA pide el permiso al crear un favorito; Nuevo registro: al tocar un favorito la fila se pliega; Solo gastos (textos, Primeros pasos y saldo); política de privacidad del histórico de comercios; y las de CI o pruebas inestables. Lista actual: `tablero listar --proyecto Yala --version 2.3.1`. Hallazgos: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`.
- Cards «in qa» al encolar: Compartido (categoría al editar un gasto de grupo, asignada a Jürgen; el arreglo ya está mergeado); Lote L17 legal (el PR #1300 sigue abierto: no la des por hecha); Solo gastos lote D (widget Saldo, Yala IA, Grupos y Exportar).

## Qué se pide
0. Paso 0: `git fetch` y trabaja en el worktree sobre `origin/2.3.1`. No hagas checkout en ~/Yala. Lista real de lo mergeado desde que 2.3 salió a producción y de los PR que sigan abiertos. Comprueba el candado del iPhone 14 (`python3 ~/.claude/hooks/candado_dispositivo.py estado`).
1. Instala en el iPhone 14, por DeviceMCP, la build de 2.3.1 de hoy (Yala Dev, Debug-Dev, staging). En la Mini, un solo simulador y solo para lo que el teléfono no pueda. Si el iPhone 14 está ocupado, sigue con otra cosa o con el simulador; no reintentes en bucle.
2. Prueba solo lo indispensable: lo que afecte gravemente un flujo y no se pruebe bien en el simulador. Prioriza lo nuevo de 2.3.1 (Solo gastos, Bandeja con IA, el «+» único, primer uso, Compartido y la categoría elegida, Grupos y Dividir una boleta) y un recorrido corto de los flujos críticos (entrar, registrar un gasto, presupuestos, pagos planificados, Panel, cierre de sesión). Lo que una prueba automática en verde ya cubre no se repite a mano. Lo ya probado en los barridos de 2.3 y que no cambió no se vuelve a hacer paso a paso.
3. Las cards «in qa» que puedas probar tú, pruébalas con evidencia. Si funcionan, coméntalas y pásalas a done. A Jürgen solo le dejas lo que exige una persona (dos dispositivos, iCloud real, compras, un gesto que DeviceMCP no pueda hacer), con un guion corto de 3 a 5 pasos.
4. Ante un fallo grave, mídalo primero contra la versión publicada (2.3 en el App Store o el TestFlight publicado). Anota si el fallo está también ahí o si entra con el código de 2.3.1 (y, si aplica, en cuál de los PR abiertos). No lo arregles aquí.
5. Cada hallazgo nuevo lleva su propia card en el backlog de 2.3.1, con cierre autónomo, clasificada por gravedad, y una nota de si bloquea o no el primer TestFlight. Ticket en `tickets/backlog/` (archivo propio) enlazado a la card. No dupliques cards ni PR ya abiertos.
6. Esta sesión no arregla nada grande: solo reporta, documenta y crea cards. Un arreglo mínimo de un typo en el propio informe o ticket sí; un arreglo de la app, no.
7. Entrega: artifact visual de Claude (no Markdown, PDF ni texto plano) con lo probado en el iPhone 14, los hallazgos con captura, la gravedad y si bloquean el primer TestFlight, las cards creadas o pasadas a done, y la lista corta de lo que queda para Jürgen. Enlázalo en el cierre. Deja el informe también en `docs/qa/barrido-2-3-1-antes-primer-testflight/`.
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
- Pipeline serial: limpiar, compilar con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar, apagarlo. Al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; no toques las de un worktree vivo.
- Puedes usar el iPhone 14 por DeviceMCP. En la Mini, un solo simulador.
- Arranca sobre `origin/2.3.1`. Justo antes del gate, mira si algún PR anterior de 2.3.1 sigue en CI; si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si `2.3.1` no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el dispositivo van después de ese rebase, una sola vez.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Toda card nueva la creas o enlazas tú.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de código de la app en este PR: los bugs van a cards. Nada de producción, App Store Connect ni subir builds. No hagas checkout en ~/Yala (trabaja en el worktree). Los archivos `.ckdb` sin commitear de Jürgen no se tocan. Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- `docs/qa/barrido-2-3-1-antes-primer-testflight/` con lo probado y su resultado, tickets y cards de cada hallazgo nuevo (gravedad y si bloquea el primer TestFlight), y el artifact visual enlazado en el cierre.
- Un PR contra 2.3.1 con solo lo de `toca:`. Cierra sola con `/cerrar-total` cuando el PR esté mergeado (o explicado por qué no). Todo en español neutro latinoamericano. Apaga y borra los simuladores que usaste; deja la Mini limpia.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Dónde se prueba.** Todo en el iPhone 14 con Yala Dev de `origin/2.3.1` (`a6e84f422`); el simulador no hace falta y no se enciende. Device Hub de Xcode tenía el espejo desde el 4-nov (resto): se reconecta Device MCP.
2. **Qué se prueba.** Lo nuevo de 2.3.1 de la lista del encargo y el recorrido corto de flujos críticos. Lo que ya cubren tests o barridos de 2.3 sin cambios no se repite.
3. **Tickets viejos de `tickets/qa/`** (los nueve que el barrido de la build 15 dejó por decisión, despliegue o visto bueno): se arrastran a la tabla de «lo que se queda» con el mismo motivo, sin volver a probarlos.
4. **Ticket por hallazgo.** El `toca:` solo permite `tickets/backlog/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md`: ese fichero lleva una sección por hallazgo y cada card enlaza la suya. Mover `tickets/qa/2026-12-03-solo-gastos-lote-d-fuera-de-pantalla.md` a `done/` y tocar `docs/TICKETS.md` queda fuera del `toca:`: la card pasa a done y el fichero se anota para la sesión siguiente.
5. **La versión 2.3 (16) en 2.3.1** no es hallazgo: subirla es un paso del encargo de subida, como en 2.2 y 2.3. Va al informe como recordatorio, sin card.
6. **Despliegue del esquema de iCloud** (campo de Compartido): ya lo tiene la card de Compartido; se comenta y se cita en el informe, sin card nueva.
7. **Datos del teléfono.** Son datos de desarrollo de staging: vaciar, borrar y cerrar sesión se decide sin preguntar.
8. **Sin XCUITest ni tests nuevos.** Las carpetas `YalaTests/` y `YalaUITests/` del `toca:` quedan vacías: no hubo flujo determinista nuevo que fijar.
