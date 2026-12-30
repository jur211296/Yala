---
id: 2026-12-29-paridad-favoritos
status: done
priority: low
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Favoritos.tsx
---
# Paridad app y web: Favoritos: asistente, orden y montos

**Qué gana la persona.** Crear un favorito paso a paso y ordenar y borrar como en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-favoritos`: ahí está cada diferencia con su captura.

## Arreglos

### El asistente para crear un favorito solo está en la app (NUEVO-35, baja)

- **En el iPhone:** «+» abre un asistente por pasos: tipo, categoría, nombre, monto y cuenta, con «Usar formulario».
- **En la web:** «Nuevo favorito» abre el formulario completo.
- **Arreglo:** Decidir si la web necesita el asistente; el formulario ya permite lo mismo.
- **Código iPhone:** `Yala/App/Views/Favorites/AsistenteFavorito/AsistenteFavoritoView.swift`, `Yala/App/Views/Favorites/FavoritesListView.swift:108-117`
- **Código Web:** `webapp/src/client/app/Favoritos.tsx:416-421`, `webapp/src/client/app/Favoritos.tsx:557-660`

### Ordenar, borrar y editar favoritos se hace distinto (NUEVO-37, baja)

- **En el iPhone:** Arrastrar para ordenar y deslizar para borrar. Al elegir uno para usarlo no se puede editar.
- **En la web:** Flechas para ordenar, borrar solo dentro del editor, y un lápiz para editar también al elegir.
- **Arreglo:** Ninguno imprescindible: el resultado es el mismo.
- **Código iPhone:** `Yala/App/Views/Favorites/FavoritesListView.swift:77-85`, `Yala/App/Views/Favorites/FavoritesListView.swift:163-206`
- **Código Web:** `webapp/src/client/app/Favoritos.tsx:262-275`, `webapp/src/client/app/Favoritos.tsx:353-391`, `webapp/src/client/app/Favoritos.tsx:647-651`

### El monto de un favorito en la web no acepta miles ni sumas (NUEVO-38, baja)

- **En el iPhone:** Escribe los miles con separador.
- **En la web:** Rechaza «1,200.50» y «10+5», aunque Nuevo registro sí suma.
- **Arreglo:** Usar en el editor la misma lectura de monto que Nuevo registro.
- **Código iPhone:** `Yala/App/Views/Favorites/FavoriteEditorView.swift`
- **Código Web:** `webapp/src/client/app/Favoritos.tsx:500-507`, `webapp/src/client/app/Favoritos.tsx:592-602`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-867)

«Nuevo favorito» abre un asistente de una pregunta por pantalla, con «Usar formulario» a mano. La lista se ordena arrastrando o con flechas y borra
desde la fila, con pregunta. El monto acepta miles y sumas («1,200+30»).

Pruebas: `webapp/test/paridad3-nuevo-registro/`. Capturas: `capturas/2026-12-30-paridad3-nuevo-registro/`.
