---
id: consecutive-wipes-whole-convergence-ignores-the-second-division
status: done
priority: low
area: "groups, sync"
created: 2026-09-28
card: tablero-vaciar-los-datos-en-dos-dispositivos-seg-bvlb
source: "review adversarial de `a-wipe-on-a-device-without-the-groups-loses-their-rows-everywhere` (lente de sync, 2026-09-28); inferido leyendo código, NO reproducido"
updated: 2026-12-08
---

# Dos «Vaciar datos» seguidos en dos dispositivos con grupos reponen dos veces

## El síntoma, en lenguaje de usuario

Vacío mis datos en el iPhone y, antes de cerrarlo y volver a abrirlo, vacío también el iPad. Algún gasto de grupo puede salir
dos veces en mis cuentas.

## Lo medido (2026-09-28, leyendo código)

- El iPhone queda con su convergencia ENTERA pendiente (`wipePersonalDataKeepingGroups`).
- Procesa la señal del iPad en el orden normal y espera su reparto. Al resolverlo, una petición entera gana
  (`GroupsBridgeRestoreConvergenceStore.markPending(excluding:)` sale sin cambiar nada) y la espera se suelta.
- Los dos reponen todo; duplica si convergen antes de cruzarse por el espejo. Antes del reparto pasaba igual.

## Qué hay que decidir

Convertir la entera en «excluir el reparto nuevo» cuando la entera la pidió un vaciado ANTERIOR a la señal. No vale para la
entera de restaurar dentro de «Activar Yala completo», que no pide liquidaciones a propósito: hay que distinguir quién pidió.

## Relacionados

- [[a-wipe-on-a-device-without-the-groups-loses-their-rows-everywhere]]

## Medido en 2.1 (triage 2026-10-08)

- `GroupsBridgeRestoreConvergenceStore.markPending(excluding:)` (`GroupsBridgeRestoreConvergence.swift`) sigue saliendo con `guard !isWholePending(defaults) else { return }`: una petición entera anterior gana a la exclusión del reparto. Sin commits en ese fichero desde el 2026-09-28.
- Sigue inferido y sin reproducir; exige dos «Vaciar datos» en dos dispositivos antes de relanzar el primero.

Triage 2026-10-08: abierto · low → low · la petición entera sigue ganando al reparto en `markPending(excluding:)`; duplicado (no pérdida) en una secuencia rara de dos vaciados cruzados.

## Resuelto en el lote L22 (2026-12-08)

Medido antes de tocar: desde el 2026-11-06 la convergencia corre en la misma sesión al aterrizar en el Panel
(`AppBootstrapper.convergeGroupsBridgeInSession`), así que la entera del primer vaciado casi siempre se consume antes de que
llegue la segunda señal. La ventana que queda es la del almacén que todavía no está listo. Se cierra igual:

- **La entera que pidió un BORRADO cede ante el reparto de la señal que llega.** Al procesar la señal en el orden normal,
  `DataWipeService.yieldWholeConvergenceToIncomingDivision` la convierte en una petición con exclusión vacía: repone
  exactamente lo mismo (`convergeIfPending` solo mira los ids excluidos), pero ya no gana a `markPending(excluding:)`, y el
  reparto la sustituye al llegar. Si el reparto no llega nunca, sigue reponiendo todo: el cambio no pierde nada.
- **Quién pidió la entera**: lo distingue `GroupsWholeConvergenceOrigin`. Solo se apunta el restaurar de «Activar Yala
  completo» (`FullModeActivationView`, antes de su `markPending()`), y un borrado propio lo retira. Una marca vieja solo
  puede dejar la entera como estaba: falla hacia el comportamiento anterior, nunca convierte la de un restaurar.
- Pruebas con mutante: `YalaTests/LoteL22VaciarDatos/DosVaciadosSeguidosTests.swift` (cinco casos de la decisión, el
  cableado de la marca en la activación y el recorrido real del receptor contra un store en disco).

Residuales aceptados (los vio el revisor con checklist; ninguno es regresión, los dos dejan el duplicado de antes del lote):

- La marca del restaurar no la retiran los borrados de iCloud que piden su entera desde `ContentView` y
  `ShellDataAlertsModifier`, ni `clear` al terminar la convergencia: tras un restaurar ya convergido, la entera de uno de esos
  borrados no cede. Retirarla en `GroupsBridgeRestoreConvergenceStore.clear` lo cerraría (fuera del alcance del lote).
- `convergeIfPending` no espera al reparto: si el reparto del KV llega en un arranque posterior al de la señal, la petición
  con exclusión vacía converge entera antes de que el reparto la sustituya.
- Una entera de restaurar pedida por una build anterior a este lote (sin marca) que siga pendiente al
actualizar y reciba justo entonces la señal de otro vaciado se trataría como la de un borrado. Exige las tres cosas a la vez.
