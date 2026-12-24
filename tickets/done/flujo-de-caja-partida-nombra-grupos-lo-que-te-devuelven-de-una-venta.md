---
id: flujo-de-caja-partida-nombra-grupos-lo-que-te-devuelven-de-una-venta
status: done
priority: low
area: "cash-flow"
created: 2026-12-23
updated: 2026-12-23
source: "encontrado en dinero-1-devoluciones (YAL-729)"
---

# El Flujo de caja llama «Parte de gastos de grupo que no es tuya» a lo que te devuelven de una venta

Las cuotas de una venta «Me están devolviendo» no son ingreso: mueven el saldo por la partida del mes. Esa partida las junta
con los grupos (`FlujoPartidaDeSaldo.Partida.grupos`) y su fila dice «Parte de gastos de grupo que no es tuya», también a quien
no usa grupos. Ya pasaba con la cuota cobrada; desde el 23-dic-2026 también con la que falta cobrar. Visto en el código.

## Hecho cuando

Lo que te devuelven de una venta tiene su propio nombre en la partida, en los 16 idiomas, cobrado o por cobrar.

## Cómo quedó (YAL-740, 23-dic-2026)

La partida tiene un motivo propio, `ventas`: «Lo que te devuelven de una venta», cobrado o por cobrar, en los 16 idiomas
(`LoteDinero3.strings`). Pruebas: `VentasEnElFlujoTests` y `MeEstanDevolviendoProyectadoTests`.
