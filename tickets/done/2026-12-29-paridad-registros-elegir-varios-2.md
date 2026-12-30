---
id: 2026-12-29-paridad-registros-elegir-varios-2
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Registros.tsx
  - webapp/src/worker/escrituraMovimientos.ts
  - webapp/src/worker/lecturas/registros.ts
---
# Paridad app y web: Registros: elegir varios a la vez (2 de 2)

**Qué gana la persona.** Borrar o cambiar muchos registros de una vez, deshacer un borrado y encontrar repetidos.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-registros-elegir-varios-2`: ahí está cada diferencia con su captura.

## Arreglos

### Falta «Identificar duplicados» en la web (REG-10, media)

- **En el iPhone:** El menú de Registros busca posibles duplicados, deja elegir por qué deben coincidir (monto, nota, subcategoría, fecha) y ofrece «Quitar repetidos».
- **En la web:** No existe.
- **Ejemplo, y prueba de cierre:** Dos «Uber S/ 26.00» el mismo día: la app los agrupa y ofrece quitar uno.
- **Arreglo:** Portar el modo duplicados: agrupar, elegir criterios y borrar los repetidos.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordsOverflowMenu.swift:34`, `Yala/App/Views/Statistics/RecordsTabView.swift:820`, `Yala/App/ViewModels/RecordsViewModel.swift:784`
- **Código Web:** `webapp/src/client/app/Registros.tsx:725`

### En la web no se puede deshacer un borrado (REG-11, media)

- **En el iPhone:** Tras eliminar sale un aviso con «Deshacer» unos segundos.
- **En la web:** El aviso previo dice «No se puede deshacer.» y así es.
- **Ejemplo, y prueba de cierre:** Eliminar «Uber · S/ 26.00» por error: en la app se recupera con un toque; en la web hay que volver a escribirlo.
- **Arreglo:** Esperar unos segundos antes de mandar el borrado y ofrecer «Deshacer» en el aviso.
- **Código iPhone:** `Yala/App/ViewModels/RecordsViewModel.swift:980`, `Yala/App/Services/RecordPendingDeletion.swift:50`
- **Código Web:** `webapp/src/client/app/Registros.tsx:754`, `webapp/src/worker/escrituraMovimientos.ts:525`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-849)

- **REG-10.** «Identificar duplicados» junta los posibles repetidos de lo que se está viendo, deja elegir en qué coinciden y «Quitar
  repetidos» se queda con uno de cada grupo, con las reglas de `RecordsDuplicateLogic`. Los dos «Uber S/ 26.00» salen juntos y se quita
  el que se apuntó después. Al confirmar vuelve a medir.
- **REG-11.** Todo borrado espera 5 segundos con «Deshacer». Mientras, no sale en la lista ni suma arriba. Si se cierra la pestaña antes,
  no se borra, como en la app.
- Pruebas: `webapp/test/paridad2-registros/varios.test.ts` y `seleccion.test.ts`.
