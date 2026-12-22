---
id: pruebas-apartadas-vencidas-2212
status: done
card: YAL-700
priority: medium
area: "qa, pruebas de interfaz, ci"
created: 2026-12-22
updated: 2026-12-22
source: "tickets/done/2026-11-25-ui-nocturna-intermitentes.md, tickets/done/2026-12-01-ui-en-rojo-nueve-tandas-2-3.md"
---

# Las siete pruebas apartadas que pasaron su plazo de 14 días

Las siete salen de `qa/cuarentena.json`, que queda vacía. Ninguna se borra: todas prueban algo que sigue en la app.

## Qué pasó con cada una

Nocturnas del 5 al 17-dic (imagen del runner con iOS 27.0) y tres vueltas en local el 22-dic (iOS 27.2).
Desde el 18-dic la nocturna no corre estas pruebas (`tickets/backlog/nocturna-de-interfaz-sin-pruebas-desde-el-18-dic.md`).

| Prueba | Nocturnas | Local | Qué se hizo |
|---|---|---|---|
| Pasar un gasto a un grupo | 11 de 11 verdes | 3 de 3 | Sale |
| Cancelar al pasarlo a un grupo | 11 de 11 verdes | 3 de 3 | Sale |
| Pago de la tarjeta en el flujo de caja | 12 de 12 verdes, dos al segundo intento (13 y 15-dic) | 3 de 3 | Arreglada, sale |
| Cambiar el límite solo este mes | 9 de 9 verdes desde el arreglo del 7-dic; antes, rojos el 5, el 6 y el 7 | 3 de 3 | Sale |
| Archivar una cuenta | 12 de 12 verdes | 3 de 3 | Sale |
| Abrir una cuenta desde Siri | 12 de 12 verdes | 3 de 3 | Sale |
| Aviso de ejemplo en inglés con textos grandes | 12 de 12 verdes | 3 de 3 | Sale |

La del pago de la tarjeta esperaba una nocturna de los días 19 a 31, cuando el pago cae en el mes siguiente. No la hubo,
pero las vueltas en local son del 22-dic, que es ese caso (pago el 2 de enero).

## El arreglo

**Causa.** Los dos rojos del pago de la tarjeta decían «El plan no se creó». La semilla de esa prueba elegía la categoría
del sueldo con la primera de ingreso de un diccionario, que cambia en cada arranque. A veces tocaba una de sistema, como
«Transferencia entre cuentas». «Crear mi plan» la descarta a propósito, se queda sin ingresos y pregunta «¿Cuánto recibes
al mes?» en vez de ofrecer el botón. La app hace lo correcto; fallaban los datos de prueba.

**Qué se cambió.** Las cuatro semillas que sorteaban igual (dos de tarjetas, la de quitar cuentas y la de Cuentas 2.4)
dejan fuera las de sistema, como ya hacían las de Grupos. Solo recorta lo que ya podía salir.

**Prueba.** `DevSeedStatementSubcategoryTests`: roja con la semilla de antes, verde con el arreglo.
