---
id: 2026-12-05-tirones-2-3-1-6-registros-por-tramos
status: done
priority: medium
area: "records, performance"
created: 2026-12-05
updated: 2026-12-05
card: tablero-tirones-2-3-1-6-entrar-a-registros-en-me-v5hp
source: "tirones de 2.3.1 · 6 (sigue al PR de «Registros: entrar y cambiar de período sin congelarse»)"
---

# Entrar a Registros sin congelarse: cargar por tramos

Entrar en Registros leía todos los movimientos de una vez dentro del `onAppear`
(`DetailContainerViewModel.setContext` → `loadData`, ~91 ms en el iPhone 14 con 3.100 registros), pegado al montaje de
la página.

## Hecho

- Registros ata el contexto al aparecer sin leer nada y carga en la tarea de la aparición, por tramos de 750 que ceden
  el hilo antes de cada uno (`DetailContainerViewModel.loadDataInSlices`, la lectura del Panel). La recarga por
  `dataVersion` también. Cortada, no publica nada y queda pendiente. Estadísticas sigue con la lectura de una vez.
- Medido en el iPhone 14 (Yala Dev Release-Dev, `-uitest -uitest-seed-volumen`, mismo guion por coordenadas): microhang
  al entrar de 404 y 502 ms a 372 y 310 ms. Volver a Registros desde el Panel y cambiar de período: sin cambio.

## Medido y descartado

- **Lista plana** (un solo `ForEach` por mes) y **títulos de mes y menú guardados**: sin efecto medible («Todo el
  tiempo» 523 → 535 ms de hilo; volver 344 → 356 ms; `monthTitle`/`DateFormatter` no salen en la traza). Lo caro de
  entrar y volver es SwiftUI armando la página y sus filas visibles (~300-340 ms sin código de Yala en las muestras), no
  recorrer la lista. No entró.

## Queda (propuesta)

- Volver a Registros rehace la pasada de filtros entera (~165 ms en tramos) aunque nada haya cambiado: una firma de
  entradas evitaría la pasada.
- Lo que monta SwiftUI al entrar y volver (~300 ms): medirlo con el instrumento de SwiftUI (cuerpos y actualizaciones
  por vista) para ver qué piezas de la página pesan.
- Volver al Panel tras «Todo el tiempo» en Registros: ~2,9 s de hilo principal y un tramo de 1,8-2,0 s (el Panel
  recalcula por el período compartido).
