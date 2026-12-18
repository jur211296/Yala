---
name: gate-apilado-sobre-un-pr-abierto
description: Rama apilada sobre un PR aún sin mergear, o lote de 2.3.1/2.4: el gate de interfaz y el revisor se calculan contra su base real (--base), no contra origin/2.3
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Gate apilado sobre un PR abierto"
---

Con mi rama encima de un PR todavía abierto (21-nov: la B1 en Bandeja y Grupos sobre el PR de la B1), `interfaz-de-lo-tocado.py` y `checklist-elegir.py` contra `origin/2.3` cuentan también el diff del otro PR: 230 clases fuera del techo, la mitad pruebas que ese PR ya había pasado. Con `--base <cabeza del PR de abajo>` salieron las 18 que pasan por lo mío.

**Why:** el techo de 30 min se llena con pruebas ajenas ya validadas y las tuyas quedan fuera; el revisor recibe un diff que no es el tuyo.

**How to apply:** al apilar, anota el commit base (la cabeza del PR de abajo) y pásalo como `--base` a los dos scripts; dilo en el informe del gate. El «antes» de las capturas se hace también sobre esa base (commit local temporal + `git checkout HEAD~1 -- Yala` y build), no sobre 2.3. Relacionado: [[no-editar-con-xcodebuild-test-compilando]].

**Lo mismo con un lote de `2.3.1` o `2.4`** (3-dic): los dos scripts siguen con `origin/2.3` por defecto, y 2.3.1 ya diverge de 2.3 en cientos de ficheros. Contra `origin/2.3` salieron 274 ficheros y 32 clases ajenas; con `--base origin/2.3.1`, 47 ficheros y 18 clases que pasan por lo mío, y el revisor bajó de 10 ítems a 2.

**Si el PR de abajo se mergea durante la sesión, ponte al día ANTES del gate** (17-dic, conciliador en tarjetas parte 2). Corrí el gate sobre la base vieja y cayó `SoloGastosDecididasUITests`, un rojo que 2.4 ya había arreglado en un commit que mi rama no tenía: 30 min de interfaz tirados y el gate entero repetido. Sin `stash` (el `drop` está denegado) ni commit (el hook pide sello): guarda el diff del fichero que se cruza con la base (`git diff HEAD -- f > p`), devuélvelo a HEAD con `git show HEAD:f > f`, `git merge --ff-only origin/<base>` y `git apply --3way p`. Entró limpio.
