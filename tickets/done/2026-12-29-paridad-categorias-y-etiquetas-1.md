---
id: 2026-12-29-paridad-categorias-y-etiquetas-1
status: done
priority: medium
area: "web, app, accounts"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/ViewModels/CategoriesSettingsListViewModel.swift
  - Yala/App/ViewModels/SubcategorySelectorViewModel.swift
  - Yala/App/Views/Categories/SubcategoryDetailView.swift
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/i18n/areas/ajustes.ts
  - webapp/src/worker/escrituraCatalogos.ts
  - webapp/supabase/web6_01_escritura_personal.sql
---
# Paridad app y web: Categorías y etiquetas completas (1 de 2)

**Qué gana la persona.** Eliminar categorías y etiquetas, con el mismo orden y el mismo color que en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-categorias-y-etiquetas-1`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### No se pueden eliminar categorías ni subcategorías en la web (CTA-51, media)

- **En el iPhone:** «Eliminar». Si tiene registros, ofrece ocultarla o mover sus registros a otra.
- **En la web:** Solo se puede ocultar.
- **Arreglo:** Añadir «Eliminar» con mover registros y una función nueva en la nube.
- **Código iPhone:** `Yala/App/Views/Categories/CategoryDetailView.swift:292`, `Yala/App/Views/Categories/CategoryMoveRecordsSheet.swift:35`, `Yala/App/Views/Categories/SubcategoryTransferSheet.swift:12`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:515`, `webapp/src/client/app/ajustes/Listas.tsx:580`

### El orden que pones en la web no es el del iPhone, y la app lo deshace (CTA-52, media)

- **En el iPhone:** Ajustes lista las categorías por nombre. Al registrar, las categorías siguen el orden guardado, pero las subcategorías van siempre por nombre. Guardar una subcategoría las reordena todas por nombre.
- **En la web:** «Ordenar» con flechas, y dice que el orden «es el mismo de Apuntar y del iPhone».
- **Ejemplo, y prueba de cierre:** Pones Restaurantes antes que Café en la web: la app sigue con Café primero y, al editar una de las dos allí, también se deshace en la web.
- **Arreglo:** Que la app respete el orden y deje cambiarlo, o quitar «Ordenar» en la web y corregir el texto.
- **Código iPhone:** `Yala/App/ViewModels/CategoriesSettingsListViewModel.swift:49`, `Yala/App/ViewModels/SubcategorySelectorViewModel.swift:72`, `Yala/App/Views/Categories/SubcategoryDetailView.swift:405`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:198`, `webapp/src/client/i18n/areas/ajustes.ts:28`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-848)

- **CTA-51.** Editar una categoría o subcategoría trae «Eliminar». Vacía, se confirma y ya. Con registros, una categoría se oculta o pasa entera a otra subcategoría; de una subcategoría se mueven sus registros a otra o a «Sin asignar», o se eliminan con una segunda confirmación. «Grupos», y las que guardan los ajustes de saldo o las transferencias, no se eliminan. Los registros de grupos y las transferencias solo se mueven.
- **CTA-52.** El iPhone respeta el orden guardado en Ajustes y al registrar: Restaurantes antes que Café se queda así en los dos lados. En «Editar» se arrastra. Guardar una subcategoría ya no reordena a las demás y una nueva va al final. «Ordenar» se queda en la web y su texto ya es cierto.

La nube: `webapp/supabase/web9_08_paridad_categorias.sql` (no se tocó web6_01). Pruebas: `webapp/test/paridad2-categorias/` y `YalaTests/Paridad2Categorias/`.
