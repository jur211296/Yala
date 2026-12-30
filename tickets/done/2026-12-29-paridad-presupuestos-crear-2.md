---
id: 2026-12-29-paridad-presupuestos-crear-2
status: done
priority: low
area: "web, budgets"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/app/PresupuestoDetalle.tsx
  - webapp/src/client/app/Presupuestos.tsx
---
# Paridad app y web: Presupuestos: crear con alertas (2 de 2)

**Qué gana la persona.** Un presupuesto creado en la web avisa, y explica qué cuenta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-presupuestos-crear-2`: ahí está cada diferencia con su captura.

## Arreglos

### El detalle de la web dice que para crear o cambiar presupuestos uses el iPhone (PRE-29, baja)

- **En el iPhone:** No hay ese mensaje.
- **En la web:** Al pie dice «Para crear o cambiar uno, usa tu iPhone», pero la misma pantalla tiene Editar y Borrar.
- **Arreglo:** Web: quitar o corregir la nota en todos los idiomas.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetDetailView.swift:127`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:626`

### Los nombres de las opciones cambian entre app y web (PRE-30, baja)

- **En el iPhone:** «Único», «Eliminar presupuesto», y en la lista «Excedidos».
- **En la web:** «Fechas propias», «Borrar», y en Estado «En camino», «En riesgo», «Excedido».
- **Arreglo:** Web: usar las palabras de la app.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings:547`, `Yala/Resources/es.lproj/Localizable.strings:540`, `Yala/App/Logic/BudgetStatusCounter.swift:47`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:815`, `webapp/src/client/app/PresupuestoDetalle.tsx:874`, `webapp/src/client/app/PresupuestoDetalle.tsx:620`

### Al borrar un presupuesto, la web no aclara que tus gastos se quedan (PRE-31, baja)

- **En el iPhone:** Pregunta «¿Eliminar presupuesto?» y dice «Tus gastos no se borran: solo este límite».
- **En la web:** «Toca otra vez para borrar», sin decir qué pasa con los gastos.
- **Arreglo:** Web: añadir la frase.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetEditorView.swift:157`, `Yala/Resources/es.lproj/Localizable.strings:542`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:874`

### El mensaje de lista vacía es distinto (PRE-32, baja)

- **En el iPhone:** Dice qué tipo falta: «Aún no tienes presupuestos mensuales».
- **En la web:** Uno solo con la mascota: «Ponle un tope a lo que quieras cuidar».
- **Arreglo:** Sin cambio hasta que la web tenga selector de tipo; después, un vacío por tipo.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetsListView.swift:316`, `Yala/Resources/es.lproj/Localizable.strings:6785`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:177`, `webapp/src/client/i18n/areas/mascota.ts:19`

### Atajo para limpiar el presupuesto de prueba (PRE-33, baja)

- **En el iPhone:** Tras crear el primero pregunta «¿Era de prueba?» y lo borra si dices que sí.
- **En la web:** No lo pregunta.
- **Arreglo:** Dejarlo solo en la app salvo que la web tenga primeros pasos.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetsListView.swift:161`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:112`

### «Nueva meta» y «Nuevo presupuesto» no tienen el mismo estilo de botón en la web (PRE-53, baja)

- **En el iPhone:** El botón de crear es el mismo en toda Planificación.
- **En la web:** «Nueva meta» va en índigo relleno y «Nuevo presupuesto» en gris.
- **Arreglo:** Web: el mismo estilo en las dos pestañas.
- **Nota:** Ya anotada el 28-dic.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetasListView.swift:145`, `Yala/App/Views/Planning/BudgetsListView.swift:66`, `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:40-114`
- **Código Web:** `webapp/src/client/app/Metas.tsx:460`, `webapp/src/client/app/Presupuestos.tsx:126`, `webapp/src/client/app/Pagos.tsx:386`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-870)

Fuera la nota que mandaba al iPhone, en todos los idiomas. Se usan las palabras de la app: «Único», «Eliminar presupuesto», «Excedidos». Al eliminar se aclara «Tus gastos no se borran: solo este límite». El vacío es por tipo de período. El botón de crear es igual en Presupuestos, Pagos y Metas. PRE-33 se queda solo en la app: la web no tiene primeros pasos.

Pruebas: `webapp/test/paridad3-presupuestos/`. Capturas: `capturas/2026-12-30-paridad3-presupuestos/`. Se ve cuando Dan aplique la migración y despliegue la web.
