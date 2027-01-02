---
id: 2026-12-29-paridad-grupos-entrar-e-importar-2
status: done
priority: medium
area: "web, groups"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Web/src/pages/invite.astro
  - gateway/src/web/groupsReader.ts
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/Grupos.tsx
---
# Paridad app y web: Grupos: invitar, entrar e importar (2 de 2)

**Qué gana la persona.** Correo, entrar con una invitación e importar de Splitwise o Tricount.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-entrar-e-importar-2`: ahí está cada diferencia con su captura.

## Arreglos

### Entrar a un grupo con una invitación (GRU-39, media)

- **En el iPhone:** Abres el enlace, pides entrar y ves «Esperando aprobación» o «Solicitud rechazada».
- **En la web:** El enlace lleva a descargar o abrir la app. Un grupo al que pediste entrar no sale hasta que te aprueban.
- **Ejemplo, y prueba de cierre:** Una amiga con Android recibe tu enlace y tiene cuenta web: no puede unirse.
- **Arreglo:** Permitir aceptar la invitación en la web y listar los grupos en espera.
- **Código iPhone:** `Yala/App/Views/Groups/GroupsContainerView.swift:1241`, `Yala/App/Views/Groups/GroupsContainerView.swift:537`, `Yala/App/Views/Groups/GroupCardView.swift:167`
- **Código Web:** `gateway/src/web/groupsReader.ts:79`, `Web/src/pages/invite.astro:322`

### Invitar: la web crea un enlace nuevo cada vez y solo deja copiarlo (GRU-21, baja)

- **En el iPhone:** Reutiliza el enlace vigente y abre Compartir con un mensaje listo.
- **En la web:** Genera otro enlace en cada apertura y ofrece «Copiar».
- **Ejemplo, y prueba de cierre:** Abres Invitar tres veces: en la web quedan tres enlaces vivos.
- **Arreglo:** Reutilizar el enlace vigente y compartir con el mensaje de la app.
- **Código iPhone:** `Yala/App/Views/Groups/GroupMembersView.swift:780`, `Yala/App/ViewModels/GroupDetailViewModel.swift:676`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:519`, `gateway/src/web/groupsWriter.ts:448`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Avance (2026-12-30, YAL-878, primera parte)

El servidor queda listo (SQL `web9_27`, gateway y Worker, con pruebas); **falta la pantalla** en la web, que va en la continuación.

- **GRU-21** — hecho en el servidor: «Invitar» reutiliza el enlace vigente. Falta abrir Compartir con el mensaje de la app.
- **GRU-39** — servidor listo, falta la pantalla.

## Resolución (2026-12-31, YAL-934)

- **GRU-39** — `yala-app.pe/invite` ofrece «Entrar desde la web»; la invitación aguanta el inicio de sesión y abre su hoja con los cuatro puntos. En la lista salen los grupos en espera y los rechazados, y «Tengo un enlace de invitación».
- **GRU-21** — «Invitar» enseña el mensaje de la app con su enlace: compartir (en el celular), copiar el mensaje o copiar el enlace.

Pruebas: `webapp/test/paridad3-grupos-administrar/`. En producción funciona cuando Dan aplique `web9_27` y despliegue el gateway y la web; hasta entonces la web contesta que todavía no se puede.
