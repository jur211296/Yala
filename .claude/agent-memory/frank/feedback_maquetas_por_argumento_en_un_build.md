---
name: maquetas-por-argumento-en-un-build
description: Varias posiciones de una pieza se fotografían con un solo build y un argumento `-zzX`; la semilla cambia con el día y algunos avisos solo salen con la app recién instalada
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Maquetas por argumento, un solo build"
---

Para comparar posiciones de la mascota (25-dic-2026, YAL-771) sirvió un enum leído de `-zzGota` en el código local, sin commit:
56 capturas en unos 20 min con `simctl launch` + `simctl io screenshot`, sin XCUITest.

- **La semilla `minimal` depende de la fecha.** El 24 salía la tarjeta «Pérdida por tipo de cambio» y el 25 no, porque ese día
  siembra una transferencia a dólares. La receta de un barrido de ayer puede no dar la misma pantalla hoy.
- **Un aviso de una sola vez** («Ver grupos») no vuelve con `-uitest-reset`: `simctl uninstall` + `install` antes de cada toma, y la
  foto antes de los 10 s, que se retira solo.

**Why:** dos recompilaciones se fueron en subir la tasa de la semilla sin leer antes por qué la tarjeta no salía.
**How to apply:** si una pantalla del barrido no se repite, lee la condición de la vista antes de tocar los datos.
Relacionado: [[capturas-con-conductor-xcuitest]].
