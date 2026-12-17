---
name: lee-el-encargo-gemelo
description: "Si un lote va en dos partes en paralelo con un contrato fijo, lee también el encargo de la otra parte antes de construir: el contrato puede no darle lo que su lista pide"
metadata:
  type: feedback
  titulo: "Dos partes en paralelo: lee el encargo gemelo"
  indice: medir-y-entregar
---

Cuando un pedido se parte en dos encargos que corren a la vez con un contrato «fijo», se lee el encargo de la otra parte
(`~/Claude/flota/coordinador/cuerpos/`, buscando su card) antes de dar el contrato por completo.

**Why:** el 2026-12-17 (tarjeta del correo del banco, YAL-560 y YAL-561) el contrato decía «el aviso, con el mismo `yala`
de hoy», pero la parte de la app tenía que armar su ficha con la cuenta y la categoría sugeridas, que ese aviso no llevaba.
Solo se veía leyendo su lista. Sin eso, las dos partes cerraban en verde y la aprobación rápida salía sin sugerencia.

**How to apply:** lo que falte se añade de forma aditiva (una clave nueva que la otra parte pueda ignorar), se anota en
«Decidido sin consultar» y se avisa con un comentario en la card gemela, en el momento y no en el cierre.
