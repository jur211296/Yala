---
id: 2026-12-07-reusar-gasto-de-grupo-uitest-rojo-en-2-3-1
status: backlog
area: "scheduled-payments, groups"
created: 2026-12-07
updated: 2026-12-07
source: "Gate del encargo «pago planificado: cuenta en el asistente y Bandeja al instante» (Frank, 7-dic-2026)"
---

# «Reusar» un gasto de grupo: la prueba de interfaz cae al abrir el pago creado (rojo en 2.3.1 limpio)

`ReusarRegistroGruposUITests.test_gastoDeGrupo_seOfrece_yCreaUnPagoCompartidoDeEseGrupo` cae en la línea 103 («El
pago guardado no es compartido»). **Medido el 2026-12-07 en `origin/2.3.1` limpio (`5319d8378`)**, a solas (centinela
limpio), en el simulador iPhone 17 Pro con iOS 27.2: 1 de 1 rojo. En la rama del encargo cayó igual 3 de 3, una de
ellas con el paso a la Bandeja apagado, así que no lo trae ese cambio.

## Qué se ve

Se crea el pago compartido «Luz Del Sur» y la lista lo enseña en el mes siguiente («4 ene», «En 28 días», -S/ 60.00).
El toque sobre su fila no abre el detalle: en el árbol del fallo la app sigue en la lista de Pagos planificados
(«Próximo mes») y no hay `pencil` ni `scheduled_group_row`. La prueba hermana (`…QueYaNoSePuedeUsar…`) pasa.

## Plan

1. Mirar el vídeo del `.xcresult` del fallo: ¿el toque llega a la fila, abre algo y vuelve, o no llega?
2. Probarlo a mano en el simulador con la misma semilla: crear el pago desde «Reusar» › gasto de grupo, ir al mes
   siguiente y tocar la fila. Si a mano tampoco abre, es un bug de producto (fila de un pago compartido en «Próximo
   mes»); si abre, es la prueba (toque durante el cambio de mes: esperar `waitForSettledLayout` de la fila).
3. Según lo que salga, arreglar la fila o la prueba, con mutante. Si no se arregla en el día, a `qa/cuarentena.json`
   con dueño y fecha.
