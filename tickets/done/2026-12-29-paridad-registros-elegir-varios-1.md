---
id: 2026-12-29-paridad-registros-elegir-varios-1
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/FilaRegistro.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/worker/escrituraMovimientos.ts
---
# Paridad app y web: Registros: elegir varios a la vez (1 de 2)

**Qué gana la persona.** Borrar o cambiar muchos registros de una vez, deshacer un borrado y encontrar repetidos.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-registros-elegir-varios-1`: ahí está cada diferencia con su captura.

## Arreglos

### No se pueden elegir varios registros a la vez en la web (REG-08, media)

- **En el iPhone:** «Seleccionar» permite marcar registros sueltos, un día o todo el período, borrarlos de una vez y deshacerlo durante unos segundos.
- **En la web:** No hay selección: se borra de uno en uno.
- **Ejemplo, y prueba de cierre:** Borrar 30 registros importados por error: en la app son 3 toques; en la web hay que abrir 30 registros.
- **Arreglo:** Modo selección con «Seleccionar día», «Seleccionar los N», recuento y Eliminar con Deshacer.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordsOverflowMenu.swift:19`, `Yala/App/Views/Records/Components/RecordsSelectionBar.swift:81`, `Yala/App/ViewModels/RecordsViewModel.swift:853`
- **Código Web:** `webapp/src/client/app/Registros.tsx:725`

### No se pueden editar varios registros a la vez en la web (REG-09, media)

- **En el iPhone:** «Editar» en la selección cambia de una vez la cuenta, la subcategoría, las etiquetas, la nota o el monto, con resumen de lo pendiente y Deshacer.
- **En la web:** No existe.
- **Ejemplo, y prueba de cierre:** Cambiar 12 registros de «Otros» a «Transporte»: una acción en la app, 12 ediciones en la web.
- **Arreglo:** Hoja de edición en lote con las mismas reglas de bloqueo (transferencias, grupo, otra moneda).
- **Código iPhone:** `Yala/App/Views/Records/BulkEditSheet.swift:18`, `Yala/App/Services/RecordBulkEditUndo.swift:1`
- **Código Web:** `webapp/src/client/app/Registros.tsx:725`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-849)

- **REG-08.** «Seleccionar» marca registros sueltos, un día o «los N» del período con los filtros puestos, y los elimina de una vez. La
  pregunta dice de qué fecha a qué fecha y por cuánto. Lo que viene de un grupo se queda y se dice.
- **REG-09.** «Editar N registros» cambia la cuenta, la categoría, las etiquetas, la nota o el monto, con el resumen de lo pendiente, los
  bloqueos de la app y «Deshacer». Es todo o nada, hasta 1.000 a la vez.
- Necesita `webapp/supabase/web9_09_paridad_registros.sql`, que aplica Dan antes de desplegar la web.
- Pruebas: `webapp/test/paridad2-registros/varios.test.ts`, `seleccion.test.ts` y `sql/correr.sh`. Capturas:
  `capturas/2026-12-29-paridad2-registros/`.
