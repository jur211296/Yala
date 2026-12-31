---
id: 2026-12-29-paridad-grupos-repartir-de-otras-formas
status: done
priority: high
area: "web, groups"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/GrupoGestion.tsx
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/worker/groups.ts
  - webapp/src/worker/groupsWrite.ts
---
# Paridad app y web: Grupos: repartir por monto, porcentaje o partes

**Qué gana la persona.** El gasto se reparte como en el iPhone, con categoría y en otra moneda.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-repartir-de-otras-formas`: ahí está cada diferencia con su captura.

## Arreglos

### Repartir por monto exacto, porcentaje o proporciones (GRU-05, alta)

- **En el iPhone:** Eliges Partes iguales, Monto exacto, Porcentaje o Proporciones.
- **En la web:** Solo reparte a partes iguales y dice «Para otros repartos, usa tu iPhone». Al editar un gasto por porcentaje lo guarda como montos; si cambias el importe o quién participa, avisa y lo pasa a partes iguales.
- **Ejemplo, y prueba de cierre:** Cena de S/ 100 con 70 % para Ana y 30 % para Bruno: en la app, 70 y 30; en la web solo sale 50 y 50. Si en la web cambias esa cena a S/ 120, queda 60 y 60 en vez de 84 y 36.
- **Arreglo:** Añadir en la web el selector de reparto con los cuatro modos, al crear y al editar.
- **Código iPhone:** `Yala/App/Views/Groups/GroupSplitEditorCard.swift:281`, `Yala/App/Views/Groups/GroupSplitEditorCard.swift:305`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:402`, `webapp/src/client/app/GrupoGestion.tsx:371`

### Poner categoría a un gasto de grupo (GRU-07, media)

- **En el iPhone:** Eliges la categoría al crear o editar el gasto.
- **En la web:** No hay campo de categoría. El gasto queda sin categoría y no cuenta en el desglose por categorías del grupo.
- **Ejemplo, y prueba de cierre:** Cena de S/ 120 apuntada en la web: en Estadísticas del grupo cae en «Sin categoría».
- **Arreglo:** Añadir el selector de categoría de la web al alta y a la edición.
- **Código iPhone:** `Yala/App/Views/Groups/GroupExpenseFormView.swift:619`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:369`, `webapp/src/client/app/Grupos.tsx:372`, `webapp/src/client/app/GrupoGestion.tsx:382`

### Usar otra moneda en un gasto o un pago (GRU-09, media)

- **En el iPhone:** Cualquier moneda de Yala.
- **En la web:** Solo las monedas que el grupo ya usó. Si el grupo es de una sola, ni aparece el selector.
- **Ejemplo, y prueba de cierre:** Grupo en soles, cena de US$ 40: en la app eliges dólares; en la web solo hay soles.
- **Arreglo:** Ofrecer todas las monedas en la web y aceptarlas en el servidor.
- **Código iPhone:** `Yala/App/Views/Groups/GroupExpenseFormView.swift:766`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:310`, `gateway/src/web/groupsWriter.ts:160`, `gateway/src/web/groupsWriter.ts:302`, `gateway/src/web/groupsWriter.ts:377`

### Saldar en la moneda del grupo con el cambio sugerido (GRU-25, baja)

- **En el iPhone:** Si el grupo ve las deudas en una sola moneda, propone el monto convertido y lo recalcula al cambiar de moneda.
- **En la web:** Al cambiar de moneda deja el mismo número.
- **Ejemplo, y prueba de cierre:** Debes S/ 380 y cambias a dólares: la app propone unos US$ 100; la web deja US$ 380.
- **Arreglo:** Convertir el importe al cambiar la moneda, con las tasas que la página ya recibe.
- **Código iPhone:** `Yala/App/Views/Groups/SettlementFormView.swift:140`, `Yala/App/Views/Groups/SettlementFormView.swift:278`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:433`, `webapp/src/client/app/Grupos.tsx:448`

### Reparto rápido entre dos (GRU-58, baja)

- **En el iPhone:** En un grupo de dos ofrece «Pagaste tú» o «Pagó Ana», y «Todo tuyo» o «Todo de Ana».
- **En la web:** Usa el formulario general, siempre a medias salvo que quites a alguien.
- **Ejemplo, y prueba de cierre:** Pagaste S/ 40 que eran todos de Ana: un toque en la app; en la web tienes que quitarte de la lista.
- **Arreglo:** Añadir las opciones rápidas cuando el grupo tiene dos personas.
- **Código iPhone:** `Yala/App/Views/Groups/GroupExpenseFormView.swift:528`, `Yala/App/Views/Groups/GroupExpenseFormView.swift:983`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:326`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-31, YAL-853 y YAL-902)

El servidor lo preparó el PR 1792 (YAL-853); la web, YAL-902. Las pruebas de cierre están en `webapp/test/paridad2-grupos/`.

- **GRU-05.** «Nuevo gasto» y «Editar gasto» reparten en partes iguales, por monto exacto, porcentaje o proporciones (`RepartoGasto.tsx`). La cena al 70/30 de S/ 100 pasa a 84 y 36 al subir a S/ 120. No se guarda lo que no cuadra.
- **GRU-07.** El gasto lleva su categoría al crear y al editar. El grupo guarda el nombre.
- **GRU-09.** Las 54 monedas, primero las del grupo, en gasto y en pago. A la lista de la web le faltaba la lira turca.
- **GRU-25.** Con «una sola moneda», Saldar propone la deuda entera convertida al cambiar de moneda, también en «Personas».
- **GRU-58.** En un grupo de dos, cuatro opciones de un toque y «Más opciones».

Funciona en producción cuando se despliegue: `web9_13`, después el gateway y después la web.
