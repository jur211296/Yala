---
id: 2026-12-03-hallazgos-lote-d-scripts-ci
status: done
priority: medium
area: ci
created: 2026-12-03
updated: 2026-12-03
source: hallazgos de cierres aprobados por Jürgen el 3-dic para 2.3.1 (h-4fc6cd29bf, h-86740ff56b, h-342c9dce39, h-1d31804425)
card: tablero-hallazgos-de-cierres-lote-d-scripts-del-5iet
---

# Hallazgos de cierres, lote D: scripts del CI

Lote de 2.3.1. No cambia la app: solo scripts del gate y del CI, sus bancos y las pruebas del conector.

## 1. El gate comparaba siempre contra `2.3` (h-4fc6cd29bf) — arreglado

**Qué pasaba.** `checklist-elegir.py` (`--base` y `--reglas`) e `interfaz-de-lo-tocado.py` (`--base`)
tenían `origin/2.3` fijo, y `/gate` sacaba el selector y las reglas de `origin/2.3`. Desde el 2-dic hay
tres ramas de integración; en un lote de 2.3.1 el diff contaba como propios los commits de 2.3.1 que 2.3
no tiene (16 en el caso visto; medido hoy: `2.3` tiene 38 commits que `2.3.1` no). Con eso elegían
interfaz y revisor por cambios ajenos y juzgaban con las reglas de otra rama.

**Arreglo.** `qa/scripts/base-de-la-rama.sh`, una sola fuente: `BASE_RAMA`, luego `GITHUB_BASE_REF`, luego
la rama de versión de `origin` más cercana a HEAD (menos commits propios; a igualdad, menos ajenos). Los
dos selectores lo usan cuando no se les pasa `--base`; `checklist-elegir.py` lee además las reglas de esa
base. `/gate` (paso 4 bis) saca el selector de la base y le pasa `--base` y `--reglas`.

**Prueba.** `qa/scripts/base-de-la-rama-test.sh` (12 casos, en `coverage-index`): un `origin` de mentira
con 2.3, 2.3.1 y 2.4 como hoy. Con el código anterior, los dos selectores ven 4 ficheros contra
`origin/2.3`; con el arreglo, 1 contra `origin/2.3.1`.

## 2. Bancos que morían en el bash de macOS (h-86740ff56b) — arreglado

**Qué pasaba.** `/bin/bash` 3.2 con locale UTF-8 lee el primer byte de «»» como parte del nombre: `"«$X»"`
pide `X\xC2` y con `set -u` muere con «unbound variable». Reproducido hoy (muere en `en_US.UTF-8`, pasa
en `C`). Nueve scripts de `qa/scripts/` lo tenían, casi todos en el mensaje de un rojo: solo morían
cuando tenían un fallo que contar.

**Arreglo.** `${X}` en los nueve. Comprobación automática: `qa/scripts/bash-variable-pegada.sh` barre
los 152 scripts de shell del repo (menos `marketing/`), les pasa `bash -n` y caza la variable pegada a un
carácter no ASCII. Su banco, `bash-variable-pegada-test.sh`, va en `coverage-index` (y por tanto en el
gate); en un Mac con bash 3.2 además demuestra que el fallo existe.

## 3. La prueba de OAuth del conector esperaba seis herramientas (h-342c9dce39, h-1d31804425) — arreglado

**Qué pasaba.** `mcp/test/e2e/oauth.e2e.test.ts` exigía `toHaveLength(6)`; staging ofrece hoy 8 (las seis de
lectura más `ver_bandeja` y `apuntar_movimiento`). Medido contra staging: falla con «got 8». Los
unitarios tenían la lista escrita a mano (`app.test.ts`) y el número 8 (`writeTool.test.ts`).

**Arreglo.** `mcp/test/toolNames.ts` saca la lista del código (`TOOLS`, `WRITE_TOOL_NAME`,
`INBOX_TOOL_NAME`) con la regla de `buildServer`: lectura, o lectura más las dos de la Bandeja. Las tres
pruebas la usan. El README del plugin dejaba fuera `ver_bandeja`: corregido y apunta a esa fuente.

**Prueba.** Unitarios del conector 357/357 y typecheck; el e2e de OAuth contra staging, 12/12.
