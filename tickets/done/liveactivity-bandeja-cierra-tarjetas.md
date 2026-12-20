---
id: liveactivity-bandeja-cierra-tarjetas
status: done
area: "live-activities, bandeja"
created: 2026-12-20
updated: 2026-12-20
card: YAL-631
source: "auditoría de Live Activities y notificaciones (YAL-625), hallazgos H5 y H6; pieza P2 de YAL-628"
---

# Bandeja: aprobar o descartar un gasto cierra sus Live Activities

## Qué cambia para la persona

Al aprobar, descartar o borrar un gasto en la Bandeja —uno a uno, como transferencia o en lote—, la tarjeta de ese
gasto se va de la pantalla bloqueada y de la isla: la de Apple Pay y la del correo del banco. El aviso de respaldo de
la de Apple Pay se cancela, y el servidor del correo queda avisado de que el gasto ya se usó, así que no manda su
notificación a los 5 minutos. Un gasto que sigue pendiente (también uno que se guarda editado, o que un lote deja en
la Bandeja por posible duplicado) conserva su tarjeta.

## Qué se tocó

- `Yala/Services/DraftService.swift`: `closeLiveCards` en `approveDraft`, `approveDraftAsTransfer`, `rejectDraft` y
  `deleteDraft`; y en `bulkApproveOutcome`, `bulkReject` y `bulkDelete`, solo para los que ya no están pendientes tras
  guardar (las claves se leen antes de aprobar o borrar). `saveDraft` no cierra nada.
- `Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift`: dos tipos nuevos al final, sin tocar lo que había.
  `LiveActivities24CierreBandejaLogica` (pura: qué tarjeta es de qué borrador, por `VinculosDeAvisos` para Apple Pay y
  `AvisoBancoPush.Localizador` para el correo) y `LiveActivities24CierreBandeja.cerrar(deBorradores:aprobado:)`.
- Al servidor: `POST /mail/liveactivity/usada` con `resultado` `guardado` (aprobar) o `editado` (descartar o borrar):
  el servidor solo acepta esos dos y no se cambió. Se avisa si la tarjeta sigue en la lista de iOS o el borrador llegó
  hace menos de 10 min.

## «Son el mismo»: no cubierto aquí

El camino es `InboxView.joinSameExpense` → `InboxArrivalJoin.joinPending`, que **no pasa por `DraftService`** ni por
ningún archivo de esta pieza. Un barrido al volver a primer plano desde el gestor lo cubriría a medias (la tarjeta
seguiría hasta la vuelta) y cerraría también las tarjetas de las uniones automáticas al llegar, que esta pieza no
debe tocar. Queda pendiente una línea en `InboxView.joinSameExpense`, tras unir con éxito:

    LiveActivities24CierreBandeja.cerrar(deBorradores: [clave del que llega, clave del que se queda], aprobado: false)

(las dos claves con `ClaveBorrador.de(createdAt)`, leídas antes de unir: el que llega se borra).

## Pruebas

- `YalaTests/LiveActivityBandejaCierre/`: lógica pura (qué tarjetas se cierran, ajenas no, minúsculas, servidor) y
  escaneo del cableado de `DraftService` (cada camino cierra; los lotes leen las claves antes de guardar; guardar
  editado no cierra).
- Device-QA (iPhone 14): con una tarjeta de Apple Pay o del correo en pantalla, aprobar o descartar ese gasto en la
  Bandeja y comprobar que la tarjeta se va y que no llega el aviso a los 5 minutos; con otro gasto pendiente, su
  tarjeta se queda.
