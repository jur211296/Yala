---
id: 2026-12-29-paridad-personas
status: done
priority: medium
area: "web, groups"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/GrupoEstadisticas.tsx
  - webapp/src/client/app/Personas.tsx
  - webapp/src/worker/lecturas/personas.ts
---
# Paridad app y web: Personas: abrir, añadir y saldar todo

**Qué gana la persona.** Abres un gasto desde la persona, la añades sin grupo y saldas todo de una vez.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-personas`: ahí está cada diferencia con su captura.

## Arreglos

### Abrir, editar o añadir un gasto desde una persona (GRU-45, media)

- **En el iPhone:** Tocas un gasto y ves su reparto; puedes editarlo o apuntar uno nuevo con esa persona.
- **En la web:** Los gastos son filas que no se abren y no hay «Nuevo gasto».
- **Ejemplo, y prueba de cierre:** Quieres saber cómo se dividió la cena con Bruno: en la web hay que ir al grupo y buscarla.
- **Arreglo:** Abrir la misma hoja de detalle que en el grupo y añadir «Nuevo gasto».
- **Código iPhone:** `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:337`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:360`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:610`
- **Código Web:** `webapp/src/client/app/Personas.tsx:304`, `webapp/src/client/app/Grupos.tsx:668`

### Añadir una persona sin crear un grupo (GRU-46, media)

- **En el iPhone:** «Añadir persona» para llevar cuentas de dos.
- **En la web:** Solo se ven las que ya existen.
- **Ejemplo, y prueba de cierre:** Quieres apuntar gastos con tu hermana: en la web no puedes empezar.
- **Arreglo:** Añadir el alta de persona a la web.
- **Código iPhone:** `Yala/App/Views/Groups/GroupsContainerView.swift:1038`
- **Código Web:** `webapp/src/client/app/Personas.tsx:326`, `webapp/src/client/app/Personas.tsx:347`

### Saldar todo con una persona de una vez (GRU-49, media)

- **En el iPhone:** «Saldar todo» cierra lo de todos los grupos que comparten, y se puede deshacer.
- **En la web:** Se salda grupo por grupo.
- **Ejemplo, y prueba de cierre:** Compartes tres grupos con Ana y le debes en los tres: un paso en la app, tres en la web.
- **Arreglo:** Reutilizar «Marcar todo como pagado» en la ficha de la persona.
- **Código iPhone:** `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:432`, `Yala/App/Views/Compartido/CompartidoSettleAllSheet.swift:27`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:501`
- **Código Web:** `webapp/src/client/app/Personas.tsx:266`, `webapp/src/client/app/Grupos.tsx:426`

### Estadísticas de lo que compartes con una persona (GRU-50, baja)

- **En el iPhone:** Pestaña con el total juntos, categorías y reparto por grupo.
- **En la web:** Solo Saldos, Gastos y Pagos.
- **Ejemplo, y prueba de cierre:** Cuánto gastaste con tu pareja este año: solo en la app.
- **Arreglo:** Reutilizar las estadísticas de grupo con los gastos de la persona.
- **Código iPhone:** `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:174`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:540`
- **Código Web:** `webapp/src/client/app/Personas.tsx:182`, `webapp/src/client/app/Grupos.tsx:565`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Hecho el 30-dic-2026 (YAL-880), en Yala web:

- **GRU-45:** cada gasto de la persona se abre con la hoja de detalle del grupo, con editar y eliminar, y «Nuevo gasto» nace en lo de ustedes dos o en el grupo elegido.
- **GRU-46:** «Añadir persona» pide el nombre y ofrece invitarla. Necesita `webapp/supabase/web9_28_paridad_personas.sql`.
- **GRU-49:** «Saldar todo» apunta un pago por grupo y moneda, todos o ninguno, y se puede deshacer.
- **GRU-50:** pestaña Estadísticas con el total juntos, categorías, quién puso más, tendencia y «Por grupo».

Pruebas: `webapp/test/paridad3-personas-grupos/`. Capturas: `capturas/2026-12-30-paridad3-personas-grupos/`.
