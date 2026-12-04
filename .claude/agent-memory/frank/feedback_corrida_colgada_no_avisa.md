---
name: corrida-colgada-no-avisa
description: Un xcodebuild de interfaz en segundo plano puede colgarse tras enlazar sin morir; sin tope, la sesión espera horas el aviso
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Corrida colgada no avisa"
---

Una corrida de XCUITest en segundo plano se colgó tras el `Ld` de YalaTests, sin lanzar ningún caso, y se quedó así 5 h 40 min (28-nov). El aviso de fin de tarea no llega porque el proceso no muere. Jürgen preguntó «¿por qué está tardando tanto?».

**Why:** el aviso de la tarea solo llega al morir el proceso; un cuelgue silencioso se come la sesión entera.

**How to apply:** cada `xcodebuild test` en segundo plano lleva un tope (`( sleep 3000; kill $P ) &`). Si el log no crece en 15 min, se mata, se reinicia el simulador (`sim-reiniciar.sh`) y se repite una vez. Al relanzar, pasó a la primera: 85 casos en ~15 min. Ver [[runner-ax-timeout-tras-suite-larga]].
