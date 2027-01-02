---
id: 2026-12-29-paridad-grupos-configurar
status: done
priority: medium
area: "web, app, groups"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Groups/GroupSettingsView.swift
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/GrupoEstadisticas.tsx
  - webapp/src/client/app/GrupoGestion.tsx
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/worker/groups.ts
  - webapp/src/worker/lecturas/grupoEstadisticas.ts
---
# Paridad app y web: Grupos: monedas, menos pagos y presupuesto

**Qué gana la persona.** Se configuran en la web y las estadísticas usan la moneda correcta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-configurar`: ahí está cada diferencia con su captura.

## Arreglos

### Estadísticas de un grupo con varias monedas: las categorías salen en otra moneda (GRU-11, media)

- **En el iPhone:** Con «Todas», las categorías se convierten a tu moneda principal.
- **En la web:** Con «Todas», se convierten a la moneda del grupo.
- **Ejemplo, y prueba de cierre:** Tu moneda es el sol y el grupo está en dólares, con US$ 100 en Comida y S/ 50 en Taxi. App: cifras en soles. Web: cifras en dólares.
- **Arreglo:** Pasar a la web la moneda principal de la persona y convertir a ella.
- **Nota:** La web lo tiene escrito como diferencia a propósito.
- **Código iPhone:** `Yala/App/ViewModels/GroupStatsViewModel.swift:197`, `Yala/App/ViewModels/GroupStatsViewModel.swift:259`
- **Código Web:** `webapp/src/worker/lecturas/grupoEstadisticas.ts:17`, `webapp/src/worker/lecturas/grupoEstadisticas.ts:226`, `webapp/src/client/app/GrupoEstadisticas.tsx:276`

### Cambiar «Menos pagos», «una sola moneda» y el reparto por defecto (GRU-12, media)

- **En el iPhone:** Tres ajustes del grupo que se pueden encender y apagar.
- **En la web:** Solo enseña si están activos; no se pueden cambiar.
- **Ejemplo, y prueba de cierre:** Quieres ver quién le debe a quién sin simplificar: en la web no hay forma.
- **Arreglo:** Añadir los tres ajustes a la hoja de Ajustes de la web con los mismos permisos.
- **Código iPhone:** `Yala/App/Views/Groups/GroupSettingsView.swift:428`, `Yala/App/Views/Groups/GroupSettingsView.swift:444`, `Yala/App/Views/Groups/GroupSettingsView.swift:479`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:234`, `webapp/src/client/app/Grupos.tsx:900`

### Fijar o quitar el presupuesto del grupo (GRU-13, media)

- **En el iPhone:** Pones, cambias o quitas un límite.
- **En la web:** Solo enseña la barra si ya existe.
- **Ejemplo, y prueba de cierre:** Viaje con tope de S/ 3,000: en la web no se puede poner.
- **Arreglo:** Añadir el campo en Ajustes del grupo.
- **Código iPhone:** `Yala/App/Views/Groups/GroupSettingsView.swift:505`, `Yala/Services/Groups/GroupService.swift:238`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:1092`, `webapp/src/client/app/GrupoGestion.tsx:234`

### Un grupo nuevo empieza en soles, sea cual sea tu moneda (GRU-40, media)

- **En el iPhone:** Propone tu moneda principal.
- **En la web:** Propone siempre soles.
- **Ejemplo, y prueba de cierre:** Tu moneda es el euro: la app propone EUR; la web, PEN.
- **Arreglo:** Usar la moneda principal de la cuenta.
- **Código iPhone:** `Yala/App/Views/Groups/GroupFormView.swift:596`, `Yala/App/Views/Groups/GroupFormView.swift:598`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:176`

### Ver las deudas sin simplificar (GRU-34, baja)

- **En el iPhone:** La nota de «Menos pagos» deja alternar y ver las deudas originales.
- **En la web:** Dice que «Menos pagos» está activo, sin opción de ver el detalle.
- **Ejemplo, y prueba de cierre:** Te toca pagar a Ana, a quien no le debías nada: la app te deja ver por qué.
- **Arreglo:** Añadir el mismo alternador; el servidor ya calcula las dos listas.
- **Código iPhone:** `Yala/App/Views/Groups/GroupBalancesView.swift:429`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:900`

### Quién puede cambiar la moneda del grupo (GRU-43, baja)

- **En el iPhone:** Solo el dueño, y con «una sola moneda» encendido.
- **En la web:** Cualquier administrador, siempre.
- **Ejemplo, y prueba de cierre:** Bruno administra el grupo: en la web lo pasa de soles a dólares; en la app no ve la opción.
- **Arreglo:** Usar la misma regla en los dos lados.
- **Código iPhone:** `Yala/App/Views/Groups/GroupSettingsView.swift:444`, `Yala/App/Views/Groups/GroupSettingsView.swift:447`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:234`, `gateway/src/web/groupsWriter.ts:632`, `gateway/src/web/groupsWriter.ts:649`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Avance (2026-12-30, YAL-878, primera parte)

Tres de seis arreglos cerrados. El servidor queda listo (SQL `web9_27`, gateway y Worker, con pruebas); **falta la pantalla** en la web, que va en la continuación.

- **GRU-11** — hecho: las categorías con «Todas» van en tu moneda principal.
- **GRU-40** — hecho: un grupo nuevo propone tu moneda principal.
- **GRU-43** — hecho: la moneda solo la ve y la cambia quien creó el grupo, con «una sola moneda» encendida.
- **GRU-12, GRU-13, GRU-34** — servidor listo, falta la pantalla.

## Resolución (2026-12-31, YAL-934)

- **GRU-12** — Ajustes › Opciones: «Menos pagos» y el reparto los cambia un administrador; «una sola moneda», quien creó el grupo (los demás administradores la ven apagada, con el motivo). La moneda aparece al encenderla, sin guardar.
- **GRU-13** — fila «Presupuesto» en Ajustes, y también en la pestaña Gastos: lo gastado, cuánto quedaría o en cuánto se pasarían, y quitarlo con confirmación.
- **GRU-34** — junto a la nota de «Menos pagos», «Ver las deudas de cada par» y volver. Solo sale si las dos listas difieren, y en esa vista no se salda.

Pruebas: `webapp/test/paridad3-grupos-administrar/`. En producción funciona cuando Dan aplique `web9_27` y despliegue el gateway y la web; hasta entonces la web contesta que todavía no se puede.
