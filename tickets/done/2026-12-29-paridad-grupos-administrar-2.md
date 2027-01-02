---
id: 2026-12-29-paridad-grupos-administrar-2
status: done
priority: medium
area: "web, app, groups"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Groups/GroupMembersView.swift
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/GrupoGestion.tsx
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/worker/groups.ts
---
# Paridad app y web: Grupos: eliminar, salir y administrar (2 de 2)

**Qué gana la persona.** Eliminar, ceder el grupo, nombrar administradores y avisar si quedan deudas.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-administrar-2`: ahí está cada diferencia con su captura.

## Arreglos

### Saldos iniciales (GRU-18, media)

- **En el iPhone:** «Añadir saldo inicial» para empezar con lo que ya se debían; se edita y se quita.
- **En la web:** Se ve el saldo inicial como un gasto, sin crear, cambiar ni borrar.
- **Ejemplo, y prueba de cierre:** Bruno ya te debía S/ 150 antes de usar Yala: en la web no puedes ponerlo.
- **Arreglo:** Añadir la hoja de saldo inicial y su escritura.
- **Código iPhone:** `Yala/App/Views/Groups/GroupBalancesView.swift:603`, `Yala/App/Views/Groups/GroupMembersView.swift:596`, `Yala/Services/Groups/GroupExpenseService.swift:538`, `Yala/Services/Groups/GroupExpenseService.swift:760`, `Yala/Services/Groups/GroupExpenseService.swift:818`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:487`, `gateway/src/web/groupsWriter.ts:820`

### Quién puede invitar (GRU-22, baja)

- **En el iPhone:** Solo puede invitar quien creó el grupo.
- **En la web:** Le sale a cualquier administrador, aunque no haya creado el grupo.
- **Ejemplo, y prueba de cierre:** Bruno es administrador pero no creó el grupo: invita en la web y no en la app.
- **Arreglo:** Decidir la regla y usarla en los dos lados.
- **Código iPhone:** `Yala/App/Views/Groups/GroupMembersView.swift:113`, `Yala/App/Views/Groups/GroupMembersView.swift:781`
- **Código Web:** `webapp/src/worker/groups.ts:408`, `gateway/src/web/groupsWriter.ts:453`

### Salir de todos tus grupos a la vez (GRU-63, baja)

- **En el iPhone:** «Salir de todos mis grupos».
- **En la web:** Grupo por grupo.
- **Ejemplo, y prueba de cierre:** Con ocho grupos viejos son ocho salidas en la web.
- **Arreglo:** Añadir la acción en Ajustes de la web.
- **Código iPhone:** `Yala/App/Views/Groups/GroupsGlobalSettingsView.swift:108`, `Yala/App/Views/Groups/GroupsGlobalSettingsView.swift:112`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:336`, `webapp/src/client/i18n/areas/grupos.ts:1560`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Avance (2026-12-30, YAL-878, primera parte)

El servidor queda listo (SQL `web9_27`, gateway y Worker, con pruebas); **falta la pantalla** en la web, que va en la continuación.

- **GRU-18, GRU-63** — servidor listo, falta la pantalla.
- **GRU-22** — esperando la decisión de Jürgen: quién puede invitar.

## Resolución (2026-12-31, YAL-934)

- **GRU-18** — tarjeta «Saldos iniciales» en Saldos, con su hoja para añadir, cambiar, reemplazar y quitar. Al aprobar a alguien pregunta si ya debía algo.
- **GRU-22** — decidido por Jürgen (30-dic-2026): **invita cualquier administrador**, en el iPhone y en la web. Se cambió el iPhone, que pedía haber creado el grupo; el servidor ya lo aceptaba.
- **GRU-63** — «Salir de todos mis grupos» en Ajustes, también con una cuenta solo de Grupos. Los nombra antes, va uno a uno y resume cómo fue.

Pruebas: `webapp/test/paridad3-grupos-administrar/` y `YalaTests/Paridad3GruposAdministrar/`. En producción funciona cuando Dan aplique `web9_27` y despliegue el gateway y la web; hasta entonces la web contesta que todavía no se puede.
