---
id: 2026-12-29-paridad-buscar
status: done
priority: medium
area: "web, app, panel, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Commands/YalaCommands.swift
  - Yala/App/Views/Transactions/NewTransactionView.swift
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/Busqueda.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/client/app/Shell.tsx
  - webapp/src/worker/lecturas/registros.ts
---
# Paridad app y web: Buscar: por campo y con acciones

**Qué gana la persona.** Eliges dónde buscar, editas desde el resultado y un presupuesto abre el suyo.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-buscar`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿Qué abre ⌘K? Recomendación: la búsqueda en los dos, que es lo que hace ⌘K en casi todas las apps.

## Arreglos

### La búsqueda de la web no deja elegir en qué campo buscar (REG-38, media)

- **En el iPhone:** Chips Todo, Nota, Categoría, Subcategoría, Cuenta, Necesidad y Etiqueta.
- **En la web:** Busca siempre en todos a la vez, y no en la necesidad.
- **Ejemplo, y prueba de cierre:** Buscar «esencial»: la app encuentra los registros con esa necesidad; la web, ninguno.
- **Arreglo:** Añadir la necesidad a la búsqueda y los chips de campo en la lista.
- **Código iPhone:** `Yala/App/Views/Search/GlobalSearchView.swift:142`, `Yala/App/Views/Search/GlobalSearchView.swift:377`
- **Código Web:** `webapp/src/client/app/Busqueda.tsx:211`, `webapp/src/worker/lecturas/registros.ts:245`

### Desde la búsqueda de la web no se puede editar ni eliminar (REG-39, media)

- **En el iPhone:** El registro encontrado se abre con Editar, Duplicar y Eliminar.
- **En la web:** Se abre solo para mirar.
- **Arreglo:** Enseñar las mismas acciones que en Registros.
- **Código iPhone:** `Yala/App/Views/Search/GlobalSearchView.swift:203`
- **Código Web:** `webapp/src/client/app/Busqueda.tsx:317`, `webapp/src/client/app/FilaRegistro.tsx:232`

### La búsqueda enseña menos registros en la web (REG-40, baja)

- **En el iPhone:** Desde la primera letra, 20 resultados agrupados por día y «Ver todos» los despliega ahí mismo.
- **En la web:** Desde la segunda letra, 5 registros; «Ver todos» lleva a Registros.
- **Arreglo:** Subir a 10 y agrupar por día. El límite de dos letras puede quedarse.
- **Código iPhone:** `Yala/App/Views/Search/GlobalSearchView.swift:419`, `Yala/App/Views/Search/GlobalSearchView.swift:310`
- **Código Web:** `webapp/src/client/app/Busqueda.tsx:86`, `webapp/src/client/app/Busqueda.tsx:133`, `webapp/src/client/app/Busqueda.tsx:227`

### Elegir un presupuesto en la búsqueda de la web no abre ese presupuesto (REG-42, baja)

- **En el iPhone:** No busca presupuestos.
- **En la web:** Lleva a la lista de Presupuestos, no al que elegiste.
- **Ejemplo, y prueba de cierre:** Elegir «Comida» en ⌘K: se abre la lista entera.
- **Arreglo:** Abrir el detalle del presupuesto elegido.
- **Nota:** Error propio de la web, señalado el 17-dic y todavía abierto.
- **Código iPhone:** `Yala/App/Views/Search/GlobalSearchView.swift:160`, `Yala/App/Views/Planning/BudgetsListView.swift:159`
- **Código Web:** `webapp/src/client/app/Busqueda.tsx:209`

### La web tiene menos atajos y ⌘K hace otra cosa (PANEL-42, baja)

- **En el iPhone:** En iPad y Mac: ⌘N registro, ⇧⌘N gasto de grupo, ⌘F buscar, ⌘K Yala IA, ⌘1 a ⌘9 secciones, ⌘E editar, ⌘Z deshacer y ⌘, Ajustes.
- **En la web:** N para nuevo registro y ⌘K para buscar.
- **Ejemplo, y prueba de cierre:** ⌘K abre Yala IA en la app y la búsqueda en la web.
- **Arreglo:** Decidir qué abre ⌘K en los dos, y añadir en la web los que el navegador no reserva.
- **Nota:** El navegador se queda con ⌘N y ⌘1 a ⌘9.
- **Código iPhone:** `Yala/App/Commands/YalaCommands.swift:100`, `Yala/App/Commands/YalaCommands.swift:71`, `Yala/App/Views/Records/RecordsStandaloneView.swift:191`, `Yala/App/Views/Transactions/NewTransactionView.swift:895-903`
- **Código Web:** `webapp/src/client/app/Shell.tsx:410`, `webapp/src/client/app/Shell.tsx:469`, `webapp/src/client/app/Registros.tsx:184`, `webapp/src/client/app/Shell.tsx:461-481`, `webapp/src/client/app/Apuntar.tsx:454-460`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-864)

- **REG-38.** Chips Todo, Nota, Categoría, Subcategoría, Cuenta, Necesidad y Etiqueta en ⌘K y en Registros. «esencial» encuentra los
  registros con esa necesidad; para que «Todo» dé lo mismo en los dos lados, en la app también la mira.
- **REG-39.** Un resultado se abre con las acciones de Registros. Al eliminar sale «Deshacer» al pie de los resultados.
- **REG-40.** Diez registros agrupados por día. El mínimo de dos letras se queda.
- **REG-42.** Elegir un presupuesto abre el suyo.
- **PANEL-42.** ⌘K abre la búsqueda en los dos lados (decisión de Jürgen). En la app, ⌘F sigue abriéndola y Yala IA pasa a ⇧⌘K. En la web:
  G gasto de grupo, I Yala IA, E editar, 1 a 9 secciones, «,» Ajustes y ⌘Z para deshacer, además de la N que ya había.
