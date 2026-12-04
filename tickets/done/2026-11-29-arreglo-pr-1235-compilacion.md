---
id: 2026-11-29-arreglo-pr-1235-compilacion
status: done
priority: high
area: "ci, primeros-pasos"
version: "2.3"
created: 2026-11-29
updated: 2026-11-29
source: "encargo «Arreglar la compilación del PR de Robustez de avisos y correo» (Jürgen, 29-nov-2026, 16:19 Lima)"
---

# Compilación del PR «Robustez de avisos y correo» al mezclarse con 2.3

## Qué pasaba

El CI del PR «Robustez de avisos y correo» falló en «Build for testing» sobre la mezcla de la rama con 2.3:
`FirstBudgetFlowView.swift:217`, `ForEach` pedía que `Category` fuera `Identifiable`. Los tests no llegaron a correr y
el auto-merge quedó parado. Después el PR quedó además en conflicto con 2.3 por el índice de memoria de Frank.

## Qué se midió

- **2.3 sola compila.** Su CI verde en la misma base que mezcló el PR, y en local `build-for-testing` sobre 2.3 actual
  (incluye «Dividir boleta») da `TEST BUILD SUCCEEDED`, compilación en limpio.
- **La rama del PR mezclada con 2.3 actual también compila en local**, forzando la recompilación de
  `FirstBudgetFlowView.swift` y `Category.swift`: `TEST BUILD SUCCEEDED`.
- El PR no declara ningún tipo `Category`, ni toca `Identifiable`, `ForEach`, `FirstBudgetFlowView` ni el modelo: solo
  añade `CorreoCompartido`, `OfertaFinalEnPantallaBaja` y `TurnoDelAviso`, con nombres que no chocan.
- `Category` es un `@Model` de SwiftData: su `Identifiable` lo pone la macro. **Inferido, no medido:** el runner del CI
  no expandió la macro en esa corrida, y por eso `Category` perdió la conformidad. No hay otro camino en el código que
  explique el error, y no se reproduce.

## Arreglo

- Se mezcló 2.3 actual en la rama del PR. El único conflicto era el índice de memoria de Frank, y se resolvió por
  unión porque son entradas independientes.
- Una línea en `FirstBudgetFlowView.swift`: `ForEach(categories, id: \.persistentModelID)`. Es el mismo `id` que daba
  `Identifiable` en un `@Model`, así que la pantalla se comporta igual. Ya no depende de que el compilador infiera
  esa conformidad, que es justo lo que falló en el CI. Es una cobertura: en local no se pudo probar con Xcode 27.1, el
  del CI, porque aquí solo está 27.2.

## Pruebas

- `build-for-testing` en local, verde, sobre 2.3 sola y sobre la rama mezclada.
- Gate: build de Yala y Yala Dev; 76 pruebas unitarias en 11 suites que nombran el flujo del primer presupuesto;
  10 suites de Primeros pasos y de la robustez (55 pruebas); el caso de interfaz que toca las fichas de categoría
  (`Bienvenida23PlanificacionUITests`, paso 3); los 31 pasos del job `coverage-index`. Todo verde.

## Si vuelve a salir

Si el CI repite el mismo error sobre esta mezcla, ya no es un tropiezo: hay que comparar la versión de Xcode del runner
con la local y compilar en limpio la mezcla exacta del CI.
