---
id: 2026-12-18-lote-cuarentena-pruebas-rapidas-saldo-inicial
status: done
priority: medium
area: "pruebas, CI"
created: 2026-12-18
updated: 2026-12-18
source: encargo 2026-12-18-lote-cuarentena-pruebas-rapidas-saldo-inicial (tanda nocturna; cards YAL-341, YAL-342, YAL-343, YAL-490 y YAL-613)
---

# Lote nocturno 2.4 · cuarentena vencida, pruebas rápidas con el módulo vacío y la prueba de saldo inicial en cuotas

Cinco tareas de estabilidad y velocidad de pruebas, sin cambios en la app. Medido en la Max (Xcode con iOS 27.3,
simulador iPhone 17 Pro).

## 1 · Pruebas rápidas sin el módulo de `YalaTests` (YAL-490)

`qa/scripts/pruebas-rapidas.sh` compila por el espejo del toolchain de `ci-swift-frontend.sh`, el mismo del CI: el
módulo de `YalaTests` sale vacío y los objetos de cada prueba se compilan enteros. `--con-modulo` (en `compilar` y en
`probar`) lo apaga para depurar con lldb; pasar de vacío a entero borra el módulo guardado para que el build lo re-emita,
y `probar --con-modulo` recompila si lo guardado era vacío. Si el espejo no se monta, compila entero y lo dice.

| Medición | Antes (módulo entero) | Después (módulo vacío) |
|---|---|---|
| Recompilar al tocar una prueba (dos veces) | 1 min 18 s · 1 min 18 s | 15 s · 15 s |
| `YalaTests.swiftmodule` | 41 MB | 114 KB |
| Pruebas que lista `-enumerate-tests` | 21 316 | 21 316, la misma lista |

- Compilación en frío con el espejo (YalaTests y YalaUITests): verde, 13 min 35 s. El aviso del CI («el build en frío
  cae con el script suelto») no aparece con el espejo.
- Pasar de vacío a entero: 2 min 19 s, y el módulo vuelve a sus 41 MB.
- Banco `qa/scripts/pruebas-rapidas-test.sh`: 57/57 (14 casos nuevos). Tres mutantes caen: sin borrar el módulo, sin el
  motivo de `--con-modulo` y borrando siempre.

## 2 · Las tres pruebas en cuarentena vencida (YAL-341, YAL-342, YAL-343)

Anotaciones de las 521 corridas de `qa.yml` del 8 al 19-dic (289 con pruebas unitarias), leídas con
`docs/verificacion/medicion-2026-12-01/recoger.py`. El arreglo de las tres entró en `2.4` el 7-dic a las 12:40.

| Prueba | Rescates 8-19 dic | Qué se hizo | En la Max |
|---|---|---|---|
| `PanelVueltaSinRecalcularTests` | 0 | sale de la lista | 6 casos ×3 verdes |
| `GroupsSyncClientTests/loopThatDiesLate…` | 0 | sale de la lista | ×3 verde |
| `FotoWidgetPorEtapasTests` | 1 (12-dic, con el arreglo dentro) | arreglada y sale | 5 casos ×3 verdes; mutante rojo |

El rescate de la foto del widget fue un reinicio de la foto a mitad, no la carga: el detalle está en su ticket.

## 3 · Prueba de saldo inicial en cuotas (YAL-613)

`test_pasarUnaParteDelSaldoInicial_aCuotas` tocaba la fila tras un `swipeUp`, con la lista todavía deslizándose: la fila
salía con «Invalid frame dimension (negative or non-finite)» y el detalle no se abría. Ahora baja con arrastres cortos y
lentos, espera a que la fila quede quieta y solo la toca con su marco válido en la franja central (molde
`openObservations`); después comprueba que el detalle se abrió.

| | Antes | Después |
|---|---|---|
| 5 corridas seguidas en la Max | 0/5 (las cinco en la línea 55) | 5/5, sin ningún segundo toque |

El aviso «Invalid frame dimension» sigue saliendo como warning al tocar el campo del monto con el teclado entrando; no
hace caer la prueba.
