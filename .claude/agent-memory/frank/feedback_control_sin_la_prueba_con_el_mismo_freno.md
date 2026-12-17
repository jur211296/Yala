---
name: control-sin-la-prueba-con-el-mismo-freno
description: Antes de culpar a XCUITest de un cuelgue, mide el mismo recorrido sin XCUITest y con la misma carga; el 16-dic-2026 ese control tumbó la hipótesis heredada y señaló al producto
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Control sin la prueba, con el mismo freno"
---

El cierre privado «colgado» llegó con una hipótesis medida a medias: el bucle de la prueba ahoga el hilo principal. La primera
medición sin XCUITest salió verde y parecía confirmarla. Al frenar la app igual en los dos casos, la espera nueva tardaba MÁS
que la vieja; y sin XCUITest, con ese freno, también tardaba. El tiempo se iba en un paso anterior, que crecía con el historial.

**Why:** «sin la prueba va bien» en un simulador recién instalado no descarta al producto: ese simulador no tiene lo que
acumula una tanda larga.

**How to apply:** en un rojo que no se repite solo, (1) mide el tramo entero, no solo el paso sospechoso; (2) corre el control
sin XCUITest con la misma carga y el mismo estado acumulado; (3) `sample <pid>` dentro de la app dice la causa en 10 s.
`axe tap --tap-style physical` basta para conducirlo. Ver [[instrumentar-gana-a-razonar]].
