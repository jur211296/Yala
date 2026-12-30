---
id: 2026-12-29-paridad-categorias-y-etiquetas-2
status: done
priority: medium
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - shared-core/src/toolCore.ts
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/i18n/areas/ajustes.ts
  - webapp/src/worker/escrituraCatalogos.ts
  - webapp/src/worker/lecturas/catalogos.ts
  - webapp/supabase/web6_01_escritura_personal.sql
---
# Paridad app y web: Categorías y etiquetas completas (2 de 2)

**Qué gana la persona.** Eliminar categorías y etiquetas, con el mismo orden y el mismo color que en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-categorias-y-etiquetas-2`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### La app exige una subcategoría y la web no (CTA-54, media)

- **En el iPhone:** No guarda una categoría nueva sin al menos una subcategoría.
- **En la web:** La crea vacía.
- **Ejemplo, y prueba de cierre:** «Mascotas» creada en la web sin subcategorías: en la app se elige una subcategoría al registrar, así que no hay nada que elegir dentro.
- **Arreglo:** Pedir la primera subcategoría al crear en la web.
- **Código iPhone:** `Yala/App/ViewModels/CategoryDetailViewModel.swift:172`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:515`

### Las categorías que Yala usa para tus grupos se pueden editar y ocultar en la web (CTA-55, media)

- **En el iPhone:** Van en «Sistema», solo para ver.
- **En la web:** Salen entre las demás con lápiz: se les puede cambiar el nombre, el color y ocultarlas.
- **Ejemplo, y prueba de cierre:** Renombrar «Grupos» en la web: la nube lo acepta; en la app no se puede ni abrir.
- **Arreglo:** Marcar las de sistema en la lectura, ponerlas aparte y rechazar su edición en la nube.
- **Código iPhone:** `Yala/App/ViewModels/CategoriesSettingsListViewModel.swift:64`, `Yala/App/Views/Settings/CategoriesSettingsListView.swift:256`
- **Código Web:** `webapp/src/worker/lecturas/catalogos.ts:66`, `shared-core/src/toolCore.ts:392`, `webapp/supabase/web6_01_escritura_personal.sql:785`

### Cambiar el color de una categoría en la web no cambia el de sus subcategorías (CTA-56, media)

- **En el iPhone:** Las subcategorías toman siempre el color de su categoría.
- **En la web:** Solo cambia la categoría; las subcategorías conservan el color viejo.
- **Ejemplo, y prueba de cierre:** Comida pasa de naranja a verde en la web: Restaurantes y Café siguen naranjas en la lista.
- **Arreglo:** Escribir también el color de sus subcategorías al guardar.
- **Código iPhone:** `Yala/App/ViewModels/CategoryDetailViewModel.swift:183`
- **Código Web:** `webapp/src/worker/escrituraCatalogos.ts:449`, `webapp/src/client/app/ajustes/Listas.tsx:243`

### No se puede eliminar una etiqueta en la web (CTA-63, media)

- **En el iPhone:** «Eliminar», y dice cuántos registros la usan.
- **En la web:** Solo se puede desactivar.
- **Arreglo:** Añadir «Eliminar» con el número de registros.
- **Código iPhone:** `Yala/App/Views/Tags/TagFormView.swift:107`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:629`

### La web acepta nombres de etiqueta de 60 letras y la app de 20 (CTA-65, baja)

- **En el iPhone:** Máximo 20, con contador.
- **En la web:** Máximo 60, sin contador.
- **Ejemplo, y prueba de cierre:** «Vacaciones familiares en Cusco 2026» se crea en la web; en la app, para editar esa etiqueta hay que acortarla a 20.
- **Arreglo:** Poner el máximo de 20 en la página y en el servidor.
- **Código iPhone:** `Yala/App/Logic/CuentasCategoriasLote09Logic.swift:52`, `Yala/App/ViewModels/TagFormViewModel.swift:121`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:648`, `webapp/supabase/web6_01_escritura_personal.sql:848`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-848)

- **CTA-54.** «Mascotas» no se crea en la web sin su primera subcategoría; las dos se guardan juntas.
- **CTA-55.** «Grupos» y las demás de sistema van aparte, en «Sistema», solo para ver. La nube rechaza renombrarlas, ocultarlas u ordenarlas.
- **CTA-56.** Cambiar el color de Comida cambia también el de Restaurantes y Café.
- **CTA-63.** Editar una etiqueta trae «Eliminar», y dice de cuántos registros se quita. Los registros se quedan.
- **CTA-65.** El nombre de una etiqueta llega a 20 letras, con contador desde las 15, en la página, en el servidor y en la nube. Se cuentan como en el iPhone: un emoji es una.

La nube: `webapp/supabase/web9_08_paridad_categorias.sql` (no se tocó web6_01). Pruebas: `webapp/test/paridad2-categorias/`.
