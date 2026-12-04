Yala
# Arreglar los scripts del CI: base de 2.3.1, bancos que mueren en el bash de macOS y la prueba del conector (lote D de hallazgos)
---
toca: qa/scripts/, qa/check-test-isolation.sh, mcp/test/, qa/ci-unit-tiempos.json, qa/ci-ui-tiempos.json, tickets/done/2026-12-03-hallazgos-lote-d-scripts-ci.md, tickets/backlog/2026-12-03-hallazgos-lote-d-scripts-ci.md
esfuerzo: medium
cierre: cierra-sola
---

## Contexto
Hallazgos aprobados por Jürgen el 3-dic para 2.3.1, todos de los scripts del CI y del gate:
1. (h-4fc6cd29bf) Los scripts del gate que eligen interfaz y revisor (`interfaz-de-lo-tocado.py`, `checklist-elegir.py` y los que comparan base) comparan contra `2.3` por defecto; en un lote de 2.3.1 cuentan commits ajenos (16 en el caso visto). Deben detectar la base real de la rama (la rama del PR / `origin/2.3.1`) y no asumir `2.3`, con prueba.
2. (h-86740ff56b) Varios bancos del CI escriben «$VAR» pegado a «»» y en el bash de macOS mueren con «unbound variable»; solo se arregló `ci-unit-tandas-test.sh`. Revisa todos los de `qa/scripts/` (y sus `*-test.sh`) con `bash -n`, `set -u` y la versión de bash de macOS, y arregla los que fallen; añade una comprobación automática que lo cace (puede ser un banco que recorra todos los scripts).
3. (h-342c9dce39, h-1d31804425) La prueba completa (e2e) del conector MCP espera 6 herramientas y staging ya ofrece 7 (apunta un gasto). Actualiza la prueba; si la lista de herramientas está duplicada en docs o manifiestos, que quede una sola fuente.

## Qué se pide
Confirma cada uno, arregla y deja pruebas. Este lote NO cambia la app ni su comportamiento: solo scripts, bancos y pruebas del CI. No pares ni cambies el CI en curso de otras sesiones; comprueba cada script contra la tanda actual sin alterar los resultados de las corridas vivas. Nota: la sesión «ci-rojo-2-3-1» puede estar tocando `qa/scripts/`; si choca, rebasea sobre su rama antes de editar.

## Cómo trabajar (común)
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`. El PR 1267 (onboarding viejo) no es parte de esto.
- Antes de tocar nada, confirma CADA hallazgo contra el código actual de `2.3.1` (algunos son de hace dos semanas y pueden estar resueltos por otra sesión: revisa commits, PR mergeados y cards done). Los que ya no pasen, no los toques: anótalos en el cierre como «ya resuelto» con la evidencia. Los hallazgos están en la bandeja: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos` (los ids van entre paréntesis).
- Cada punto que sí pase: ticket con su card (enlázala o créala con `tablero`; todo ticket nuevo lleva card), arreglo mínimo, y una prueba que fije el comportamiento. Lote de 4 a 6 arreglos en UN PR y UN cierre. Si un punto resulta grande o pide una decisión de producto o diseño, déjalo fuera con su card y dilo en el cierre; no lo adivines.
- Si un arreglo toca dinero, nube, migraciones, fechas o formularios, pasa por el revisor con checklist como en los demás encargos.
- Cualquier cambio visible: `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia del lote y lístalas en el cierre.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear/empujar al final.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la lista de hallazgos con su resultado (arreglado / ya resuelto / fuera con card) y el informe como Página.

## Paso 0 — decisiones (resueltas por la sesión, modo semi)

1. **Base de trabajo.** El worktree nació en `main`/`2.3`; se movió a `origin/2.3.1` con `reset --keep` antes de tocar nada.
2. **Hallazgo 1 (base `2.3` por defecto).** Confirmado: `checklist-elegir.py` (`--base` y `--reglas`) e `interfaz-de-lo-tocado.py` (`--base`) tienen `origin/2.3` fijo, y `/gate` saca el selector de `origin/2.3`. Arreglo: un solo detector `qa/scripts/base-de-la-rama.sh` (la rama de versión de `origin` más cercana a HEAD: menos commits propios y, a igualdad, menos commits ajenos; `BASE_RAMA` o `GITHUB_BASE_REF` mandan si están). Los dos scripts lo usan cuando no se les pasa `--base`; `/gate` lo usa para saber de qué rama leer el selector y las reglas. Tocar `.claude/commands/gate.md` sale del `toca:`, pero sin eso el arreglo no llega al gate: se asume y se anota.
3. **Hallazgo 2 (bash 3.2).** Reproducido: `/bin/bash` 3.2.57 + `LANG=en_US.UTF-8` muere en `"«$X»"`. Nueve scripts de `qa/scripts/` lo tenían; se cambian a `${X}`. Comprobación automática: `qa/scripts/bash-variable-pegada.sh` (todo el repo menos `marketing/`, más `bash -n`) con su banco, como paso de `coverage-index` (otra línea fuera del `toca:`: `.github/workflows/qa.yml`).
4. **Hallazgo 3 (conector, 6 → 7 herramientas).** Se confirma contra `mcp/test/` y se deja una sola fuente de la lista si está duplicada.
5. **Fuera:** `marketing/remotion/scripts/grabar-demo-sim.sh` tiene el mismo patrón, pero es de Lola: va a «Encontrado». `scripts/memoria_al_pr.py` compara contra `origin/HEAD` (=2.3): mismo patrón, fuera del `toca:`, va a «Encontrado».
6. **Sin cambio visible**: no hay capturas. Sin pruebas de interfaz: el presupuesto no aplica.
