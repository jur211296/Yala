---
id: 2026-12-29-paridad-a-la-app-cuentas-y-planes-1
status: backlog
priority: medium
area: "app, accounts"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/Conciliador/ConciliadorModelo.swift
  - Yala/App/ViewModels/CategoriesSettingsListViewModel.swift
  - Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift
  - Yala/App/Views/Categories/CategoryDetailView.swift
  - Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift
  - Yala/App/Views/Tags/TagFormView.swift
---
# Paridad app y web: ¿Lo llevamos al iPhone? Cuentas y planificación (1 de 3)

**Qué gana la persona.** Hoy solo en la web: el total de tus presupuestos, el costo de tus suscripciones, abrir los registros de una cuenta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-cuentas-y-planes-1`: ahí está cada diferencia con su captura.

## Qué se llevó y qué falta (YAL-888, 31-dic-2026)

| Diferencia | Estado |
|---|---|
| CTA-40 | **Hecha.** Tocar un registro de la hoja de la cuenta lo abre; «Ver todos los registros» lleva a Registros con esa cuenta y el período de la hoja. |
| CTA-42 | **Hecha.** La hoja enseña «TREA» y, en un depósito a plazo, cuándo vence. Se siguen editando en Metas. |
| CTA-53 | **Hecha.** «Nueva categoría» pregunta Gasto o Ingreso; después no se cambia, como en la web. |
| CTA-61 | **Hecha.** «Ver en Registros» en el detalle de una categoría y de una etiqueta, de todo el tiempo. |
| CTA-11 | **Espera la decisión de Jürgen.** Propuesta con dos opciones y la de no llevarla (recomendada): https://claude.ai/artifact/6MM2ofPMtFy7c1UR6rrRuW |

El ticket sigue en `backlog` solo por CTA-11.

## Arreglos

### Pegar el texto del estado de cuenta solo existe en la web (CTA-11, baja)

- **En el iPhone:** Solo PDF o fotos.
- **En la web:** Botón «Pegar el texto» y «Comparar».
- **Arreglo:** Decidir si la app también lo ofrece.
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift:47`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:358`

### En la app, los registros de una cuenta no se abren desde su detalle (CTA-40, baja)

- **En el iPhone:** «Tus gastos más grandes» y «Últimos registros» se ven, pero no se tocan; hay un botón para filtrar por esa cuenta.
- **En la web:** Cada fila abre el registro y hay «Ver todos los registros».
- **Arreglo:** Abrir el registro al tocarlo y añadir «Ver todos los registros» en la app.
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift:507`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:487`, `webapp/src/client/app/CuentaDetalle.tsx:495`

### El interés y el vencimiento de un ahorro se ven en el detalle de la web y no en el de la app (CTA-42, baja)

- **En el iPhone:** Se ven y se editan solo desde Metas.
- **En la web:** La cuenta dice TREA, «Depósito a plazo» y cuándo vence, sin poder editarlos ahí.
- **Ejemplo, y prueba de cierre:** Ahorro a plazo al 7 % que vence el 15 de marzo: en la web sale al abrir la cuenta; en la app hay que ir a Metas.
- **Arreglo:** Añadir la línea de TREA y vencimiento a la hoja de la app.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetaHojas.swift:449`, `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift:124`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:463`

### Una categoría de ingreso solo se puede crear en la web (CTA-53, media)

- **En el iPhone:** «+» crea siempre una categoría de gasto.
- **En la web:** Se elige Gasto o Ingreso al crear.
- **Arreglo:** Añadir la opción de ingreso en la app.
- **Código iPhone:** `Yala/App/ViewModels/CategoriesSettingsListViewModel.swift:111`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:554`

### Desde la lista de categorías, solo la web lleva a sus registros (CTA-61, baja)

- **En el iPhone:** Tocar una categoría abre su edición.
- **En la web:** Tocar el nombre abre sus registros de todo el tiempo; el lápiz edita. En Etiquetas pasa igual.
- **Arreglo:** Añadir «Ver registros» en el detalle de la app.
- **Código iPhone:** `Yala/App/Views/Settings/CategoriesSettingsListView.swift:168`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:49`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
