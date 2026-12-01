# Pasar la cuarentena de pruebas inestables de observar a bloquear en 2.3 y medir lo que dejaron dos semanas de verificación
---
toca: qa/cuarentena.json,qa/scripts/ci-reintentar-rojos.sh,qa/scripts/ci-reintentar-rojos-test.sh,qa/scripts/cuarentena-test.sh,.claude/rules/ci-qa.md,docs/verificacion/medicion-2026-12-01/,tickets/backlog/2026-12-01-promover-cuarentena-a-bloquear.md,tickets/done/2026-12-01-promover-cuarentena-a-bloquear.md
esfuerzo: medium
cierre: cierra-sola
---

Tarea corta de un solo lote (un PR, un cierre). Card del tablero: «Promover la cuarentena de pruebas inestables a bloquear y medir el modo observar de verificación» (créala o enlázala en el ticket; al cerrar pasa a done con evidencia).

## Contexto
El 17-nov Jürgen aprobó todo lo recomendado en la propuesta de verificación (`docs/verificacion/README.md` en `origin/2.3`, decisión registrada). Dos piezas quedaron en modo observar dos semanas, con promoción prevista para hoy, 1-dic:

1. **Cuarentena de pruebas inestables** (PR #1027, mergeado): `qa/cuarentena.json` con `_meta.modo = "observar"` y `bloquearDesde: 2026-12-01`. Hoy un rescate de unit fuera de la lista solo se anota; en `bloquear` pone el paso en rojo. `ci-qa.md` dice que esta sesión decide también si una lista ilegible debe bloquear (hoy cuenta como vacía y en observar).
2. **Interfaz de lo tocado** (PR #1028, mergeado): por decisión de Jürgen del 17-nov **no hay job de interfaz en el CI del PR** (runner macOS sin presupuesto; se midió ~59 min por PR y se retiró). El script solo corre en el `/gate` local y `ci-qa.md` dice que no se vuelve a proponer un job de interfaz. Por eso **no hay check de interfaz que añadir al ruleset de 2.3**: no lo crees ni toques el ruleset por esa vía.

Además, la línea `Verificado:` en cada commit (P3, PR #1027) y `Origen:` en los PR de arreglo (P5, revisión mensual de escapes) llevan dos semanas y hay que medir si se usan.

## Qué se pide
Antes de empezar: `fetch` y parte de `origin/2.3`.

1. **Medir el modo observar (del 17-nov a hoy, en 2.3 y en los PR a 2.3)**, con `gh run list`/logs del workflow QA y las anotaciones de `ci-reintentar-rojos.sh`:
   - rescates de unit fuera de la lista: cuántos, en cuántas corridas y PR, qué pruebas y familias; cuántos PR habrían quedado en rojo si ya estuviera en `bloquear`;
   - rescates dentro de la lista y entradas vencidas (los casos de divisas entraron el 17-nov y vencen hoy; su arreglo es el PR #1026, ya mergeado);
   - minutos de runner macOS por PR a 2.3 (mediana y total por día) con los jobs que corren hoy, para tener la cifra;
   - rojos que habría detectado la interfaz de lo tocado: solo lo que se pueda leer sin correr nada (informes del `/gate` en cuerpos de PR o cierres, o rojos de la nocturna que el script habría elegido). Si no hay dato, dilo y no lo inventes.
2. **Medir la convención de verificación** en 2.3 desde el 17-nov: cuántos commits sin merge tienen la línea `Verificado:` (y cuántos dicen «ninguno»), cuántos PR de arreglo tienen `Origen:`, y si ya hubo una revisión de escapes y si usó esas líneas. Cifras exactas y el comando con que salen.
3. **Promover la cuarentena**: si la medición no muestra un problema serio, cambia `_meta.modo` a `bloquear` en `qa/cuarentena.json`, saca o renueva con su porqué las entradas vencidas, decide si una lista ilegible bloquea (recomendado: sí, con error claro, para que nadie la rompa y desactive la cuarentena sin querer) y ajusta `ci-qa.md` y los bancos (`cuarentena-test.sh`, `ci-reintentar-rojos-test.sh`) a lo que quede.
   **Problema serio = no promover**: si en bloquear más del 5 % de los PR de estas dos semanas habría quedado en rojo por rescates fuera de lista, si hay una familia de rescates sin arreglo ni dueño, o si ves falsos rojos. En ese caso no cambies el modo: deja la medición, tu recomendación y las opciones en «Necesita de ti» para Jürgen, y el resto del PR (medición, limpieza de vencidas) sí entra.
4. Deja la medición en `docs/verificacion/medicion-2026-12-01/` y como **artifact visual de Claude** (tablas cortas, fácil de decidir), enlazado en el cierre.

El cierre tiene que traer, en una sección «Cifras de verificación», estas cuatro líneas tal cual con su número: commits con `Verificado:` (de N), PR de arreglo con `Origen:` (de N), revisión de escapes (sí/no y si las usó), rescates fuera de lista (N en M corridas).

## Qué NO hay que tocar
- El ruleset de 2.3 y `qa.yml` para añadir un job o check de interfaz (descartado por Jürgen el 17-nov).
- El código de la app (`Yala/`), `YalaTests/` y `YalaUITests/`: no hay que compilar ni abrir simulador. No hace falta build iOS; si por algún motivo lo necesitas, puedes usar un segundo simulador en la Max o el iPhone 14 conectado por DeviceMCP.
- El modo observar del revisor con checklist (P4): no es de esta sesión.
- Commits y PR sin firma de IA (el hook la rechaza).

## Cómo se sabe que está bien
PR a 2.3 con `qa/cuarentena.json` en `bloquear` (o sin cambiar el modo y la decisión pedida a Jürgen, con las cifras), bancos en verde, `ci-qa.md` al día, ticket en done, la card en done, y el cierre con la sección «Cifras de verificación» y el enlace al artifact. Termina con /cerrar-total si el trabajo quedó completo.

## Paso 0 — decisiones (resueltas por la sesión, modo semi)

1. **¿Se promueve la cuarentena?** No. Medido: 24 de 192 PR con unit (12,5 %) tuvieron un rescate fuera de lista (tope del encargo: 5 %), y `PanelVueltaSinRecalcularTests` cae a diario sin ticket ni dueño. El modo queda en `observar`; la decisión, con opciones, va a «Necesita de ti».
2. **Entradas vencidas.** Salen las 7 de divisas: su arreglo mergeó el 17-nov y no hubo ningún rescate después. Las 2 de UI (entrada 25-nov) se quedan.
3. **¿Lista ilegible bloquea?** Se decide junto con la promoción, no ahora: con el modo en observar, poner rojo por un fichero ilegible (que también sale de un `git fetch` caído) adelantaría un bloqueo que Jürgen aún no aprobó. Va como opción en la decisión.
4. **`bloquearDesde`** se deja en 2026-12-01: cambiarlo es parte de la decisión de Jürgen.
5. **Bancos.** No dependen de las entradas: no se tocan salvo que algo cambie.
6. **Denominador del 5 %.** PR a 2.3 creados del 17-nov al 1-dic que corrieron unit (192); se da también sobre los 250.
