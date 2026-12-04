---
id: 2026-11-29-comercios-en-comun-uitest-ensucia-el-simulador
status: done
priority: medium
area: "qa, comercios-en-comun"
created: 2026-11-29
updated: 2026-11-29
source: "gate del arreglo del conflicto del PR 1225 (correo del banco gratis), 29-nov-2026"
---

# La prueba de «Comercios en común» sale roja en local y deja el simulador con «Aportar» apagado

## Qué se vio (medido el 29-nov-2026, Mini, iPhone 17 Pro, iOS 27.2)

`YalaUITests/ComerciosEnComun/ComerciosEnComunUITests` corrió en el gate porque su pantalla anfitriona arranca el
cliente del correo del banco. No tiene relación con ese cambio.

- Corrida 1 (15 clases, sin nadie más en el simulador según `sim-libre.sh --vigilar`):
  `test_conLaListaComun_…` rojo en la línea 50: «La lista común tenía que proponer la categoría del restaurante».
- Corrida 2 (solo esa clase, `test-without-building`): ese mismo caso rojo y además
  `test_perfil_tieneLaFila_yAportarVieneEncendido` rojo en la línea 86: el interruptor «Aportar» valía `0`.
- En el contenedor de la app quedó `Library/Application Support/comercios-en-comun.json` con
  `{"lista":{},"aporta":false,…}`, escrito a las 12:14, durante la corrida 1.
- En la nocturna manual de `2.3` del 29-nov a las 02:28 UTC los tres casos pasaron.

## Lo que se infiere (sin aislar)

La siembra de la prueba (`ComerciosEnComun.prepararParaUITest`, que además apaga la escritura a disco) corre solo en
`AppBootstrapper.handleBecameActive`, al pasar la escena a `.active`. Si ese paso llega tarde o no llega:

1. la lista común está vacía y el primer caso no ve la categoría propuesta;
2. `persiste` sigue en `true`, así que el último gesto del caso de Perfil («Se apaga desde aquí») **guarda en disco**
   `aporta = false`, y `-uitest-reset` no borra ese fichero. La corrida siguiente en ese simulador hereda el
   interruptor apagado, sea de la sesión que sea.

## Qué haría falta

- Sembrar también en `bootstrap()` cuando `UITestHooks.isActive`, o que `-uitest-reset` borre el fichero.
- Medir antes por qué `handleBecameActive` no llegó a tiempo en esas corridas.

Mientras tanto, si sale rojo: `xcrun simctl uninstall <udid> com.jurgenschmidt.yala.dev` (con `sim-lock.sh`) limpia el
estado heredado. Se hizo al acabar ese gate.

## Cierre (29-nov-2026, sesión «Estabilidad de pruebas y gate»)

**Medido primero, en la Max** (simulador propio, en reposo, con trazas temporales en `handleScenePhase`,
`bootstrap()` y `handleBecameActive`): en los tres lanzamientos de la clase, `handleBecameActive` llegó entre 0,5 y 1 s
después de empezar `bootstrap()` y antes de `uitest_ready`. La llegada tarde de la Mini **no se reprodujo**; su causa
queda sin aislar.

**Arreglo, que no depende de esa causa:**

- `bootstrap()` siembra «Comercios en común» bajo XCUITest antes de su primer paso, así que la siembra (y el disco
  apagado) llega siempre antes de `uitest_ready`. La de `handleBecameActive` se queda.
- `-uitest-reset` borra `comercios-en-comun.json` (`ComerciosEnComun.borrarEstadoParaUITest()`).

**Verificado:**

- `ComerciosEnComunUITests` 3 de 3 corridas seguidas (9/9 casos), con `{"aporta":false}` plantado en el contenedor
  antes de la segunda: el reset lo borró y «Aportar» salió encendido.
- Con la siembra de `handleBecameActive` quitada a propósito (mutante), la clase siguió 3/3: la de `bootstrap()` basta.
- `YalaTests/EstabilidadPruebasYGate/ComerciosEnComunSiembraDePruebaTests` (5 casos): cableado de las dos siembras y
  del borrado, el borrado borra, y tras la siembra apagar «Aportar» no escribe a disco (con control sin sembrar).
