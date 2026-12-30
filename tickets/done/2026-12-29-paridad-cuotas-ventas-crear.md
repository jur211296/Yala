---
id: 2026-12-29-paridad-cuotas-ventas-crear
status: done
priority: high
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Cuotas.tsx
  - webapp/src/client/i18n/areas/cuotas.ts
  - webapp/src/worker/escrituraCuotas.ts
---
# Paridad app y web: Ventas en cuotas: crear, editar y borrar

**Qué gana la persona.** Creas la venta completa en la web, con sus fechas y su comprador.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuotas-ventas-crear`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede crear, editar ni borrar una venta en cuotas en la web (PAGO-12, alta)

- **En el iPhone:** Formulario con qué vendiste, precio, cuotas (2 a 60), primera cuota, cuenta, categoría, a quién, cómo cuenta y aviso. Al borrar, eliges si también se van los cobros.
- **En la web:** No hay botón ni formulario.
- **Arreglo:** Formulario de venta y borrado en la web, con las mismas reglas.
- **Código iPhone:** `Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasEditorView.swift:67-307`, `Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasDetailView.swift:59-65`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:583-591`, `webapp/src/worker/escrituraPlanificacion.ts:475-476`

### El botón para registrar se llama distinto y en la web solo es para compras (PAGO-73, baja)

- **En el iPhone:** «Compra o venta en cuotas», con «Compré» o «Vendí» dentro. Vacíos: «Sin compras en cuotas» y «Aún no tienes ventas en cuotas».
- **En la web:** «Nueva compra en cuotas», apagado si no hay tarjeta. El vacío de ventas manda a apuntarlas en el iPhone.
- **Arreglo:** Unificar cuando la web cree ventas.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CuotasListView.swift:103-119`, `Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasEditorView.swift:20-28`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:1017-1030`, `webapp/src/client/app/Cuotas.tsx:274`, `webapp/src/client/i18n/areas/cuotas.ts:74`, `webapp/src/client/i18n/areas/cuotas.ts:1053-1054`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-855)

«Compra o venta en cuotas» abre un formulario con «Compré» y «Vendí». Una venta se crea, se edita y se borra desde la web; al
borrar eliges si se van también los cobros. Los vacíos dicen «Sin compras en cuotas» y «Aún no tienes ventas en cuotas».

- Guardar y borrar necesitan `webapp/supabase/web9_14_paridad_ventas.sql`. Sin aplicarla, la web dice que no está disponible.
- El aviso del día de cada cuota vive en el iPhone y no se sincroniza: el formulario lo dice y remite allí.

Pruebas: `webapp/test/paridad2-cuotas/` (`ventas` y `pantallas`) y `sql/correr.sh`.
