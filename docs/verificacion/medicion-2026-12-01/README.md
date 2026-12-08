# Medición del modo observar de verificación (17-nov → 1-dic-2026)

Dos semanas después de aprobar la propuesta de verificación (`../README.md`), esta medición dice si la
cuarentena de pruebas inestables puede pasar de **observar** a **bloquear**, y si se usan las líneas
`Verificado:` y `Origen:`.

**Veredicto: la cuarentena NO se promueve hoy.** Se cumplen dos de los tres criterios de «problema serio»
del encargo: el 12,5 % de los PR habría quedado en rojo (el tope era 5 %) y la familia
`PanelVueltaSinRecalcularTests` se rescata cada día sin ticket ni dueño. La decisión queda en Jürgen, con
las opciones al final. Sí entra la limpieza: las 7 entradas de divisas vencidas salen de la lista.

## Cifras de verificación

- Commits con `Verificado:`: **567 de 597** (396 dicen «ninguno»; 272 de ellos «ninguno (solo docs)»).
- PR de arreglo con `Origen:`: **0 de 78**.
- Revisión de escapes: **sí, una** (17-nov, ventana 3 al 17-nov); **no usó** las líneas `Origen:`
  (registró 0 de 80: la convención nacía ese día). No hubo otra desde entonces.
- Rescates fuera de lista: **54 en 47 corridas**.

## 1. Cuarentena en modo observar

Fuente: las 673 corridas del workflow QA creadas desde el 17-nov (`gh run list --workflow qa.yml`), los
jobs de cada una y las anotaciones de sus jobs macOS (`check-runs/<id>/annotations`). Scripts en esta
carpeta: `recoger.py` y `analizar.py` (la cabecera trae los comandos).

| Qué | Cifra |
|---|---|
| Rescates fuera de la lista («Rescate fuera de cuarentena (observar)») | 54, en 47 corridas |
| … por evento | 29 en corridas de PR · 24 en push · 1 manual |
| … corridas que salieron **verdes** con un rescate fuera | 40 de 47 (en bloquear, rojas) |
| PR a 2.3 creados en la ventana | 250 · 192 corrieron unit |
| PR con algún rescate fuera | **24 de 192 = 12,5 %** (9,6 % de los 250); los 24, mergeados |
| PR cuya ÚLTIMA corrida tuvo un rescate fuera | 20 de 192 = 10,4 % |
| Push a 2.3 con unit y algún rescate fuera | 20 de 192 |
| Rescates DENTRO de la lista («Rescatado en cuarentena») | **0** |
| Entradas vencidas hoy (≥ 14 días) | 7, todas de divisas → salen (abajo) |

### Por familia

| Familia (suite) | Rescates | Días | ¿Arreglo o dueño? |
|---|---|---|---|
| `MemoriaPorCicloTests` | 19 | 27 al 30-nov | Arreglo mergeado el 30-nov («memoria del Panel estable»). Sin rescates desde entonces (un día de datos). |
| `PanelVueltaSinRecalcularTests` (5 casos) | 14 | 27-nov al 1-dic | **Sin ticket ni dueño.** Sigue cayendo hoy. |
| `FotoWidgetPorEtapasTests` | 11 | 21-nov al 1-dic | Arreglo el 27-nov, pero volvió el 1-dic. Ticket en backlog (`foto-widget-por-etapas-test-falls-under-load`). |
| `GroupsSyncClientTests` | 3 | 23, 27 y 30-nov | Sin ticket. |
| `CuentaSolaAlLeerReglasTests` · `RecordsBulkUndo23Tests` | 2 · 2 | 22 y 26-nov · 25-nov | Sin rescates desde el 26-nov. |
| `EmpujonFinDeArranqueTests` · `EcoDeGruposTests` | 1 · 1 | 29-nov | Arreglados (29 y 30-nov). |
| `SpikeR3ContainerReleaseTests` | 1 | 22-nov | Flaky conocido, con ticket cerrado. |

Ninguno de los 54 es un fallo del mecanismo: son pruebas que fallaron y pasaron al repetirlas. Pero en
`bloquear` cada uno habría puesto en rojo un PR que no tocaba su área: los PR afectados eran de avisos del
banco, pulido de UI o TestFlight.

### Divisas: las entradas vencidas

Las 7 pruebas de `CurrencyConverter*` entraron el 17-nov. Su arreglo (el PR de la caché de divisas que ya
no cae por el eco de su propio guardado) mergeó el 17-nov a las 16:12 UTC. Sus 9 rescates de ese día son
anteriores, y desde entonces hubo **0**. Salen de la lista por arregladas.

Las 2 pruebas de UI de la nocturna (`PersonalToGroupConversionUITests`, entrada 25-nov) vencen el 9-dic y
se quedan.

### Minutos de runner macOS

Suma de la duración de los jobs macOS (`xcode-27`) de cada corrida. GitHub factura redondeando cada job
al minuto, así que la factura sale algo mayor.

| Qué | Cifra |
|---|---|
| Por PR (todas sus corridas de PR), mediana | 80 min · 92 min contando solo los PR que corrieron unit (p90 199) |
| Por corrida de PR verde con unit, mediana | 82 min (build + 3 tandas) |
| Total de corridas de PR, 15 días | 22 546 min (mediana 1 321 min/día ≈ 22 h) |
| Total del workflow (PR, push, nocturna), 15 días | 61 599 min (mediana 3 950 min/día ≈ 66 h) |

Por día (minutos de corridas de PR / del workflow entero): 17-nov 1 811 / 5 084 · 18 1 196 / 3 131 ·
19 1 296 / 4 785 · 20 934 / 2 894 · 21 1 300 / 3 598 · 22 1 296 / 3 450 · 23 1 709 / 4 790 ·
24 3 114 / 6 069 · 25 1 968 / 4 770 · 26 967 / 3 386 · 27 1 680 / 4 334 · 28 256 / 3 081 ·
29 2 066 / 4 819 · 30 1 632 / 3 950 · 1-dic 1 321 / 3 459.

### Rojos que habría visto la interfaz de lo tocado

**No hay dato fiable.** La interfaz de lo tocado solo corre en el `/gate` local, y el gate solo sella en
verde: un rojo que encuentra se arregla antes del commit y no queda contado en ningún sitio. Lo que sí se
lee: 171 commits llevan un `Verificado:` con gate, 62 de ellos con «interfaz 0 clases», y los informes de
gate en los cuerpos de PR dicen «0 fallos». No se cruzó con los rojos de la nocturna: habría que correr el
selector sobre cada PR.

## 2. Convención de verificación

```
git log origin/2.3 --no-merges --since='2026-11-17T00:00:00-05:00' --format='@@%H%x09%cI%x09%s%n%B'
```

- 597 commits sin merge. **567 con `Verificado:`**; los 30 sin ella son de antes de que llegara el hook
  (primer commit con la línea: 17-nov 10:04 Lima; desde entonces, 567 de 577).
- Desglose: 171 con gate (`build …`, `gate ✓`, `banco`) · **396 «ninguno»**: 272 «ninguno (solo docs)» y
  **124 «ninguno» sin ser solo docs** (commits que tocaron algo compilable o `.claude/` sin sello).

```
python3 -I docs/verificacion/escapes/medir_escapes.py --rama origin/2.3 --desde 2026-11-18 --hasta 2026-12-01 --origen-declarado
```

- 91 commits `fix` en 78 aterrizajes: escape-publicado 29 · escape-rama 44 · mismo-pr 1 · sin-código 17.
- **Con línea `Origen:`: 0 de 78.** Contrastado a mano sobre los cuerpos de los 250 PR, sin los
  comentarios HTML de la plantilla: ninguno trae la línea.
- La revisión de escapes de noviembre (`../escapes/2026-11.md`) dejó escrito: «si menos de la mitad de los
  PRs de arreglo la llevan, se propone un aviso (no un bloqueo) en el CI». Se cumple: 0 %.

## 3. Opciones para Jürgen

**Cuarentena** (hoy en observar, sin divisas):

| Opción | Qué pasa | Coste |
|---|---|---|
| **A (recomendada).** Apuntar las 3 familias vivas con dueño y ticket, y promover el **8-dic** si en esa semana ningún PR cae por un rescate fuera de lista | `PanelVueltaSinRecalcularTests`, `FotoWidgetPorEtapasTests` y `GroupsSyncClientTests` entran en la lista con su ticket; lo nuevo que caiga se ve como fuera de lista | Una sesión corta para los tickets y otra el 8-dic para cambiar una línea |
| B. Promover ya | Con las cifras de estas dos semanas, ~1 de cada 8 PR quedaría en rojo por una prueba ajena | Cola de auto-merge atascada hasta apuntar o arreglar cada familia |
| C. Seguir en observar sin fecha | Nada frena; los rescates siguen anotándose sin que nadie los lea | La cuarentena no sirve de red |

**Lista ilegible:** con la promoción, recomendado que bloquee con error claro (que nadie la rompa y desactive
la cuarentena sin querer). Ojo: el CI deja el fichero «ilegible» a propósito cuando falla el `git fetch` de
2.3, así que un fallo de red también pondría el paso en rojo. Si se acepta, se cambia junto con el modo.

**`Origen:`:** 0 de 78. Lo que la revisión de noviembre ya preveía: un aviso (no un bloqueo) en el CI cuando
un PR con commits `fix` no trae la línea. Es otra sesión.

## 4. Medición del 8-dic: la cuarentena sigue en observar

Medido el 8-dic a la 01:30 de Lima con `recoger.py` y `analizar.py` (comandos de la cabecera, «Para la promoción
del 8-dic»), sobre las corridas de `qa.yml` desde el 3-dic: 264 corridas y 100 PR. La lista con las tres familias
entró en `2.3.1` con el merge del PR del lote L06 (3-dic, 09:16 Lima).

**Criterio de la opción A:** ningún PR cae por un rescate fuera de la lista en la semana. **No se cumple**, así que
`_meta.modo` y `CUARENTENA_ILEGIBLE` siguen en `observar` y `bloquearDesde` no se toca (cambiarlo es la decisión de
Jürgen).

| Cuándo (Lima) | Dónde | Prueba rescatada fuera de lista | ¿Habría quedado en rojo con `bloquear`? |
|---|---|---|---|
| 5-dic 16:04 | PR «Tirones 2.3.1 · 1» (mergeado) | `MemoriaPorCicloTests/recargasDelPanel_noHacenCrecerLaMemoria()` | **Sí**: fue su última corrida |
| 6-dic 21:56 | Nocturna de `2.3.1` | `EmpujonFinDeArranqueTests/panelCargado_elEmpujonNoRecalcula()` | Sí, la tanda 1 de unit de la nocturna |

Los otros 3 rescates fuera de lista de la ventana son de `PanelVueltaSinRecalcularTests` en un PR del 3-dic a las
06:05, **antes** de que la lista los incluyera; no cuentan. Ningún push a `2.3.1`, `2.4` o `1.0` tuvo rescate
fuera de lista.

- PR con unit corrido: 71. Con algún rescate fuera: 2 (2,8 %); con la **última** corrida rescatada fuera: 1 (1,4 %).
- Antes (17-nov al 1-dic) era ~1 de cada 8 PR. Las tres familias en la lista bajan el ruido a 1 de 71, pero no a 0.

**Las tres familias de la lista** siguen con dueño (Frank) y ticket vivo en `tickets/backlog/`. Rescates dentro de
la lista desde el 3-dic: `PanelVueltaSinRecalcularTests` 4 casos el 3-dic (push a `2.3.1`), `GroupsSyncClientTests`
1 el 4-dic (push a `2.3.1`), `FotoWidgetPorEtapasTests` ninguno. Su arreglo (esperar a una condición con tope)
mergeó el 7-dic a las 12:40: hay menos de un día de CI después, así que **no salen de la lista**; vencen el 17-dic.

**Para promover hace falta una decisión de Jürgen**, con tres caminos:

| Opción | Qué pasa |
|---|---|
| A. Medir otra semana (hasta el 15-dic) sin tocar la lista | Si `MemoriaPorCiclo` y `EmpujonFinDeArranque` no vuelven, se promueve entonces |
| B. Apuntar esas dos con dueño y ticket y promover ya | `MemoriaPorCiclo` ya tiene ticket abierto (`2026-11-29-memoria-por-ciclo-ruidosa-en-la-suite-entera`); `EmpujonFinDeArranque` solo uno cerrado. Es lo que el encargo del 8-dic prohibía hacer solo para pasar |
| C. Promover sin apuntarlas | Un PR de cada ~70 queda en rojo por una prueba ajena |

**Encontrado:** el workflow que tiene hoy `1.0` aún lee la cuarentena de `origin/2.3`, que ya no existe; el push a
`1.0` del 4-dic avisó «Cuarentena ilegible» y corrió sin lista. No frena: `1.0` usa su propio workflow, en
`observar`. Se arregla solo cuando `2.3.1` (que ya la lee de la rama base) llegue a `1.0`; hasta entonces, un rescate
en `1.0` no distingue lo apuntado de lo nuevo.
