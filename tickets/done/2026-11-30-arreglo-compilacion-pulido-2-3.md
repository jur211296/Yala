---
id: 2026-11-30-arreglo-compilacion-pulido-2-3
status: done
priority: high
area: "ci, presupuestos"
version: "2.3"
created: 2026-11-30
updated: 2026-11-30
source: "encargo «Arreglar la compilación del PR del pulido 2.3» (Jürgen, 30-nov-2026, noche)"
---

# Compilación del PR «Pulido 2.3» al mezclarse con 2.3

## Qué pasaba

El CI del PR «Pulido 2.3: títulos sin guion, fecha con texto grande, contraste y aviso con otra moneda» falló en
«Build for testing» sobre la mezcla con 2.3: `AsistentePresupuestoView.swift:153`, el `ForEach` de la rejilla de
categorías pedía que `Category` fuera `Identifiable`. Las pruebas no llegaron a correr y el auto-merge quedó parado.

## Qué se midió

- **2.3 sola compila en el CI**: su última corrida, sobre el mismo commit que la base del PR, salió verde con esa misma
  línea.
- El PR no toca `AsistentePresupuestoView`, `Category` ni `TutorialSelectableTile`, y no declara ningún tipo
  `Category`.
- El CI usa Xcode 27.1; la Mini solo tiene 27.2, así que el error **no se puede reproducir aquí**.
- Es la segunda vez: el 29-nov salió el mismo error en `FirstBudgetFlowView`, también dentro de una `LazyVGrid` de
  `TutorialSelectableTile` (`tickets/done/2026-11-29-arreglo-pr-1235-compilacion.md`). Los `ForEach` sobre `[Category]`
  fuera de una rejilla compilan en el CI sin `id:`.

## Arreglo

Una línea: `ForEach(categorias, id: \.persistentModelID)`. Es el mismo `id` que da `Identifiable` en un `@Model`, así
que la pantalla se comporta igual, y el `ForEach` ya no depende de que el compilador infiera esa conformidad. Es el
mismo arreglo del 29-nov. El otro `ForEach(elegidas)` del mismo fichero no está en una rejilla, el CI no lo marcó y se
deja como está.

## Pruebas

- `build-for-testing` en local sobre la rama rebaseada: ver el cuerpo del PR.
- El CI del PR es la prueba de verdad, porque es el único sitio con Xcode 27.1.

## Si vuelve a salir

Tercera vez = patrón: cualquier `ForEach` sobre `[Category]` dentro de una `LazyVGrid` lleva `id: \.persistentModelID`,
y conviene instalar Xcode 27.1 en una máquina o subir el CI a 27.2 para compilar en local lo mismo que el CI.
