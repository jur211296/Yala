---
id: 2026-12-27-cifra-grande-elegida-una-vez
status: done
priority: medium
area: "panel, statistics, records"
created: 2026-12-27
updated: 2026-12-27
card: YAL-24
source: "propuesta del 26-dic (tres opciones); Jürgen eligió la C (t2581u-3)"
---

# La cifra grande se elige una vez y vale en toda la app

Con los mismos datos, el Panel enseñaba «Tu saldo hoy» y Estadísticas «Tu dinero hoy»: dos cifras grandes distintas.

## Qué cambia

- De fábrica, el Panel, Resumen, Tendencias, Distribución y Registros enseñan «Tu saldo hoy», con el mismo importe.
- La persona elige otra («Tu dinero hoy» o «Te queda») tocando el nombre de la cifra o en «Configurar Panel» › «Cifra
  principal». Vale en todas las pantallas y sigue al reabrir. «Vaciar datos» la devuelve a la de fábrica.
- «Te queda» solo sale si se elige; en negativo dice «Te pasaste por».
- La hoja del «?» explica las tres. La marca «≈» es la de la cifra que se ve.
- «Solo gastos» y las métricas Ingresos y Gastos de Tendencias siguen igual.

Sustituye la parte de la decisión del 20-nov-2026 que fijaba «Tu dinero hoy» en Estadísticas. «Al cierre» en períodos
cerrados y el hero limpio se conservan.

## Pruebas

`YalaTests/CifraGrande/`, `YalaUITests/CifraGrande/` y las del hero limpio.
