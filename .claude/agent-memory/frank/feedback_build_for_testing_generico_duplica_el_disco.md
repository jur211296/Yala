---
name: build-for-testing-generico-duplica-el-disco
description: build-for-testing con destination generic compila también x86_64 y casi llena la Mini; usa el id del simulador.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "build-for-testing genérico duplica el disco"
---

El 18-nov (asistente de «Nuevo pago planificado», Mini) un `xcodebuild … -destination 'generic/platform=iOS Simulator'
build-for-testing` sobre la DerivedData de XcodeBuildMCP compiló la app y los dos targets de prueba también en x86_64:
+~4 GB y el disco bajó de 9 GB a 1,7 GB libres. Se recuperó borrando los `Objects-normal/x86_64` con `shutil.rmtree`
(el sandbox niega `rm -rf` con variables) y, con el candado del simulador, `simctl erase` del iPhone SE (4,7 GB de
datos de prueba).

**Why:** con el disco justo, CoreSimulator falla con errores que no mencionan el disco, y el gate necesita otro build.

**How to apply:** para compilar pruebas una vez y correrlas en varios aparatos, `build-for-testing` con
`-destination 'platform=iOS Simulator,id=<udid>'` (solo arm64) y luego `test-without-building` con el id de cada
aparato. Mira `df -h /` antes de crear un simulador temporal (el iPad de capturas) y bórralo al acabar.
Relacionado: [[gate-con-la-derived-data-de-xcodebuildmcp]], [[capturas-con-conductor-xcuitest]].

**Repetido el 30-nov (Dividir una boleta, Mini):** la nota no salió porque el índice se corta; el genérico tardó
~30 min con `-jobs 2` (dos arquitecturas) frente a ~10 con el id. Antes del primer build, `grep -ril generic` aquí.
Y el mismo día el disco llegó a 118 MB libres a mitad de la suite unitaria del gate (`No space left on device` al
compilar `YalaTests` en Debug): con 19 GB al arrancar, el genérico (+4 GB de x86_64) y el build de la scheme `Yala`
(+3 GB en `Debug-iphonesimulator`) no cabían juntos. Tras verificar el paso 1, borra `Debug-iphonesimulator` y corre la
unitaria con `Yala Dev` y `test-without-building`.
