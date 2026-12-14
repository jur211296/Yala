---
id: reverse-mount-can-reimport-a-late-leader-identity
status: done
priority: low
area: "modo-nube, vuelta a iCloud"
created: 2026-09-24
updated: 2026-12-14
source: "ticket `displaced-leader-late-identity-export-can-rekey-the-relief-corpus` (2026-09-24), residual del Paso 0"
---

# Volver a iCloud puede traer de la nube congelada la identidad del líder desplazado

## El problema, en lenguaje de usuario

Activaste la nube con un teléfono mientras otro estaba sin red; el otro volvió y mandó a iCloud sus datos viejos. Meses
después vuelves a iCloud: algunos movimientos podrían aparecer dos veces.

## Lo medido y lo inferido (2026-09-24)

- **Medido**: tras el remonte del cutover el relevo restaura sus identidades con el espejo ya apagado
  (`restoreRelayIdentities` en el reconcile de `done`), así que la copia congelada de CloudKit puede conservar la
  identidad del líder para esas filas.
- **Inferido**: al volver, el espejo re-importa ese valor sobre la fila y el pull de la verificación de la vuelta trae la
  copia del backend con la otra identidad: born-remote, exportado después a iCloud. La vuelta no restaura
  (`verify(underMigrationLease: false)`) a propósito: allí el espejo es la fuente.
- **Sin medir**: qué gana CloudKit, y si `healDuplicates` de la vuelta lo cura para estas tablas.

## Criterios de aceptación

- [ ] Medido si pasa y, si pasa, que la vuelta no duplique.

## Medido en 2.1 (triage 2026-10-08)

- `MigrationRunner` sigue llamando a `executor.verify(underMigrationLease: false)` en la vuelta, sin restaurar identidades.
- `.claude/rules/swiftdata-cloudkit.md` y `tickets/done/displaced-leader-late-identity-export-can-rekey-the-relief-corpus.md` lo siguen citando como residual abierto; los PR #243, #245 y #246 cerraron las ventanas hermanas (relevo, cutover, adopt), no la de la vuelta.

Triage 2026-10-08: abierto · low → low · inferido y sin medir; exige un líder desplazado que exportó tarde y, meses después, volver a iCloud.

## Cerrado en el lote L21 (2026-12-14) · card YAL-18

**Medido: en una vuelta directa no duplica; tras una salida sí podía, y queda arreglado.**

- `VueltaAICloudCasosMedidosTests.verificacion_antesDelMontaje` y `trasElMontaje_nadaVuelveAlPull`: el pull de la
  verificación va ANTES del montaje del espejo y ninguna fase posterior vuelve a drenar ni verificar. Lo que el espejo
  re-importe en una vuelta que termina no choca con ninguna copia de la nube.
- El duplicado sí existía por la salida: la fila re-identificada por el espejo se quedaba con la identidad del líder y el
  re-pull creaba al lado la de la nube. Lo cierra el arreglo del caso hermano (`reverse-cancel-pushes-what-the-mirror-imported-during-the-wait`):
  la fila re-identificada sale del store y el re-pull la devuelve una vez
  (`SalidaDeLaVueltaSinRestosTests.conVentana_elRePullNoDuplicaLaFilaReidentificada`).
- Sin medir: qué gana CloudKit entre dos dispositivos (necesita dos teléfonos). El arreglo no depende de eso.
