---
id: flujo-de-caja-venta-en-cuotas-en-cuenta-que-no-suma
status: done
priority: low
area: "cash-flow, installment-sales"
created: 2026-12-23
updated: 2026-12-23
source: "revisor con checklist de dinero-1-devoluciones (YAL-729)"
---

# El Flujo de caja suma al cierre una venta en cuotas que se cobra en una cuenta que no suma

`VentasEnFlujo.ocurrencias` no mira la cuenta de la venta. Si se cobra en una cuenta archivada o excluida, sus cuotas por cobrar
suben el cierre del mes, y al cobrarlas el saldo no se mueve. «Al 30 tendrías» sí la deja fuera. Solo afecta a las ventas que
cuentan como ingreso: las de «Me están devolviendo» ya miran la cuenta desde el 23-dic-2026. Visto en el código.

## Hecho cuando

El cierre del mes y «Al 30 tendrías» dan la misma cifra con una venta en una cuenta que no suma.

## Cómo quedó (YAL-740, 23-dic-2026)

`VentasEnFlujo.ocurrencias` usa el filtro de cuentas de los demás pagos del plan, el mismo de «Al 30 tendrías». Prueba:
`MeEstanDevolviendoProyectadoTests.cuentaQueNoSuma`, con los dos modos de venta.
