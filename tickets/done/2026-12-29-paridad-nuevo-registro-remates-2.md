---
id: 2026-12-29-paridad-nuevo-registro-remates-2
status: done
priority: low
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/apuntar/SelectorCategoria.tsx
  - webapp/src/client/i18n/areas/apuntar.ts
---
# Paridad app y web: Nuevo registro: avisos y atajos (2 de 2)

**Qué gana la persona.** Pregunta antes de perder lo escrito, dice qué falta y entiende palabras del día a día.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-nuevo-registro-remates-2`: ahí está cada diferencia con su captura.

## Arreglos

### Buscar una categoría con palabras del día a día solo funciona en la app (NUEVO-25, baja)

- **En el iPhone:** El buscador entiende palabras comunes además del nombre de la categoría.
- **En la web:** Solo busca por el nombre de la categoría o subcategoría.
- **Arreglo:** Llevar la lista de palabras de la app al buscador web.
- **Código iPhone:** `Yala/App/Views/Transactions/SubcategorySelectorSheet.swift:24-32`
- **Código Web:** `webapp/src/client/app/apuntar/SelectorCategoria.tsx:39-43`

### La web no avisa qué falta antes de tocar «Guardar» (NUEVO-28, baja)

- **En el iPhone:** Una línea dice «Para guardar, falta…» y el botón está apagado.
- **En la web:** El botón está activo y el error sale después de tocarlo, de uno en uno.
- **Arreglo:** Mostrar la misma línea en la web.
- **Código iPhone:** `Yala/App/ViewModels/NewTransactionViewModel.swift:587-597`, `Yala/App/Views/Transactions/NewTransactionView.swift:2851-2863`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:351-377`, `webapp/src/client/app/Apuntar.tsx:740-749`

### Las categorías recientes están en sitios distintos (NUEVO-14, baja)

- **En el iPhone:** Hasta 8 «Recientes» dentro de la lista de categorías.
- **En la web:** Tres botones a la vista en la hoja, con las últimas del mismo tipo; la lista no tiene recientes.
- **Arreglo:** Decidir cuál queda; bastaría con añadir «Recientes» a la lista web.
- **Nota:** En la app existe una fila de categorías rápidas en el código, pero ninguna pantalla la usa.
- **Código iPhone:** `Yala/App/Views/Transactions/SubcategorySelectorSheet.swift:89-126`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:217-227`, `webapp/src/client/app/Apuntar.tsx:670-687`

### El selector de cuenta de la web es más pobre (NUEVO-24, baja)

- **En el iPhone:** Lista con íconos, tarjetas con sus monedas y opción de crear una cuenta.
- **En la web:** Menú del navegador con nombre y moneda; no se puede crear una cuenta desde ahí.
- **Arreglo:** Hacer un selector propio con ícono, color y «Nueva cuenta», como el de categorías.
- **Código iPhone:** `Yala/App/Views/Transactions/AccountSelectorSheet.swift:103-138`, `Yala/App/Views/Transactions/AccountSelectorSheet.swift:222-255`, `Yala/App/Views/Transactions/AccountSelectorSheet.swift:354-372`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:689-730`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-867)

El buscador de categorías entiende palabras del día a día («uber» encuentra «Taxis y apps»), con la lista de la app en los 16 idiomas. Una línea dice todo
lo que falta para guardar y el botón espera apagado. «Recientes» enseña hasta ocho categorías. La cuenta se elige en una lista propia, con las líneas
bajo su tarjeta y «Nueva cuenta».

Pruebas: `webapp/test/paridad3-nuevo-registro/`. Capturas: `capturas/2026-12-30-paridad3-nuevo-registro/`.
