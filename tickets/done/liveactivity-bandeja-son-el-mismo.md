---
id: liveactivity-bandeja-son-el-mismo
status: done
area: "live-activities, bandeja"
created: 2026-12-21
updated: 2026-12-21
card: YAL-635
source: "auditoría de Live Activities y notificaciones (YAL-625), hallazgo H6; resto de P2 (YAL-628, YAL-631)"
---

# Bandeja: «Es el mismo» cierra las Live Activities de los dos gastos

## Qué cambia para la persona

Cuando en la Bandeja dos pendientes salen juntos como posible mismo gasto (por ejemplo, el de Apple Pay y el del correo
del banco) y la persona toca «Es el mismo», se van las tarjetas de los dos de la pantalla bloqueada y de la isla. El
aviso de respaldo de la de Apple Pay se cancela, y el servidor del correo queda avisado de que el gasto ya se usó, así
que no manda su notificación a los 5 minutos. Si la unión falla, las tarjetas se quedan como estaban.

## Qué se tocó

- `Yala/App/Views/Inbox/InboxView.swift`: `joinSameExpense` lee las claves de los dos borradores
  (`InboxView.liveCardKeys(of:)`, con `ClaveBorrador.de(createdAt)`) **antes** de unir, porque el que llega se borra al
  unir, y tras unir con éxito llama a `LiveActivities24CierreBandeja.cerrar(deBorradores:aprobado: false)`. Si
  `joinPending` falla, sale antes y no cierra nada.
- `aprobado: false` porque unir no guarda el gasto: al servidor le llega `editado`, que basta para que no mande su aviso
  (igual que descartar en P2).
- Sin tocar: la unión en sí, «Son distintos», las uniones automáticas al llegar, `LiveActivities24Gestor.swift`, el
  servidor y la extensión de widgets.

## Pruebas

- `YalaTests/LiveActivityBandejaSonElMismo/`: las claves son las de los dos borradores; escaneo del cableado (claves
  leídas antes de `joinPending`, cierre después del `guard` de fallo y una sola vez, «Son distintos» no cierra nada).
- Device-QA (iPhone 14), sin bloquear el merge: con la tarjeta de Apple Pay de un gasto en pantalla y el mismo gasto
  llegado también por correo, tocar «Es el mismo» en la Bandeja y comprobar que la tarjeta se va y que no llega el aviso a
  los 5 minutos.
