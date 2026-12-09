---
name: tras-el-mutante-se-recompila
description: Restaurar el fichero de un mutante no restaura el binario del DerivedData; un test-without-building posterior corre el mutante.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Tras el mutante se recompila"
---

Tras correr un mutante con `xcodebuild test`, el DerivedData guarda el binario MUTADO aunque el fichero ya esté restaurado.
Un `test-without-building` después corre el mutante y pinta rojos «del arreglo» que no existen (4-dic, card de la categoría
elegida en Compartido: lo vi a tiempo y relancé con `test`).

**Why:** con un solo DerivedData por sesión (lo pide cada encargo) el binario del mutante es el último que se compiló.

**How to apply:** después de un mutante, la siguiente corrida es `test` (con build), nunca `test-without-building`; o `touch`
del fichero restaurado. Molde del mutante seguro: [[el-comando-mutante-restaura-con-trap]].
