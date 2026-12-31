---
id: 2026-12-29-paridad-categorias-remates
status: done
priority: low
area: "web, app, accounts"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Services/AppPreferences.swift
  - Yala/App/ViewModels/CategoryDetailViewModel.swift
  - Yala/App/Views/Categories/SubcategoryDetailView.swift
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/app/formulario.tsx
  - webapp/src/client/app/simbolos.ts
  - webapp/src/client/i18n/areas/ajustes.ts
  - webapp/src/worker/lecturas/catalogos.ts
---
# Paridad app y web: Categorías: íconos y explicaciones

**Qué gana la persona.** Los mismos íconos, colores y ayudas al crear una categoría o una etiqueta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-categorias-remates`: ahí está cada diferencia con su captura.

## Arreglos

### La web ofrece 36 íconos y la app 187 (CTA-57, baja)

- **En el iPhone:** 187 íconos en 23 grupos.
- **En la web:** 36 íconos sin grupos.
- **Ejemplo, y prueba de cierre:** Una categoría con un ícono de la app que no está entre los 36: se conserva si no lo cambias, pero no se puede volver a elegir.
- **Arreglo:** Ampliar la lista con los de la app, por grupos.
- **Código iPhone:** `Yala/App/Views/Shared/IconColorPickerSheet.swift:75`
- **Código Web:** `webapp/src/client/app/formulario.tsx:26`

### La app deja repetir el nombre y la web no (CTA-58, baja)

- **En el iPhone:** Se pueden guardar dos categorías o subcategorías con el mismo nombre.
- **En la web:** «Ya hay una con ese nombre».
- **Arreglo:** Avisar también en la app.
- **Código iPhone:** `Yala/App/ViewModels/CategoryDetailViewModel.swift:166`, `Yala/App/Views/Categories/SubcategoryDetailView.swift:360`
- **Código Web:** `webapp/src/worker/escrituraCatalogos.ts:445`, `webapp/src/client/i18n/areas/ajustes.ts:51`

### La app explica cada necesidad y la web solo da el nombre (CTA-59, baja)

- **En el iPhone:** Cada opción lleva su descripción.
- **En la web:** Una lista con cuatro nombres.
- **Arreglo:** Añadir la explicación bajo el selector.
- **Código iPhone:** `Yala/App/Views/Categories/SubcategoryNeedSelectorView.swift:11`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:610`

### El interruptor para dejar de usar una categoría está al revés (CTA-60, baja)

- **En el iPhone:** «Usar al registrar», encendido por defecto.
- **En la web:** «Ocultar», apagado por defecto.
- **Arreglo:** Usar «Usar al registrar» y su explicación.
- **Código iPhone:** `Yala/App/Views/Categories/CategoryDetailView.swift:260`, `Yala/Resources/es.lproj/Localizable.strings:7205`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:571`, `webapp/src/client/i18n/areas/ajustes.ts:36`

### El orden de tus etiquetas solo se cambia en la app y no llega a la web (CTA-64, baja)

- **En el iPhone:** Se arrastran para ordenarlas; el orden se queda en ese iPhone.
- **En la web:** Siempre por nombre.
- **Arreglo:** Guardar el orden en la cuenta y leerlo en la web.
- **Código iPhone:** `Yala/App/Views/Settings/TagsSettingsListView.swift:119`, `Yala/App/Services/AppPreferences.swift:211`
- **Código Web:** `webapp/src/worker/lecturas/catalogos.ts:56`, `webapp/src/client/i18n/areas/ajustes.ts:29`

### Una etiqueta nueva sale siempre morada en la web (CTA-66, baja)

- **En el iPhone:** Propone el siguiente color que no usas, con paleta de etiquetas y color propio.
- **En la web:** Siempre el mismo morado, con la paleta general.
- **Ejemplo, y prueba de cierre:** Tres etiquetas seguidas sin tocar el color: tres colores en la app, el mismo en la web.
- **Arreglo:** Proponer el siguiente color libre con la paleta de la app.
- **Código iPhone:** `Yala/App/ViewModels/TagFormViewModel.swift:69`, `Yala/Models/Tag.swift:47`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:630`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (30-dic-2026, YAL-871)

Los seis arreglos están hechos. La paleta de las categorías ya venía de YAL-869; lo demás es de aquí.

- **CTA-57:** la web ofrece los 187 íconos de la app, en sus grupos. Son 22, no 23 (contados en `IconColorPickerSheet.swift`). El grupo de hojas y
  árboles se llamaba «Necesidad» en la app por error: ahora es «Naturaleza» en los dos lados.
- **CTA-58:** la app avisa «Ya hay una con ese nombre.» y no deja guardar, como la web. Dos que ya eran iguales se pueden seguir editando mientras
  no se toque el nombre, en los dos lados.
- **CTA-59:** bajo el selector de necesidad, qué es la elegida y para qué sirve.
- **CTA-60:** «Usar al registrar», encendido por defecto, con la explicación de la app.
- **CTA-64:** el orden de las etiquetas viaja en la cuenta (`tagsSortOrderNames`), la web lo lee y también lo cambia (`web9_25`). El que ya tenía
  el iPhone sube una vez.
- **CTA-66:** una etiqueta nueva propone el siguiente color libre de la paleta de la app. Tres seguidas, tres colores.

Pruebas: `webapp/test/paridad3-metas-categorias/`, `YalaTests/Paridad3MetasCategorias/` y `YalaUITests/Paridad3MetasCategorias/`. Capturas:
`capturas/2026-12-30-paridad3-metas-categorias/`.
