---
id: 2026-12-10-metas-lectura-fallida-pinta-vacio
status: backlog
priority: low
area: planning
created: 2026-12-10
updated: 2026-12-10
source: Revisor con checklist del lote P06 (Metas 2.4), ronda 1, fuera de checklist. Card tablero-metas-si-no-se-pueden-leer-la-pantalla-d-cmds
---
# Metas: si no se pueden leer, la pantalla dice «sin metas»

## Qué pasa
`MetasServicio.leer` (`Yala/App/Logic/Metas24/MetasServicio.swift`, el `catch` del fetch de metas y cuentas) devuelve una
foto vacía cuando la lectura falla. La pantalla de Metas pinta entonces su estado vacío («Aún no tienes metas»), y el
Flujo de caja no pinta «Para metas». Quien tiene metas cree que se borraron.

## Por qué no entró en el lote
No pierde datos: no se escribe nada con esa lectura. El revisor lo aceptó como pendiente. Una lectura fallida del store
local es rara (disco lleno, store dañado).

## Qué haría falta
Que `Lectura` distinga «no pude leer» de «no hay nada» (la regla «lectura fallida no es vacío» de
`swiftdata-cloudkit.md`), y que la pantalla enseñe un aviso con «Reintentar» en vez del estado vacío. Prueba: el seam de
lectura que lanza y control sin él.
