---
id: lote-chico-pruebas-unit-y-nocturna
status: done
priority: low
area: "ci, qa, pruebas"
created: 2026-12-25
updated: 2026-12-25
source: "encargo 2026-12-25-lote-chico-pruebas-unit-y-nocturna (lote chico de 2.4 que aprobó Jürgen el 25-dic)"
card: YAL-763, YAL-769
---

# Suites de unit más lentas (YAL-763) y nocturna con el simulador aligerado (YAL-769)

## YAL-763 · Las tres suites, de 80 a 23 s

Medido en la Max, el mismo simulador (iOS 27.2, aligerado) y los mismos 22 casos:

| Suite | Antes | Después | Qué la frenaba |
|---|---:|---:|---|
| `CorteDelHeroTests` | 53,6 s | 14,7 s | La semilla enlazaba 20.000 movimientos uno a uno con su cuenta y su categoría: 33 de los 45 s del caso grande |
| `LoteL30DeshacerTests` | 26,7 s | 8,0 s | El 85 % era vaciar el almacén entre medidas, borrando 3.000 registros sin soltarlos antes de sus listas |
| `Avisos24AprobarAplicarTests` | 0,2 s | 0,2 s | Nada que arreglar: ver abajo |
| **Las tres** | **80,5 s** | **22,9 s** | −72 % |

- **Se siembran las mismas filas** y se comprueba lo mismo; el código de la app no cambia. La semilla
  (`CuelguesFixture.seed`) enlaza ahora de una vez, con `RelacionesEnLote`, y la usan también `HeroPorTramosTests`,
  `FotoWidgetPorEtapasTests`, `FotoWidgetsAlIrseTests` y `SaldoPanelConGuardadosSeguidosTests`.
- **`Avisos24AprobarAplicarTests` ya estaba resuelto por YAL-738.** Sus 210 s no eran de la prueba: el primer caso
  que pide a iOS los ajustes de avisos esperaba a un simulador saturado (de 0,3 a 682 s según el run del 21-dic). Con el
  simulador aligerado tarda 0,5-0,6 s en los tres runs mirados del 25-dic. No se tocó.
- **Siguen cazando su fallo** (mutantes en la app, ya quitados):

| Mutante | Resultado |
|---|---|
| El eco de un guardado propio corta el hero (el bug original) | cae el caso de 20.000 |
| El hero no corta nunca | caen los otros tres de `CorteDelHeroTests` |
| Relaciones fila a fila (el bug del lote L30) | caen editar, cambiar cuenta, etiquetar, borrar e importar |

Queda: `qa/ci-unit-tiempos.json` pesa todavía estas suites con lo de antes. Se regenera con runs posteriores a este PR
(`ci-unit-tiempos.py generar`); mientras, el Mac que acaba antes coge lo que falte.

## YAL-769 · La tanda 15 de la nocturna, con y sin simulador aligerado

**Decisión: se queda en una tanda (la 15) y no se pasa a todas todavía.** No rompe nada, pero ahorra poco: el simulador
aligerado recorta el calentamiento, no las pruebas.

Medido en GitHub el 25-dic ([run][r]), la misma tanda y el mismo build en dos Mac iguales, a la vez:

| | Entera | Aligerada | Noche anterior (9 tandas enteras) |
|---|---:|---:|---:|
| Calentar el simulador | 376 s | 294 s | 243-407 s |
| Calentar el runner de XCUITest | 388 s | 130 s | 138-346 s |
| **Calentamiento, total** | **764 s** | **424 s** | **612 s de mediana** (412-740) |
| Pruebas (74 casos) | 68,9 min | 69,1 min | — |
| Los 36 casos que también corrieron esa noche | 1 894 s | 1 732 s | 1 775 s |
| Rojos | 1 | 1, el mismo | — |

- Una segunda máquina aligerada, solo hasta calentar, tardó 520 s. Las dos quedan por debajo de la mediana de la noche
  anterior, pero dentro de su rango: el ahorro sería de **2 a 3 min por tanda** (5,7 frente a la entera de ese día), sin
  confirmar. Con 22 tandas de cuatro en cuatro, unos 15 min de una nocturna de ~8 h.
- El rojo es `IntegracionesGuia24UITests.test_avisos_hastaElPasoQueEscucha_conUnAvisoDeEjemplo`, que falla con el
  simulador entero también y ya tiene ticket (`2026-12-15-prueba-guia-avisos-apps-espera-detalle-sin-conectar`).
- **Los servicios apagados no hicieron falta.** En la tanda 15 pasa `SiriIntentsUITests`. Y en la Max, con el simulador
  aligerado, pasaron las 22 pruebas más expuestas de las otras tandas: tarjetas en vivo, Siri, entradas desde widgets y
  toques en avisos. No hay que sacar ninguno de la lista.
- Límites: una sola pareja de corridas, y una cuarta máquina que GitHub no llegó a dar.

**Cómo se cambia, sin tocar el workflow:** `gh variable set UI_TANDA_ALIGERADA --body 0` lo apaga; otro número lo pasa a
esa tanda; borrar la variable vuelve a la 15.

**Qué falta para pasarlo a todas** (YAL-777, `nocturna-aligerada-a-todas-las-tandas`): cinco noches en las que la tanda 15
caliente al menos 2 min más rápido que la mediana de las otras y no tenga un rojo propio.

[r]: https://github.com/jur211296/Yala/actions/runs/51828496898
