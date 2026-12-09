Yala
# Barrido QA profundo final de 2.3.1, con todos los lotes del cierre dentro, antes del TestFlight definitivo
---
toca: docs/qa/barrido-2-3-1-final/, YalaUITests/BarridoQA231Final/, tickets/backlog/2026-12-07-barrido-qa-2-3-1-final.md, tickets/done/2026-12-07-barrido-qa-2-3-1-final.md
esfuerzo: high
cierre: cierra-sola
card: tablero-barrido-qa-profundo-final-de-2-3-1-antes-z3mt
depende: Yala/pulido-2-3-1, Yala/cierre-sesion-y-pruebas-2-3-1, Yala/movimiento-banco-perdido-bandeja-2-3-1, Yala/lote-ajustes-estadisticas-presupuesto-glosario-2-3-1, Yala/pago-planificado-cuenta-en-asistente-y-bandeja-al-instante-2-3-1
---

Pedido de Jürgen (7-dic, 09:16 Lima): «dejame un ultimo barrido profundo, el testflight definitivo». Esta es la primera de las dos sesiones: el barrido. La subida definitiva (`Yala/subida-testflight-2-3-1-definitiva`) lee este cierre. Usa la skill /barrido-qa. Esta sesión no arregla nada de la app: prueba, reporta y crea cards.

A diferencia de los barridos anteriores de 2.3.1, este es **profundo**: es el último antes de cerrar la versión. Recorre la app entera, no solo lo nuevo.

## Paso 0 · que lo que se barre sea el código final (antes de gastar horas)
Esta sesión espera en la cola al pulido y al lote de cierre de sesión, pero esas sesiones cierran con auto-merge sin esperar el CI.
1. `git fetch`. Lista todos los PR con base `2.3.1` abiertos o mergeados desde el PR #1364 (`gh pr list --base 2.3.1 --state all --limit 50`). Deben estar dentro de `origin/2.3.1` (`git merge-base --is-ancestor`) por lo menos: pruebas inestables del CI (#1365), CI y registro (#1366), web y textos (#1367), flujo de caja opción A (rama `encargo/2026-12-07-flujo-partida-motivo-opcion-a`), pulido (`encargo/…-pulido-2-3-1`) cierre de sesión y pruebas (`encargo/…-cierre-sesion-y-pruebas-2-3-1`) el de pago planificado con cuenta en el asistente y Bandeja al instante (`encargo/…-pago-planificado-cuenta-…-2-3-1`), el lote de Estadísticas, presupuesto desde Ajustes y glosario (`encargo/…-lote-ajustes-…-2-3-1`) y el movimiento del banco que no llegaba a la Bandeja (`encargo/…-movimiento-banco-perdido-bandeja-2-3-1`; si ese cierre deja un cambio del gateway pendiente de despliegue por Dan, anótalo y prueba la Bandeja desde la notificación con lo que haya).
2. Si alguno sigue abierto con el CI corriendo, espera con una línea de avance cada 3 min, hasta 60 min.
3. Si alguno no entró (rojo, conflicto, trabado, cerrado sin merge, o la sesión cerró sin PR), **no barras código viejo**: checkpoint y `BLOQUEANTE:` con el PR y qué le pasa, para que Frank lance un destrabe.
4. Con todo dentro, trabaja sobre `origin/2.3.1` actual en un worktree (no hagas checkout en ~/Yala). Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`.

## Contexto
- Barridos anteriores de 2.3.1: `docs/qa/barrido-2-3-1-antes-primer-testflight/`, `docs/qa/barrido-2-3-1-tras-tirones/` y `docs/qa/barrido-2-3-1-logo-y-flujo/`. Léelos para saber qué falló antes y vuelve a probar cada hallazgo que quedó marcado como arreglado.
- El último TestFlight es la build 4 de 2.3.1 (verificación del logo en Modo Nube, PR #1364). Desde ahí entraron los seis lotes del paso 0. Saca la lista real con `git log` desde el commit del PR #1364.
- Cards de 2.3.1: `tablero listar --proyecto Yala --version 2.3.1`. Cinco cards quedan a propósito para la rama siguiente (medición del CI y cuarentena del 8-dic, las tres pruebas inestables que se cierran el 17-dic, y quitar los merge drivers): no las pruebes ni las toques. Hallazgos: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`. No dupliques cards ni PR.

## Qué se pide
1. **Orden de las pruebas** (regla de Jürgen): primero todo lo que se pueda probar en **Yala Dev** (staging) y en simulador; después lo que necesite un solo dispositivo con **TestFlight en el iPhone 14 de QA**; al final lo de dos dispositivos. El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
2. **Recorrido profundo en Yala Dev y simulador.** La app entera, con datos realistas, en un iPhone chico y uno grande, en tema claro y oscuro:
   - Entrada y primeros pasos (cuenta nueva de staging, guías, Panel progresivo), Panel y Salud financiera, Registros (crear, editar, borrar, buscar, filtrar, importar), Presupuestos (asistente, chip de categorías, editor), Pagos planificados (widget, logo del catálogo y foto propia), Bandeja (incluida la que se abre desde la notificación), Flujo de caja (el mes que cuadra, la partida con su motivo en la fila, el saldo inicial, la línea libre, un fijo apagado), Estadísticas y Comparativa, Planificación, Compartido y grupos (solo con cuentas de staging), Ajustes, exportar, cerrar sesión (privada y con grupos, que ya no se congela ni espera sin tope), volver del fondo, cambiar de pestaña.
   - Idiomas: recorrido corto de las pantallas principales en es-419, en, pt-BR y ja (textos cortados, claves sin traducir, fechas y monedas).
   - Accesibilidad: texto más grande (al menos XXL), VoiceOver en los flujos de registrar y presupuestos, contraste en oscuro.
   - Ancho (iPad o ventana ancha) en Panel y Flujo de caja.
   - Fluidez: sin tirones visibles al cambiar de pestaña, abrir Flujo de caja o volver al Panel; si algo se traba, mídelo.
   Lo que una prueba automática en verde ya cubre no se repite a mano, pero sí se mira con los ojos una vez.
3. **Lo del iPhone 14 con TestFlight** (segundo bloque): lo que el simulador no reproduce (cuenta real de iCloud o de Google, widgets reales, push y notificación del banco, Apple Pay) y que esté en la build 4 instalada. Lo que entró después de la build 4 no está ahí: no lo pruebes en TestFlight; anótalo para la verificación posterior a la subida. **No actualices TestFlight en esta sesión.**
4. **Lo de dos dispositivos** (último bloque): con cuentas de staging, Compartido y grupos, el logo del catálogo y la foto propia entre dispositivos y la sincronización de iCloud. En la Max puedes usar dos simuladores (tienes permiso para el segundo); en la Mini, un simulador y el iPhone 14 en Yala Dev. Lo que no se pueda reproducir, solo anotado para Jürgen con un guion de 3 a 5 pasos.
5. **Cards «in qa» de 2.3.1** que puedas probar tú: pruébalas con evidencia, coméntalas y pásalas a done si funcionan. A Jürgen solo le dejas lo que exige una persona.
6. **Ante un fallo grave**: mídelo primero contra la versión publicada (2.3 del App Store) y contra la build 4 de 2.3.1 si se puede; anota si viene de antes o entra con 2.3.1 y con qué PR. No lo arregles aquí: pregunta con `preguntar-bot` si entra a 2.3.1 y sigue con lo demás.
7. **Cada hallazgo nuevo**: card propia en el backlog de 2.3.1 con cierre autónomo, gravedad y nota clara de **si frena la subida**. El `toca:` permite un solo ticket, `tickets/backlog/2026-12-07-barrido-qa-2-3-1-final.md`, con una sección por hallazgo (pasa a `tickets/done/` al cerrar).
8. Si un flujo determinista nuevo merece fijarse, una prueba de interfaz en `YalaUITests/BarridoQA231Final/`. Si no, la carpeta queda vacía y lo dices.
9. **Entrega**: artifact visual de Claude (no Markdown, PDF ni texto plano) con lo probado por área, hallazgos con captura, gravedad, si frenan la subida, cards creadas o pasadas a done y lo que queda para Jürgen. Deja el informe también en `docs/qa/barrido-2-3-1-final/`. En el cierre, una línea explícita: «La subida final puede seguir: sí/no, porque…». Si hay `BLOQUEANTE:` o un hallazgo grave sin resolver, la línea es «no».

## DATOS REALES SIN RASTRO (regla de Jürgen, obligatoria en el iPhone 14)
El TestFlight del iPhone 14 tiene la cuenta REAL de Google de Jürgen con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente: registros, cuentas, presupuestos, pagos, categorías, ajustes.
- Puedes crear datos de prueba solo si hace falta, siempre con el texto `PRUEBA-` al inicio; antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales el TestFlight.
- En Yala Dev nunca entres con la cuenta de Jürgen; usa las de prueba de staging (`test@yala-app.pe`). Ahí sí puedes vaciar y cerrar sesión. Si no tienes su contraseña, no la pidas ni la busques: sigue con el simulador.
- Si el iPhone 14 está ocupado (candado), sigue con otra cosa o con el simulador; no reintentes en bucle.

## Cómo trabajar
- La máquina la asigna el coordinador. En la Max, hasta dos simuladores; en la Mini, uno. Pipeline serial: build con `xcodebuild -jobs 2` sin simulador encendido, luego encender, probar y apagar. Borra tu DerivedData al arrancar y al cerrar; apaga y limpia los simuladores que uses.
- Pruebas de interfaz: solo las que toca el barrido, la suite completa una sola vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope total 45 min; ninguna espera de más de 3 min sin escribir avance. Antes de compilar mira la carga.
- Toma el turno de merge con `turno_merge.py`. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.
- Accesos que falten: `preguntar-bot`. No inventes credenciales.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. Nada de producción, App Store Connect, despliegues ni subir builds.

## Cómo se sabe que está bien
- Informe en `docs/qa/barrido-2-3-1-final/`, ticket y cards de cada hallazgo con si frena la subida, artifact visual enlazado y la línea «La subida final puede seguir: sí/no». Cero datos `PRUEBA-` en la cuenta real al cerrar.
- Un PR contra 2.3.1 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo o «Nada»).

## Paso 0 (resuelto por la sesión, 7-dic 17:20–18:15, Mini)

- **Código final.** A las 17:20, 3 PR seguían abiertos: el del aviso del banco (#1372, 3 h sin ninguna corrida de CI),
  el de Estadísticas/presupuestos/glosario (#1373) y el de pago planificado con cuenta (#1374), estos dos con el CI en
  marcha. Jürgen eligió la opción A: cerré y reabrí #1372 para disparar su CI y le volví a poner el auto-merge (merge
  normal). #1373 mergeó a las ~17:27. Para no barrer código viejo ni esperar, el barrido corre sobre un árbol local
  `origin/2.3.1` + las ramas de #1372, #1373 y #1374 mezcladas sin conflictos (worktree en la scratchpad, nada se
  empuja). Al cerrar se comprueba que `Yala/` de ese árbol coincide con lo que haya entrado en `origin/2.3.1`.
- **Máquina:** la Mini → un simulador a la vez; dos dispositivos = simulador + iPhone 14 en Yala Dev.
- **Tope de interfaz:** el del encargo (45 min), no los 30 genéricos del pie; la suite completa de interfaz no se corre
  en local (pasa de cualquier tope): la red de cada PR es su CI.
- **Conductor del recorrido:** temporal, en `YalaUITests/BarridoQA231Final/` del árbol local; no entra al repo salvo
  que fije un flujo determinista nuevo. Su fuente va al informe.
- **Tickets de `tickets/qa/`:** fuera del `toca:`; se clasifican en el informe, no se mueven.
- **iPhone 14 (TestFlight build 4, datos reales):** solo lectura. Sin datos `PRUEBA-` salvo que haga falta.
