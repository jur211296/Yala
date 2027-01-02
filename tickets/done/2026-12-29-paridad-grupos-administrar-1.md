---
id: 2026-12-29-paridad-grupos-administrar-1
status: done
priority: medium
area: "web, groups"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/GrupoGestion.tsx
  - webapp/src/client/app/Grupos.tsx
---
# Paridad app y web: Grupos: eliminar, salir y administrar (1 de 2)

**Qué gana la persona.** Eliminar, ceder el grupo, nombrar administradores y avisar si quedan deudas.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-administrar-1`: ahí está cada diferencia con su captura.

## Arreglos

### Eliminar un grupo (GRU-14, media)

- **En el iPhone:** El dueño puede eliminarlo si no quedan deudas.
- **En la web:** Solo se puede archivar o salir.
- **Ejemplo, y prueba de cierre:** Creas un grupo de prueba en la web y no puedes borrarlo desde ahí.
- **Arreglo:** Añadir «Eliminar grupo» al dueño, con el mismo bloqueo por deudas.
- **Código iPhone:** `Yala/App/Views/Groups/GroupSettingsView.swift:946`, `Yala/Services/Groups/GroupService.swift:267`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:320`, `webapp/src/client/app/GrupoGestion.tsx:336`

### El dueño no puede salir de su grupo ni pasárselo a otro (GRU-15, media)

- **En el iPhone:** Elige a quién dejarle el grupo y sale.
- **En la web:** Al intentar salir recibe un error y no hay cómo nombrar a otro dueño.
- **Ejemplo, y prueba de cierre:** Ana creó el grupo y quiere irse: en la web lee «El dueño del grupo no puede salir ni ser eliminado».
- **Arreglo:** Añadir la elección de nuevo dueño antes de salir.
- **Código iPhone:** `Yala/App/Views/Groups/GroupSettingsView.swift:838`, `Yala/Services/Groups/GroupService.swift:1004`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:322`, `gateway/src/web/groupsWriter.ts:559`

### Hacer administrador a un miembro, o quitárselo (GRU-16, media)

- **En el iPhone:** Desde el menú del miembro se cambia su rol.
- **En la web:** Se ve la etiqueta de administrador, pero no se puede cambiar.
- **Ejemplo, y prueba de cierre:** Quieres que Bruno también apruebe solicitudes: en la web no hay opción.
- **Arreglo:** Añadir la acción al menú del miembro.
- **Código iPhone:** `Yala/App/Views/Groups/GroupMembersView.swift:745`, `Yala/Services/Groups/GroupService.swift:546`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:591`

### Salir, quitar a alguien o archivar con deudas pendientes: la web no avisa (GRU-17, media)

- **En el iPhone:** Dice cuánto se debe y ofrece «Saldar primero».
- **En la web:** Hace una pregunta genérica, sin mencionar la deuda.
- **Ejemplo, y prueba de cierre:** Debes S/ 80 y tocas «Salir del grupo»: la app te lo recuerda; la web solo pregunta si quieres salir.
- **Arreglo:** Calcular la deuda de esa persona con los saldos que ya tiene la página y decirla en la pregunta.
- **Código iPhone:** `Yala/App/Views/Groups/GroupSettingsView.swift:764`, `Yala/App/Views/Groups/GroupSettingsView.swift:276`, `Yala/App/Views/Groups/GroupMembersView.swift:704`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:320`, `webapp/src/client/app/GrupoGestion.tsx:336`, `webapp/src/client/app/GrupoGestion.tsx:591`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Avance (2026-12-30, YAL-878, primera parte)

El servidor queda listo (SQL `web9_27`, gateway y Worker, con pruebas); **falta la pantalla** en la web, que va en la continuación.

- **GRU-14, GRU-15, GRU-16** — servidor listo, falta la pantalla.
- **GRU-17** — el detalle ya trae las deudas de cada par; falta el aviso con «Saldar primero».

## Resolución (2026-12-31, YAL-934)

- **GRU-14** — «Eliminar grupo» para quien lo creó. Con deudas no se puede: dice por qué, qué hacer en su lugar y lleva a los saldos.
- **GRU-15** — quien creó el grupo elige a quién se lo deja, con el primero ya marcado. Si está solo, únicamente puede eliminarlo.
- **GRU-16** — menú «⋯» de cada miembro: saldo inicial, hacer o quitar administrador y quitar del grupo.
- **GRU-17** — al salir, quitar a alguien o archivar con cuentas, dice quién le debe a quién y ofrece «Saldar primero».

Pruebas: `webapp/test/paridad3-grupos-administrar/`. En producción funciona cuando Dan aplique `web9_27` y despliegue el gateway y la web; hasta entonces la web contesta que todavía no se puede.
