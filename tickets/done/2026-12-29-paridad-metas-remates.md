---
id: 2026-12-29-paridad-metas-remates
status: done
priority: low
area: "web, budgets"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Metas.tsx
  - webapp/src/client/i18n/areas/metas.ts
  - webapp/src/worker/escrituraPlanificacion.ts
---
# Paridad app y web: Metas: fechas y textos

**Qué gana la persona.** No deja poner una fecha pasada y avisa si lo mensual no alcanza.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-metas-remates`: ahí está cada diferencia con su captura.

## Arreglos

### El formulario de la web no dice si lo mensual te alcanza para la fecha (PRE-44, baja)

- **En el iPhone:** Mientras escribes dice «Te faltan S/ X al mes para…» y qué dinero no se reparte.
- **En la web:** No hay ese cálculo; se ve después, en el detalle.
- **Arreglo:** Web: enseñar el mismo cálculo bajo «Al mes».
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetaEditorView.swift:143`, `Yala/App/Views/Planning/Metas24/MetaEditorView.swift:185`
- **Código Web:** `webapp/src/client/app/Metas.tsx:693`

### «Agregar» sigue activo en una meta cumplida en la web (PRE-47, baja)

- **En el iPhone:** El botón se apaga cuando la meta está cumplida.
- **En la web:** Se puede pulsar.
- **Arreglo:** Web: desactivarlo si está cumplida.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetaDetailView.swift:156`
- **Código Web:** `webapp/src/client/app/Metas.tsx:549`

### La web deja poner una fecha de meta que ya pasó (PRE-48, baja)

- **En el iPhone:** Solo deja elegir de hoy en adelante; al activarla propone un año.
- **En la web:** Admite cualquier fecha y empieza vacía.
- **Ejemplo, y prueba de cierre:** Meta para el 1 de enero de 2020: la web la guarda.
- **Arreglo:** Web: mínimo hoy en el campo y en el servidor.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetaEditorView.swift:75`
- **Código Web:** `webapp/src/client/app/Metas.tsx:690`

### La cabecera de Metas no tiene barra de avance en la web (PRE-49, baja)

- **En el iPhone:** «En tus metas» lleva una barra con el avance del total.
- **En la web:** Solo las cifras.
- **Arreglo:** Web: añadir la barra.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetasListView.swift:151`
- **Código Web:** `webapp/src/client/app/Metas.tsx:151`

### Los textos de Metas cambian entre app y web (PRE-51, baja)

- **En el iPhone:** «Eliminar meta», «Con fecha», «De lo que entre, al mes», «Puedes mover hasta S/ X», y una explicación de qué hacen Retirar y Usar.
- **En la web:** «Borrar», «Para cuándo», «Al mes», «Disponible: S/ X», sin esa explicación.
- **Arreglo:** Web: usar las palabras de la app y añadir la explicación.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetaDetailView.swift:46`, `Yala/App/Views/Planning/Metas24/MetaDetailView.swift:114`, `Yala/App/Views/Planning/Metas24/MetaEditorView.swift:75`
- **Código Web:** `webapp/src/client/app/Metas.tsx:561`, `webapp/src/client/app/Metas.tsx:690`, `webapp/src/client/app/Metas.tsx:693`

### El vacío de Metas no dice que primero necesitas una cuenta (PRE-52, baja)

- **En el iPhone:** Sin cuentas dice «Agrega una cuenta»; con cuentas, «Sin metas» y cómo se llenan.
- **En la web:** Siempre «¿Para qué quieres ahorrar?» con «Nueva meta», aunque no haya cuentas.
- **Arreglo:** Web: vacío propio cuando no hay cuentas.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetasListView.swift:107`
- **Código Web:** `webapp/src/client/app/Metas.tsx:481`, `webapp/src/client/i18n/areas/mascota.ts:22`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (30-dic-2026, YAL-871)

Los seis arreglos están hechos en la web; en la app no cambió nada de Metas. Ninguno venía hecho de otra ola.

- **PRE-44:** bajo «De lo que entre, al mes», el formulario dice «Te faltan S/ 416.67 al mes para enero de 2028.» con el cálculo del detalle, y
  explica qué dinero no se reparte. Cuenta lo que apartas para empezar, también en otra moneda.
- **PRE-47:** «Agregar» se apaga con la meta cumplida; tampoco se llega a él desde la hoja de «Retirar».
- **PRE-48:** el ejemplo (1 de enero de 2020) ya no se guarda: lo frenan el campo y el servidor. Al activar «Con fecha» propone dentro de un año.
  Una meta que ya tenía la fecha pasada se puede seguir editando.
- **PRE-49:** «En tus metas» lleva su barra, una por moneda.
- **PRE-51:** los textos son los de `Metas24.strings` en los 16 idiomas, con la explicación de Retirar y Usar; una prueba los compara.
- **PRE-52:** sin cuentas propias dice «Agrega una cuenta», con un botón a Cuentas.

Pruebas: `webapp/test/paridad3-metas-categorias/metas.test.ts`. Capturas: `capturas/2026-12-30-paridad3-metas-categorias/`.
