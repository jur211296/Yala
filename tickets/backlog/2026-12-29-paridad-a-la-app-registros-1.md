---
id: 2026-12-29-paridad-a-la-app-registros-1
status: backlog
priority: medium
area: "app, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/ViewModels/RecordsFiltersViewModel.swift
  - Yala/App/Views/Records/RecordsFiltersView.swift
  - Yala/App/Views/Records/TransactionDetailSheet.swift
  - Yala/App/Views/Search/GlobalSearchView.swift
  - Yala/Services/FilterService.swift
---
# Paridad app y web: ¿Lo llevamos al iPhone? Registros y captura (1 de 2)

**Qué gana la persona.** Hoy solo en la web: buscar dentro de Registros, filtrar transferencias, elegir columnas al importar, sumar en el monto.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-registros-1`: ahí está cada diferencia con su captura.

## Dónde está (30-dic-2026, YAL-887)

- **Hecho:** REG-25 («Transferencia» en Filtros), REG-26 (cuentas archivadas, categorías ocultas y etiquetas inactivas) y REG-46
  (hora, pago planificado, metas y «Sin categoría» en el detalle). Capturas del antes y el después en `capturas/YAL-887/`.
- **Propuesto, espera a Jürgen:** REG-37 (el total de lo encontrado en Buscar) y REG-41 (cuentas y categorías en Buscar). Las
  opciones, con mi recomendación: https://claude.ai/artifact/7xdgbNhnfAPvS4hXEvTr2Y (copia en
  `capturas/YAL-887/buscar-dos-decisiones.html`).
- **En otras sesiones:** importar eligiendo columnas y gasto por comercio.

**Antes de empezar, Jürgen decide:**

- ¿Qué de la web quieres también en el iPhone? Recomendación: empezar por importar eligiendo columnas y por el gasto por comercio, que son las que más resuelven.

## Arreglos

### La web tiene el tipo «Transferencia» en Filtros y la app no (REG-25, baja)

- **En el iPhone:** El tipo solo ofrece Ingreso y Gasto; para ver transferencias hay que filtrar por su subcategoría.
- **En la web:** El tipo ofrece Gastos, Ingresos y Transferencia.
- **Arreglo:** Añadir «Transferencia» al filtro de tipo de la app.
- **Código iPhone:** `Yala/App/Views/Records/RecordsFiltersView.swift:541`, `Yala/App/Models/RecordsModels.swift:16`
- **Código Web:** `webapp/src/client/app/RegistrosFiltros.tsx:132`

### La web deja filtrar por cuentas archivadas, categorías ocultas y etiquetas inactivas; la app no (REG-26, media)

- **En el iPhone:** La hoja de Filtros solo ofrece cuentas activas, subcategorías visibles y etiquetas activas.
- **En la web:** Ofrece también las cuentas archivadas (marcadas «Archivada»), las categorías ocultas y todas las etiquetas.
- **Ejemplo, y prueba de cierre:** Ver los registros de una cuenta archivada: en la web, un filtro; en la app no sale en la lista de cuentas.
- **Arreglo:** Ofrecer las archivadas al final de la lista también en la app.
- **Código iPhone:** `Yala/App/ViewModels/RecordsFiltersViewModel.swift:31`, `Yala/App/ViewModels/RecordsFiltersViewModel.swift:47`, `Yala/App/ViewModels/RecordsFiltersViewModel.swift:172`
- **Código Web:** `webapp/src/worker/lecturas/registros.ts:414`, `webapp/src/client/app/RegistrosFiltros.tsx:377`

### Buscar dentro de Registros existe en la web y no en la app (REG-37, baja)

- **En el iPhone:** Registros no tiene campo de buscar: se busca en la pestaña Buscar, sin sumar nada.
- **En la web:** Un campo «Buscar» filtra la lista, el resumen y lo que se exporta.
- **Ejemplo, y prueba de cierre:** Escribir «uber» en Registros de la web dice cuánto suma; en la app, Buscar enseña los registros sin total.
- **Arreglo:** La app lo quitó a propósito el 20-nov. Valorar enseñar el total en Buscar.
- **Nota:** Decisión de producto: no encolar sin preguntar.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordsListSearchField.swift:1`, `Yala/App/Views/Search/GlobalSearchView.swift:115`
- **Código Web:** `webapp/src/client/app/Registros.tsx:611`

### La web encuentra secciones, cuentas, categorías y presupuestos; la app solo registros (REG-41, media)

- **En el iPhone:** Buscar solo mira registros. Sin texto enseña los últimos.
- **En la web:** ⌘K abre también secciones, cuentas, categorías y presupuestos, y guarda lo último que buscaste y abriste.
- **Arreglo:** Añadir cuentas y categorías a Buscar en la app.
- **Código iPhone:** `Yala/App/Views/Search/GlobalSearchView.swift:160`
- **Código Web:** `webapp/src/client/app/Busqueda.tsx:152`, `webapp/src/client/app/Busqueda.tsx:166`, `webapp/src/client/app/Busqueda.tsx:175`, `webapp/src/client/app/Busqueda.tsx:193`

### El detalle de la web tiene más datos que el de la app (REG-46, baja)

- **En el iPhone:** La fecha va sin hora; «Pagos planificados» no dice cuál; no salen las metas; sin categoría, la fila no aparece.
- **En la web:** Fecha con hora, nombre del pago planificado, metas a las que aporta y «Sin categoría».
- **Arreglo:** Añadir hora, nombre del pago y metas al detalle de la app.
- **Código iPhone:** `Yala/App/Views/Records/TransactionDetailSheet.swift:563`, `Yala/App/Views/Records/TransactionDetailSheet.swift:659`, `Yala/App/Views/Records/TransactionDetailSheet.swift:624`
- **Código Web:** `webapp/src/client/app/FilaRegistro.tsx:157`, `webapp/src/client/app/FilaRegistro.tsx:199`, `webapp/src/client/app/FilaRegistro.tsx:200`, `webapp/src/client/app/FilaRegistro.tsx:168`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
