---
id: 2026-12-29-paridad-estadisticas-filtros-y-toques-1
status: done
priority: medium
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/RegistrosFiltros.tsx
  - webapp/src/client/app/Reportes.tsx
  - webapp/src/client/app/estadisticas/Distribucion.tsx
  - webapp/src/client/app/estadisticas/Tendencias.tsx
  - webapp/src/worker/lecturas/comparativa.ts
  - webapp/src/worker/lecturas/estadisticas.ts
  - webapp/src/worker/lecturas/tendencias.ts
---
# Paridad app y web: Estadísticas: filtrar y tocar (1 de 2)

**Qué gana la persona.** Más filtros, tocar etiquetas y necesidades, y qué enseña el Resumen.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-filtros-y-toques-1`: ahí está cada diferencia con su captura.

## Arreglos

### La hoja de filtros de Estadísticas ofrece menos filtros (EST-21, media)

- **En el iPhone:** Cuentas, categorías y subcategorías con buscador, etiquetas, tipo, necesidad, moneda, importe mínimo y máximo, y texto de la nota. Con «Mostrar solo» y «Ocultar».
- **En la web:** Solo cuentas, etiquetas y necesidad. Una categoría se filtra desde su detalle, de una en una. No hay moneda, tipo, importe ni texto.
- **Ejemplo, y prueba de cierre:** Ver solo lo gastado en dólares, o solo Alimentación y Transporte juntas: se puede en la app y no en la web.
- **Arreglo:** Reutilizar la hoja de Registros web, que ya tiene casi todos, y ampliar filtroDe en el Worker.
- **Código iPhone:** `Yala/App/Views/Records/RecordsFiltersView.swift:234`, `Yala/App/Views/Records/RecordsFiltersView.swift:288`, `Yala/App/Views/Records/RecordsFiltersView.swift:480`, `Yala/App/Views/Records/RecordsFiltersView.swift:532`, `Yala/App/Views/Records/RecordsFiltersView.swift:593`, `Yala/App/Views/Records/RecordsFiltersView.swift:654`, `Yala/App/Views/Records/RecordsFiltersView.swift:724`, `Yala/App/Views/Records/RecordsFiltersView.swift:772`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:292-392`, `webapp/src/worker/lecturas/estadisticas.ts:91-113`

### «Ver solo» una categoría borra las demás del reparto (EST-22, media)

- **En el iPhone:** Con una categoría elegida, el reparto sigue entero y las demás se atenúan: el porcentaje es sobre todo tu gasto.
- **En la web:** Solo queda la elegida, y pasa a ser el 100 %.
- **Ejemplo, y prueba de cierre:** Hogar S/ 400 de S/ 1,000. Con «Ver solo Hogar»: la app mantiene Hogar 40 %; la web dice 100 % en la lista de categorías.
- **Arreglo:** Decidir: si se mantiene el recorte, decir en la web que el porcentaje es de lo filtrado.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:1453`, `Yala/App/Views/Statistics/CategoriesTabView.swift:2016`
- **Código Web:** `webapp/src/worker/lecturas/estadisticas.ts:110`, `webapp/src/client/app/Estadisticas.tsx:520`

### Falta «Por tarjeta · Por línea» para tarjetas con varias divisas (EST-25, media)

- **En el iPhone:** En «Por cuenta» se elige ver cada tarjeta entera o separada por divisa.
- **En la web:** La tarjeta siempre sale entera, en tu divisa principal.
- **Ejemplo, y prueba de cierre:** Visa con S/ 500 y US$ 100 (a 3.75): «Por línea» da S/ 500 y US$ 100; la web solo S/ 875.
- **Arreglo:** Añadir el selector cuando haya tarjetas con líneas y agrupar sin juntar.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:1212`, `Yala/App/Views/Reports/FinancialReportView.swift:310-316`, `Yala/App/Logic/AccountCardReportLogic.swift:14`
- **Código Web:** `webapp/src/worker/lecturas/tendencias.ts:462`, `webapp/src/worker/lecturas/comparativa.ts:210`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-875)

- **EST-21.** La hoja de filtros de Estadísticas es la de Registros: cuentas, categorías y subcategorías con buscador, etiquetas, tipo, necesidad, moneda, importe y nota, con «Mostrar solo» y «Ocultar». «Solo USD», o Alimentación y Transporte juntas, recortan las tres pestañas y dan lo mismo que Registros. Las transferencias no se ofrecen: aquí nunca suman.
- **EST-22. Aplazado por Jürgen (29-dic, 19:50).** No se cambió sobre qué total va el porcentaje al ver una sola categoría. Va con la propuesta que elija entre A, B y D.
- **EST-25.** «Por tarjeta · Por línea» en Tendencias (por cuenta) y en la Comparativa, solo si hay una tarjeta con varias divisas. Visa: ≈ S/ 875 entera; por línea, S/ 500 y US$ 100.

Pruebas: `webapp/test/paridad3-estadisticas-filtros/`.
