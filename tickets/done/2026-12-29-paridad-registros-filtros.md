---
id: 2026-12-29-paridad-registros-filtros
status: done
priority: high
area: "web, app, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Records/RecordsFiltersView.swift
  - Yala/Services/FilterService.swift
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/Panel.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/client/app/RegistrosFiltros.tsx
  - webapp/src/client/app/Reportes.tsx
  - webapp/src/client/app/preferencias.ts
  - webapp/src/worker/lecturas/registros.ts
---
# Paridad app y web: Registros: los mismos filtros

**Qué gana la persona.** Una categoría entera, transferencias y tildes filtran igual, y el filtro te sigue entre pantallas.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-registros-filtros`: ahí está cada diferencia con su captura.

## Arreglos

### Filtrar por una categoría entera da cifras distintas si tiene subcategorías ocultas (REG-05, alta)

- **En el iPhone:** En Filtros, elegir la categoría marca solo sus subcategorías visibles: quedan fuera los registros de una subcategoría oculta y los que no tienen subcategoría.
- **En la web:** Elegir la categoría trae todos sus registros.
- **Ejemplo, y prueba de cierre:** Comida con S/ 100.00 en Restaurantes y S/ 30.00 en Snacks, que está oculta: con «Comida» la app suma S/ 100.00 y la web, S/ 130.00.
- **Arreglo:** Decidir una sola regla. La de la web parece la correcta: la app debería incluir lo oculto al elegir la categoría entera.
- **Nota:** Leído en las dos implementaciones, no ejecutado. Al llegar desde una gráfica la app sí filtra por la categoría entera, así que dentro de la app hay dos resultados.
- **Código iPhone:** `Yala/App/Views/Records/RecordsFiltersView.swift:449`, `Yala/Services/FilterService.swift:288`
- **Código Web:** `webapp/src/worker/lecturas/registros.ts:190`, `webapp/src/client/app/RegistrosFiltros.tsx:257`

### Con «Gastos» o «Ingresos», la app enseña también las transferencias y la web no (REG-24, media)

- **En el iPhone:** Al filtrar por gastos o ingresos siguen saliendo las transferencias y los ajustes de ese lado.
- **En la web:** Salen solo gastos o solo ingresos.
- **Ejemplo, y prueba de cierre:** Un gasto de S/ 26.00 y una transferencia de S/ 500.00: con «Gastos» la app lista 2 registros y la web, 1. El total es S/ 26.00 en las dos.
- **Arreglo:** La de la web parece la regla correcta: corregirlo en la app.
- **Nota:** También pasa en la app con «Solo gastos». No afecta a los totales, sí a la lista y al número de registros.
- **Código iPhone:** `Yala/Services/FilterService.swift:305`, `Yala/Services/FilterService.swift:323`, `Yala/Services/TransferPairFactory.swift:47`
- **Código Web:** `webapp/src/worker/lecturas/registros.ts:227`, `webapp/src/worker/lecturas/registros.ts:233`

### Los filtros no se comparten entre pantallas en la web (REG-23, media)

- **En el iPhone:** Los filtros y el período son los mismos en el Panel, Registros y Estadísticas mientras usas la app.
- **En la web:** Cada pantalla tiene los suyos.
- **Ejemplo, y prueba de cierre:** Filtrar por la cuenta BCP en Registros y abrir Estadísticas: la app sigue en BCP; la web enseña todas las cuentas.
- **Arreglo:** Decidir si en la web conviene. Si sí, guardar los filtros en la sesión y leerlos en las tres pantallas.
- **Nota:** En la web los enlaces guardan los filtros, así que puede quedarse así a propósito.
- **Código iPhone:** `Yala/App/ViewModels/RecordsViewModel.swift:27`, `Yala/App/Views/Records/Components/RecordsQuickFilterBar.swift:5`, `Yala/App/Views/Reports/FinancialReportView.swift:481`, `Yala/App/Views/Statistics/InsightsTabView.swift:239`
- **Código Web:** `webapp/src/client/app/Registros.tsx:223`, `webapp/src/client/app/Estadisticas.tsx:393`, `webapp/src/client/app/Reportes.tsx:103`, `webapp/src/client/app/preferencias.ts:98`

### Falta el buscador de categorías dentro de Filtros en la web (REG-28, baja)

- **En el iPhone:** Un campo busca categorías y subcategorías por nombre.
- **En la web:** Hay que recorrer la lista y desplegar cada categoría.
- **Arreglo:** Campo de búsqueda encima de la lista.
- **Código iPhone:** `Yala/App/Views/Records/RecordsFiltersView.swift:316`
- **Código Web:** `webapp/src/client/app/RegistrosFiltros.tsx:394`

### «Limpiar» de la hoja de Filtros hace cosas distintas (REG-29, baja)

- **En el iPhone:** «Limpiar filtros» los quita, aplica y cierra la hoja.
- **En la web:** «Limpiar» solo vacía la hoja; hay que tocar «Aplicar».
- **Arreglo:** Quitar, aplicar y cerrar de una vez, y llamarlo «Limpiar filtros».
- **Código iPhone:** `Yala/App/Views/Records/RecordsFiltersView.swift:207`
- **Código Web:** `webapp/src/client/app/RegistrosFiltros.tsx:427`

### La web cierra Filtros sin avisar de los cambios (REG-30, baja)

- **En el iPhone:** Si cierras con cambios sin aplicar pregunta «¿Descartar los filtros?».
- **En la web:** Se cierra y se pierden sin preguntar.
- **Arreglo:** Preguntar solo si hay cambios sin aplicar.
- **Código iPhone:** `Yala/App/Views/Records/RecordsFiltersView.swift:94`
- **Código Web:** `webapp/src/client/app/RegistrosFiltros.tsx:347`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-864)

- **REG-05.** Regla única: la categoría entera es todo lo suyo. En la app, «Más filtros» guarda la categoría y no sus subcategorías visibles:
  «Comida» suma S/ 130.00 en los dos lados, y entra también lo que no tiene subcategoría. Ocultar una categoría entera funciona igual.
- **REG-24.** En la app, «Gastos», «Ingresos» y «Solo gastos» ya no enseñan transferencias, ajustes ni saldos iniciales.
- **REG-23.** En la web, el período y los filtros elegidos en el Panel, Registros o Estadísticas siguen puestos al entrar en las otras.
  Reportes comparte solo el período, porque su Comparativa no filtra.
- **REG-28.** La hoja de Filtros busca categorías y subcategorías por nombre.
- **REG-29.** «Limpiar filtros» los quita, aplica y cierra. **REG-30.** Cerrar con cambios pregunta «¿Descartar los filtros?». Las dos, en las
  tres hojas de filtros de la web.
- **Aplazado por Jürgen (29-dic, 19:50):** qué pasa al tocar una gráfica o sus filas y leyendas en Panel, Distribución y Estadísticas. No se
  tocó: lo que abre una gráfica no se comparte entre pantallas.
