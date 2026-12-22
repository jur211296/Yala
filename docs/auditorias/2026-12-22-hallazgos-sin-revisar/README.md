# Hallazgos de cierres sin revisar, 6 al 22 de diciembre de 2026

Card YAL-702. De 811 hallazgos sin estado, 562 estaban resueltos, 97 repetidos y **152 siguen vigentes**. El encargo contaba
779; los 32 que entraron después también están clasificados.

`clasificacion.csv` lleva una fila por hallazgo: id, fecha, grupo, motivo, de cuál es repetido, lote, versión sugerida y cómo se
comprobó. El texto original de cada uno está en la bandeja de Frank en la Max, con el mismo id.

- **resuelto**: arreglado, ya en la 2.4, con card o ticket, o nota sin trabajo pendiente.
- **repetido**: dice lo mismo que otro; `repetido_de` apunta al principal.
- **vigente**: el motivo es el problema dicho en corto. «Visto en el código» se comprobó el 22-dic; «anotado por la sesión, sin
  repetir» viene de quien lo encontró, y el lote empieza por confirmarlo.

En la bandeja, los resueltos y repetidos quedaron descartados con su motivo. Los vigentes siguen sin estado, para que Frank los
proponga. No se creó ninguna card ni se encoló nada.

## Lotes vigentes, por importancia

| Lote | Hallazgos | Versión | Tamaño | Por qué |
|---|---|---|---|---|
| 1. Dinero que puede salir mal | 8 | 2.4 | Mediano | Cifras o signos equivocados. El primero, editar una devolución, pasa siempre. |
| 2. Tarjetas en vivo de Apple Pay y del correo | 12 | 2.4 | Mediano | Lo que queda tras las piezas del 21-dic. Encaja en la card abierta YAL-628. |
| 3. Vaciar datos, volver a iCloud y copias | 6 | 2.4 | Mediano | Restos o movimientos que reaparecen al cambiar de sitio los datos. |
| 4. Yala web: las mismas cifras que el iPhone | 8 | 2.4 | Mediano | Van antes de abrir la web al público (YAL-47). |
| 5. Flujo de caja, presupuestos y metas | 8 | 2.4 | Mediano | Marcas «≈» que faltan, una lectura que falla callada y una decisión tuya. |
| 6. Textos y retoques con decisión tuya | 13 | 2.4 | Pequeño | Cambios chicos; varios solo esperan que elijas. |
| 7. Pruebas y control de calidad | 25 | Después | Mediano | No se ven en la app. Conviene adelantar los dos primeros. |
| 8. Texto grande, contraste e iPad | 13 | Después | Mediano | Casi todo ya pasaba antes. Encaja en la card YAL-480. |
| 9. Yala web: pulido de pantallas | 21 | Después | Grande | Sobre todo los lotes 3 a 8 de la auditoría web del 17-dic, que nunca tuvieron card. |
| 10. Medir con historiales muy grandes | 4 | Después | Pequeño | Falta medir antes de decidir si hay algo que arreglar. |
| 11. Servidor y conector de IA | 4 | Después | Pequeño | Versión visible, medición y dos guías internas desfasadas. |
| 12. Limpieza: código sin uso y reglas desfasadas | 21 | Después | Pequeño | Sin efecto para quien usa Yala. |
| 13. Herramientas de trabajo (para Dan) | 9 | Fuera de Yala | Pequeño | Tablero, cierres y disco: no son de la app. |

## Por qué se acumularon

El 5-dic los avisos pasaron de la Mini a la Max. Desde entonces cada cierre guarda sus hallazgos en la Max, pero el índice que Frank
lee para proponerlos siguió generándose en la Mini, con la bandeja local, que ya no recibía nada.

- La última entrada de la bandeja de la Mini es del 7-dic a las 08:06; la primera de la Max, del 5-dic a las 14:06. No comparten ningún id.
- El índice de la Mini dice «0 nuevos · 251 propuestos · 157 con ticket · 573 descartados», igual del 11 al 22-dic. Las lecturas de
  Frank constan casi a diario: leyó, pero una lista sin novedades.
- En la Max, entre el 6-dic a las 06:03 y el 22-dic a las 10:17 no hay ninguna marca.
- El lector y el índice usan siempre la ruta local; el cambio de sede no los tuvo en cuenta.

Pendiente, fuera de este encargo: que el índice lea la bandeja de la sede de avisos y avise si lleva más de un día sin entradas. Además,
251 propuestas de Frank quedaron sin respuesta en la Mini, y Leo y Dan tienen 324 y 53 hallazgos sin revisar en la Max.
