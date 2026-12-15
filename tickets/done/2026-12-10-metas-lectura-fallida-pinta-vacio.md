---
id: 2026-12-10-metas-lectura-fallida-pinta-vacio
status: done
priority: low
area: planning
created: 2026-12-10
updated: 2026-12-14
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

## Resolución (2026-12-14, lote «Pantallas honestas», YAL-130)

`MetasServicio.Lectura` lleva `leyoMal`: una lectura de metas o cuentas que lanza lo dice, con la foto vacía. La lista
de Metas enseña «No pudimos cargar tus metas» con «Reintentar» (textos nuevos en los 16 idiomas) en vez de «Sin metas».
Seam `-uitest-metas-load-fails` y una costura `tablas:` en `leer` para las pruebas. Pruebas:
`YalaTests/PantallasHonestas1412/PantallasHonestasTests` (lectura que lanza frente a almacén vacío que se lee bien) y
`YalaUITests/PantallasHonestas1412/PantallasHonestasUITests#test_metas_conLaLecturaFallida_ensenaElError`. El detalle
de una meta y sus hojas siguen sin distinguirlo (fuera de este lote).
