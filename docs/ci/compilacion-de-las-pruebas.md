# Cómo compila el CI las pruebas de un PR (16-dic-2026)

Para quien toque cómo compila el job `unit` (hasta el 24-dic, el job `build`; hoy también `unit-ayudante`, con los mismos pasos) de `.github/workflows/qa.yml`. Medido en el runner del CI (M1 virtual, 3 núcleos,
7,5 GB, Xcode 27.1) y en la Max (M6, Xcode 27.3, `-jobs 2`). Lote L25, card YAL-39.

## Lo que se medía y lo que era

La card decía: «cualquier cambio de declaración recompila `YalaTests` entero». Es verdad a medias.
En 61 PR del 11 al 15-dic, `Build for testing` tardó 26,9 min de mediana; 42 pasaron de 20 min y **ninguno bajó de 9**,
ni los que no tocaban Swift.

| Qué pasa | Por qué | Runner, antes |
|---|---|---:|
| Nadie tocó Swift y aun así tarda ~11 min | Lo que cambió en el push que guardó la caché volvía a la fecha fija de 1980. El compilador lo da por tocado y vuelve a emitir el módulo de la app y el de las pruebas | 10,2-15,9 min |
| Tocar una sola prueba | Emitir el módulo de `YalaTests`: un proceso con las 1 700 fuentes, cuadrático en el número de `@Test` | 7,1 min (6,1 son eso) |
| La caché es más nueva que la base del PR | Le «falta» un fichero y el compilador apaga lo incremental en ese target | 25,9 min |
| Añadir un miembro a un tipo | Recompila solo las pruebas que lo usan (158 de 1 771 con `CurrencyCode`) | — |
| Añadir un tipo, una extensión o un fichero a la app | Cambia la interfaz del módulo entero: se recompila toda prueba que use `String`, `Int64`… | 37,4 min |

## Cómo queda

1. **El módulo de `YalaTests` sale vacío** (`qa/scripts/ci-swift-frontend.sh`). Nadie importa ese módulo. El paso `Build
   for testing` monta un espejo del toolchain con enlaces al real, salvo el compilador, y lo señala con
   `SWIFT_DRIVER_SWIFT_FRONTEND_EXEC`. El envoltorio cambia las fuentes de **esa única** invocación por un fichero vacío. Los objetos se compilan igual: la lista de pruebas es idéntica con y sin él (19 355).
   Lo que se pierde es depurar con lldb las pruebas de ese build, que en el CI no pasa. En local no se usa.
2. **Cada fichero conserva la fecha con la que se compiló** (`ci-fechas-desde-cache.py --registro`). El registro (fecha y
   blob de git) vive en `.ddp/fechas-fuentes.json` y viaja con la caché. Mismo contenido, misma fecha; si no, ahora.
3. **Se pide primero la caché del commit base** y, si no existe, la más reciente.

## Antes y después, en el runner

Mismos comandos, mismo Xcode, dos corridas de medición
([antes](https://github.com/jur211296/Yala/actions/runs/49784961573),
[después](https://github.com/jur211296/Yala/actions/runs/49838710300)). Solo el paso de compilar.

| Caso | Antes | Después |
|---|---:|---:|
| Nadie tocó Swift | 10,2-15,9 min (9 runs reales) | **25 s** |
| Tocar una prueba | 7,1 min | **1,4 min** |
| Una extensión nueva en la app | 37,4 min | **37,2 min: no mejora** |
| En frío, sin caché | — | 42,1 min, 5 226 unidades |

**El caso caro sigue igual.** Al añadir un tipo, una extensión o un fichero a la app se recompilan las 1 779 unidades de
pruebas, y eso es CPU en un runner de 3 núcleos. No emitir el módulo ahorra ~480 s de CPU, que se pierden en la
variación del runner (la misma compilación sumó 5 614 s de tareas en una corrida y 6 176 en la otra). Son unos 42 de cada 61 PR.

**Las pruebas son las mismas.** `-enumerate-tests` da 19 355 con y sin el envoltorio, sin una sola diferencia. La suite
entera sobre un build en frío con él: 19 389 en verde (la base se actualizó entre una medición y otra).

## Lo que se probó y no sirve

Todo medido, para no repetirlo. Recompilar las 1 771 unidades de `YalaTests` en la Max: 445-480 s.

| Idea | Resultado |
|---|---|
| Compilar `YalaTests` en modo módulo entero | Cortado a los 31 min: un hilo y 6,5 GB |
| Lotes de 10, 100 o 300 ficheros (hoy 25) | 576, 422 y 456 s. Con app y pruebas, dentro del ruido (752 s frente a 708-842) |
| Apagar la cobertura | Sin diferencia (769 s) |
| `-no-emit-module-separately`, `ENABLE_TESTABILITY=NO`, `-experimental-skip-non-exportable-decls` | No evitan ni abaratan la emisión del módulo |
| `-enable-incremental-file-hashing` | No recompila los ficheros, pero emite los dos módulos igual (116 s) |
| Apagar Spotlight en el runner | 448 s frente a 496: dentro del ruido. Nadie le quita CPU al compilador; el runner es ~4,5 veces más lento |
| **Partir `YalaTests` en tres targets** | La emisión baja de 72 a 17 s por target, pero el envoltorio la quita entera. El resto solo mejora ~10 %, a cambio de 1 700 excepciones en `project.pbxproj` y de cambiar el nombre con el que se filtran las pruebas |

## Lo que queda por ganar

- **El push a `2.4` compila otra vez lo que el PR acababa de compilar.** En 23 de 45 push el árbol era idéntico al del PR:
  551 min de macOS en cinco días. Haría falta que el PR dejara su DerivedData como artefacto y el push lo recogiera.
- **Compilar cada tercio de las pruebas en su tanda.** Estimado, no medido: un PR que recompila todo acabaría ~11 min antes
  y gastaría ~8 min más de macOS. Es lo único que queda para el caso caro; si compensa con los runners en cola lo decide
  Jürgen.

## Si algo falla

- **Un Xcode nuevo rompe el envoltorio:** quita el `export` del paso `Build for testing`. Todo compila como antes.
- **Cambias algo del envoltorio:** pruébalo con un DerivedData vacío. La primera versión salía verde sobre uno ya hecho y en
  frío caía por un `.abi.json` que faltaba.
- **Un build raro tras tocar las fechas:** cambia `ddp-v2` por `ddp-v3` en el paso `Clave de la caché de compilación`.
- **Preguntar al compilador por qué recompila:** añade `'OTHER_SWIFT_FLAGS=$(inherited) -driver-show-incremental'` a
  `xcodebuild`, sin `-quiet`. No invalida nada. Busca «has been disabled» e «Invalidated externally».
