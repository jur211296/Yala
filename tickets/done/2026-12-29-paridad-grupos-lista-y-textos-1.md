---
id: 2026-12-29-paridad-grupos-lista-y-textos-1
status: done
priority: medium
area: "web, app, groups"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/BuscarEnGrupo/BuscarEnGrupoLogic.swift
  - Yala/Services/Groups/GroupService.swift
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/client/app/api.ts
  - webapp/src/client/i18n/areas/grupos.ts
  - webapp/src/client/i18n/es.ts
  - webapp/src/worker/groups.ts
---
# Paridad app y web: Grupos: la lista, buscar y los nombres (1 de 2)

**Qué gana la persona.** Mismo orden, mismos datos por fila y los mismos nombres.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-lista-y-textos-1`: ahí está cada diferencia con su captura.

## Arreglos

### Buscar dentro de un grupo encuentra cosas distintas (GRU-28, media)

- **En el iPhone:** Busca por descripción, importe y quien pagó, y también entre los pagos.
- **En la web:** Busca por descripción, nota, categoría y quien pagó. No encuentra importes ni pagos.
- **Ejemplo, y prueba de cierre:** Escribes «120»: la app encuentra la cena de S/ 120; la web no encuentra nada.
- **Arreglo:** Añadir importe y pagos en la web; valorar nota y categoría en la app.
- **Código iPhone:** `Yala/App/Logic/BuscarEnGrupo/BuscarEnGrupoLogic.swift:31`, `Yala/App/Views/Groups/GroupRecordsView.swift:583`
- **Código Web:** `webapp/src/client/app/api.ts:1042`, `webapp/src/client/app/Grupos.tsx:1123`

### La cabecera de Compartido enseña otra cifra (GRU-36, media)

- **En el iPhone:** Una cifra grande con el neto en tu moneda principal y, debajo, lo que debes y te deben. Lo de grupos archivados va aparte.
- **En la web:** «Te deben» y «Debes» por moneda, sin neto ni línea para los archivados.
- **Ejemplo, y prueba de cierre:** Te deben US$ 100 y debes S/ 80: con un cambio de 3.75, la app dice que te deben ≈ S/ 295 en total; la web enseña las dos cifras sueltas.
- **Arreglo:** Añadir el neto en la moneda principal y la línea de archivados.
- **Nota:** En una cuenta solo de Grupos la app tampoco enseña el neto.
- **Código iPhone:** `Yala/App/Logic/GroupsListBalanceLogic.swift:38`, `Yala/App/Views/Groups/GroupSummaryHeader.swift:75`, `Yala/App/Views/Groups/GroupSummaryHeader.swift:262`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:161`

### Las pestañas de un grupo no son las mismas (GRU-32, baja)

- **En el iPhone:** Gastos, Saldos y Estadísticas. Los pagos confirmados salen mezclados con los gastos.
- **En la web:** Saldos, Gastos, Pagos y Estadísticas. Los pagos solo salen en su pestaña.
- **Ejemplo, y prueba de cierre:** Pagaste S/ 50 el martes: en la app lo ves entre los gastos del martes; en la web hay que ir a Pagos.
- **Arreglo:** Mezclar los pagos confirmados en Gastos en la web y abrir en la misma pestaña que la app.
- **Código iPhone:** `Yala/App/Views/Groups/GroupDetailView.swift:15`, `Yala/App/Views/Groups/GroupRecordsView.swift:575`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:565`

### Los mismos sitios tienen otro nombre (GRU-33, baja)

- **En el iPhone:** «Compartido», «Para quedar a mano», «Miembros», «Quitar del grupo», «No participaste».
- **En la web:** «Grupos», «Quién le debe a quién», «Personas», «Eliminar miembro», «No participas».
- **Ejemplo, y prueba de cierre:** Alguien de soporte dice «entra en Miembros» y en la web no existe ese título.
- **Arreglo:** Usar en la web los textos de la app en los 16 idiomas.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings:3061`, `Yala/Resources/es.lproj/Localizable.strings:3099`, `Yala/Resources/es.lproj/Localizable.strings:7539`, `Yala/Resources/es.lproj/Localizable.strings:8481`, `Yala/Resources/es.lproj/Localizable.strings:3144`
- **Código Web:** `webapp/src/client/i18n/es.ts:291`, `webapp/src/client/i18n/areas/grupos.ts:14`

### La lista de grupos sale en otro orden (GRU-37, baja)

- **En el iPhone:** Por orden alfabético.
- **En la web:** Primero los que tienen deudas.
- **Ejemplo, y prueba de cierre:** «Zorritos» con deuda y «Asado» al día: la app pone primero Asado; la web, Zorritos.
- **Arreglo:** Elegir un orden y usarlo en los dos lados.
- **Código iPhone:** `Yala/Services/Groups/GroupService.swift:1608`, `Yala/Services/Groups/GroupService.swift:1612`
- **Código Web:** `webapp/src/worker/groups.ts:377`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-879). Pruebas en `webapp/test/paridad3-grupos-lista/` y `YalaTests/Paridad3GruposLista/`.

- **GRU-28** Buscar en un grupo sigue la misma regla en los dos lados. La web busca también por importe y entre los pagos («120» encuentra la cena de S/ 120), y la app busca también por nota y categoría.
- **GRU-36** La cabecera de Compartido enseña en grande el neto en tu moneda principal, debajo lo que te deben y lo que debes, y aparte lo de los grupos archivados. Sin tipo de cambio de una moneda, o en una cuenta solo de Grupos, no hay neto.
- **GRU-32** El grupo se abre en Gastos, con Gastos · Saldos · Estadísticas. Los pagos confirmados van entre los gastos de su día y los que faltan por confirmar, arriba.
- **GRU-33** «Compartido», «Para quedar a mano», «Miembros», «Quitar del grupo» y «No participaste», con el texto de la app en los 16 idiomas.
- **GRU-37** Orden elegido para los dos: por nombre, sin mirar mayúsculas ni tildes, con los archivados al final. La deuda ya se ve en la fila.
