---
id: 2026-11-29-estabilidad-pruebas-y-gate
status: done
priority: medium
area: "qa, infraestructura de pruebas"
created: 2026-11-29
updated: 2026-11-29
source: "cierres del 23 al 29-nov-2026; encolado por Jürgen el 29-nov a las 14:05 Lima"
---

# Pruebas que no se ensucian entre corridas

Cinco fallos de la infraestructura de pruebas, uno por commit. Ninguno cambia lo que ve el usuario. Medido en la Max,
simulador propio `iPhone 17 Pro` (iOS 27.2).

## 1 · «Comercios en común» dejaba «Aportar» apagado

`bootstrap()` siembra también bajo XCUITest y `-uitest-reset` borra `comercios-en-comun.json`. La llegada tarde de
`handleBecameActive` no se reprodujo (llegó a 0,5–1 s y antes de `uitest_ready` en tres lanzamientos). 3 de 3 corridas
seguidas en verde con el fichero viejo plantado; con la siembra de `handleBecameActive` quitada, también 3/3. Detalle en
`tickets/done/2026-11-29-comercios-en-comun-uitest-ensucia-el-simulador.md`.

## 2 · El gate recreaba vacíos los borrados sin indexar

El alcance sale de `git diff --name-only --diff-filter=d HEAD` más los sin trackear (`.claude/commands/gate.md`, tres
líneas). Probado en un repo de juguete: la forma vieja recreaba el borrado sin indexar; la nueva deja fuera el indexado
y el sin indexar, toca el renombrado (nombre nuevo), el modificado y el sin trackear, y con el alcance vacío no falla.

## 3 · Estado que pasaba de una corrida entera de `YalaTests` a la siguiente

**No eran claves que se quedan.** Cuatro corridas enteras con foto de `.standard` y del App Group: una corrida converge
a su propio residuo y la siguiente no cambia nada. Los cinco rojos del 27-nov se reprodujeron en la cuarta (los mismos
seis asertos: un `removeObject` en el App Group o en `.standard` que no surte efecto), y el log dio la causa:
`Couldn't write values … Path not accessible` desde la primera línea del proceso, y en el log del simulador
`cfprefsd … Too many open files`.

El conserje (`TestSimulatorJanitor.finishProcess`) vaciaba al salir los ~3.400 dominios de prueba con
`removePersistentDomain` + `CFPreferencesAppSynchronize`. Cada una deja al `cfprefsd` del simulador un descriptor abierto
sobre `Library/Preferences` que no suelta: medido con `lsof`, al terminar la corrida tenía 265 (247 sobre esa carpeta),
contra 18–128 durante las pruebas. Con el tope de descriptores agotado, ningún proceso puede escribir preferencias hasta
reiniciar el simulador. Experimento con 400 dominios: la API dejó 248 descriptores y 158 avisos; borrar solo el `.plist`,
7 y ninguno; y un dominio de nombre fijo retirado así se lee vacío en la corrida siguiente.

Arreglo: el barrido masivo (al salir, el manifiesto al arrancar y los `test.*` sueltos) retira el fichero con
`retireDefaultsDomainFile`; `removeDefaultsDomain` sigue con la API para quien necesite el dominio vacío dentro del
proceso. Verificado tras reiniciar: dos corridas enteras seguidas, 17.095 + 17.095 en verde, 0 avisos de escritura en el
dominio de la app y en el App Group, y `cfprefsd` en 18 y 17 descriptores al terminar. Pin:
`YalaTests/EstabilidadPruebasYGate/ConserjeBarridoPorFicheroTests`.

Los ficheros de los cinco casos (`AppLanguageSyncTests`, `ActivationRestoreDiscardTests`,
`RemoteWipeSharedSurfacesTests`, `SharedStateIsolationTests`) no se tocaron: no hacía falta.

## 4 · El centinela no reconocía una corrida envuelta en `timeout`

`sim-libre.sh --vigilar` sigue al PID y a todos sus descendientes: la corrida «ejecuta tests» si alguno es un
`xcodebuild … test`, y ninguno cuenta como intruso. Banco nuevo `qa/scripts/sim-libre-test.sh` (10 casos: sin `timeout`,
con `timeout`, con `timeout` e intruso, `timeout` sobre `sim-lock.sh`, y un hijo que no ejecuta tests). Contra el
centinela de antes: 6 rojos. `sim-lock-test.sh` sigue 37/37.

## 5 · El selector de moneda se tocaba antes de tiempo

`chooseNewTransactionCurrency` espera a que la cápsula esté quieta (`waitForSettledLayout`, tope 3 s) y se pueda tocar
(tope 2 s); si el tope vence toca igual, como antes. Misma firma. `AccountCardPickersUITests`, `FormClarity23UITests` y
`TransactionFormDecided02BUITests`: 18/18 en verde (la primera tanda murió sin casos por «AX loaded» tras `YalaTests`
entero; tras reiniciar, verde).

## Encontrado

- `test_dollarAccount_showsTheEquivalenceAndTheRate` tardó 506 s: desde que se toca el monto, la app no llega a reposo y
  XCUITest espera 60 s en cada paso. Pasa, pero cuesta minutos; no es de este cambio.
- `EcoDeGruposTests.echoOfAnOwnExpense_isApplied_butNeitherNotifiesNorBridgesAgain` cayó una vez en cuatro corridas
  enteras (`bumps.count == 0`, `!pendingBridge().contains(expense.id)`), y pasó en las otras tres.
- Indicio, una sola muestra: con el arreglo del punto 3, una clase de interfaz arrancó sin «AX loaded» justo después de
  `YalaTests` entero y sin reiniciar. Antes del arreglo, la misma secuencia murió sin casos. Si se repite, el reinicio
  previo a la interfaz del gate podría sobrar.
