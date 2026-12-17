---
name: feedback-un-cambio-de-build-se-prueba-en-frio
description: Un cambio en cómo se compila (flags, entorno, compilador sustituido) se valida con un DerivedData vacío; sobre uno ya hecho salió verde y en frío caía
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Un cambio de build se prueba en frío"
---

Antes de dar por bueno un cambio en cómo compila el proyecto o el CI, un build con DerivedData **vacío**, además del incremental.

**Why:** 16-dic-2026, lote L25: el compilador sustituido bajaba de 79 a 16 s y las 19 355 pruebas cuadraban, todo sobre un
DerivedData ya hecho. En frío caía por un `.abi.json` que el build anterior había dejado. En el CI habría roto todos los PR el
día que caducara la caché. Lo cazó el gate, y mi primera explicación («es el entorno, mezclé los dos schemes») era falsa.

**How to apply:** build en frío y comparar la lista de `Build/Products` con la de un build normal. Para el driver de Swift,
`swiftc -###` con y sin el cambio tiene que dar órdenes idénticas. Ver [[feedback-la-cache-de-derived-data-se-mide-en-su-ruta]].
