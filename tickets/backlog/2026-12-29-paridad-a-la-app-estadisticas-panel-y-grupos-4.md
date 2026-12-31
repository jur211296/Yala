---
id: 2026-12-29-paridad-a-la-app-estadisticas-panel-y-grupos-4
status: backlog
priority: medium
area: "web, app, groups, inbox, settings"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Groups/GroupBalancesView.swift
  - Yala/App/Views/Groups/GroupMembersView.swift
  - Yala/App/Views/Groups/GroupSettingsView.swift
  - Yala/Services/Groups/GroupService.swift
  - webapp/src/client/app/GrupoGestion.tsx
---
# Paridad app y web: ¿Lo llevamos al iPhone? Estadísticas, Panel y grupos (4 de 4)

**Qué gana la persona.** Hoy solo en la web: qué movió tu gasto, seis meses por fila, «Recordar» y anular invitaciones.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-estadisticas-panel-y-grupos-4`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿Qué de la web quieres también en el iPhone? Recomendación: empezar por importar eligiendo columnas y por el gasto por comercio, que son las que más resuelven.

## Estado al 31-dic-2026 (YAL-892)

- **Hecho:** GRU-30 («Recordar» y «Marcar todo como pagado» en Saldos) y GRU-23 (enlaces activos en Miembros, con compartir,
  copiar y revocar). GRU-23 se ve cuando Dan aplique `web9_33` y despliegue el gateway; sin eso la sección no sale.
- **Propuesto, falta que Jürgen elija:** GRU-31 (lo que pagó y lo que le tocaba) y GRU-42 (un nombre por grupo). Opciones y
  recomendación: https://claude.ai/artifact/3THsVtUHAWpFTEgXFpCB1j
- **No se lleva:** BAN-34 y AJU-54, propias de la web.
- **Para GRU-42:** `reconcileCurrentUserDisplayNameIfNeeded` pone en cada arranque el nombre del perfil en todos tus grupos, en
  local. Un nombre puesto desde la web en un solo grupo lo pisa tu propio iPhone (leído en el código, sin probar con dos aparatos).

## Arreglos

### Ver y anular enlaces de invitación (GRU-23, media)

- **En el iPhone:** No lista los enlaces ni permite anularlos.
- **En la web:** Lista los enlaces vivos, con «Copiar» y «Revocar».
- **Ejemplo, y prueba de cierre:** Mandaste un enlace al chat equivocado: solo la web puede anularlo.
- **Arreglo:** Añadir la lista de enlaces a Miembros en la app.
- **Nota:** Búsqueda de revocar invitación en la app: solo un comentario.
- **Código iPhone:** `Yala/App/Views/Groups/GroupMembersView.swift:113`, `Yala/App/Views/Groups/GroupMembersView.swift:780`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:591`, `gateway/src/web/groupsWriter.ts:900`, `webapp/src/worker/app.ts:266`

### «Recordar» y «Marcar todo como pagado» en un grupo (GRU-30, media)

- **En el iPhone:** No están en el grupo. Saldar todo de una vez solo existe en la ficha de una persona.
- **En la web:** «Recordar» copia un mensaje para quien te debe, y «Marcar todo como pagado» apunta de una vez los pagos de todos.
- **Ejemplo, y prueba de cierre:** Tres personas te deben: en la web cierras todo con un botón; en la app son tres pagos.
- **Arreglo:** Añadir los dos botones a Saldos en la app.
- **Código iPhone:** `Yala/App/Views/Groups/GroupBalancesView.swift:453`, `Yala/App/Views/Groups/GroupBalancesView.swift:545`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:748`, `webapp/src/client/app/Grupos.tsx:770`, `webapp/src/client/app/Grupos.tsx:891`, `webapp/src/client/app/Grupos.tsx:1036`

### Tabla «Por persona» con lo que le toca a cada uno (GRU-31, baja)

- **En el iPhone:** En Saldos no lo enseña; en Estadísticas del grupo dice cuánto pagó cada uno, pero no cuánto le toca.
- **En la web:** Una fila por persona con lo que pagó, lo que le toca y su saldo.
- **Ejemplo, y prueba de cierre:** Ana pagó 90 y le tocan 30: la app no enseña el 30 junto a su saldo.
- **Arreglo:** Añadir el bloque a Saldos en la app; el dato ya está calculado.
- **Código iPhone:** `Yala/App/Views/Groups/GroupBalancesView.swift:453`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:1038`

### Cambiar tu nombre en un solo grupo (GRU-42, baja)

- **En el iPhone:** Tu nombre sale de tu perfil; no se cambia en los ajustes del grupo.
- **En la web:** Ajustes del grupo tiene «Tu nombre».
- **Ejemplo, y prueba de cierre:** Quieres ser «Papá» en el grupo familiar y «Luis» en el del trabajo: solo en la web.
- **Arreglo:** Decidir si se permite un nombre por grupo; si sí, añadirlo a la app.
- **Código iPhone:** `Yala/Services/Groups/GroupService.swift:1261`, `Yala/App/Views/Groups/GroupSettingsView.swift:348`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:234`

### Solo la web enseña lo enviado que espera a tu iPhone (BAN-34, baja)

- **En el iPhone:** No aparece: al abrir la app se convierte en pendientes.
- **En la web:** Sección con lo que mandaste desde la web y el iPhone aún no recogió, con editar y quitar.
- **Arreglo:** Nada: es propio de la web.
- **Código iPhone:** `Yala/App/Logic/InboxDraftSourceName.swift:1`
- **Código Web:** `webapp/src/client/app/Bandeja.tsx:381`

### La web se puede abrir solo para una visita (AJU-54, baja)

- **En el iPhone:** No existe: la sesión del teléfono queda abierta.
- **En la web:** «Es un equipo compartido»: se cierra al cerrar el navegador o tras 30 minutos sin uso.
- **Nota:** Tiene sentido solo en la web.
- **Código Web:** `webapp/src/client/i18n/es.ts:10`, `webapp/src/worker/session.ts:20`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
