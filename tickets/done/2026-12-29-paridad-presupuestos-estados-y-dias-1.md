---
id: 2026-12-29-paridad-presupuestos-estados-y-dias-1
status: done
priority: high
area: "web, budgets"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - shared-core/src/logic/budgets.ts
  - webapp/src/client/app/PresupuestoDetalle.tsx
  - webapp/src/client/app/Presupuestos.tsx
  - webapp/src/worker/lecturas/presupuestos.ts
---
# Paridad app y web: Presupuestos: los mismos avisos y los mismos días (1 de 2)

**Qué gana la persona.** «En el límite» desde el 80 %, «Llegaste al límite» al 100 % justo y los días que quedan contando hoy.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-presupuestos-estados-y-dias-1`: ahí está cada diferencia con su captura.

## Arreglos

### A la web le falta un día en «días que quedan» (PRE-03, alta)

- **En el iPhone:** Cuenta hoy: el 29 de diciembre un presupuesto mensual dice «3 días»; el último día, «1 día».
- **En la web:** No cuenta hoy: dice «2 días», y el último día «Último día». En el mismo detalle, el cupo del día sí cuenta 3.
- **Ejemplo, y prueba de cierre:** 29 de diciembre, presupuesto mensual: app «3 días», web «2 días» arriba y «3 días» en el cupo.
- **Arreglo:** Contar hoy también en la web, en la lista y en el detalle; el cupo ya está bien.
- **Nota:** Visto en la captura del 29-dic: la misma hoja de la web dice «16 días» y, más abajo, «Quedan 17 días».
- **Código iPhone:** `Yala/App/Logic/Helpers/BudgetPeriodInterval.swift:104`, `Yala/App/ViewModels/BudgetsViewModel.swift:1055`, `Yala/Resources/es.lproj/Localizable.strings:7345`
- **Código Web:** `shared-core/src/logic/budgets.ts:191`, `webapp/src/worker/lecturas/presupuestos.ts:171`, `webapp/src/client/app/PresupuestoDetalle.tsx:57`, `webapp/src/client/app/PresupuestoDetalle.tsx:518`

### «En el límite» sale antes en la web: desde el 75 % y no desde el 80 % (PRE-01, media)

- **En el iPhone:** Un presupuesto pasa a naranja y «En el límite» desde el 80 % gastado.
- **En la web:** Pasa a ámbar y «En el límite» desde el 75 %, también en las barras del historial y en el aviso de la mascota.
- **Ejemplo, y prueba de cierre:** Límite S/ 1,000 y S/ 780 gastados (78 %): en la app va normal; en la web dice «En el límite».
- **Arreglo:** Web y núcleo: usar 80 % en el estado y en el color de las barras.
- **Nota:** El núcleo también lo usan el conector y Yala IA: revisar sus pruebas de referencia.
- **Código iPhone:** `Yala/App/Logic/BudgetStatusCounter.swift:40`, `Yala/App/Logic/BudgetStatusCounter.swift:48`
- **Código Web:** `shared-core/src/logic/budgets.ts:188`, `webapp/src/client/app/Presupuestos.tsx:61`, `webapp/src/client/app/PresupuestoDetalle.tsx:145`

### Gastar justo el límite: la app dice «Llegaste al límite» y la web lo trata como pasado (PRE-02, media)

- **En el iPhone:** Al 100 % exacto queda en naranja, entre los activos, con «Llegaste al límite».
- **En la web:** Al 100 % exacto pasa al grupo de los pasados, arriba, y en «Estado» dice «Excedido», aunque la cifra dice que quedan S/ 0.
- **Ejemplo, y prueba de cierre:** Límite S/ 1,000 y S/ 1,000 gastados.
- **Arreglo:** Núcleo: estado propio para el 100 % justo y «excedido» solo por encima. Web: su texto.
- **Código iPhone:** `Yala/App/Logic/BudgetStatusCounter.swift:47`
- **Código Web:** `shared-core/src/logic/budgets.ts:187`, `webapp/src/client/app/Presupuestos.tsx:100`, `webapp/src/client/app/PresupuestoDetalle.tsx:620`

### Un período cerrado en el que no gastaste todo dice «Te quedan» en la web (PRE-23, baja)

- **En el iPhone:** Dice «Te sobró».
- **En la web:** Dice «Te quedan», aunque el período ya terminó.
- **Ejemplo, y prueba de cierre:** Noviembre, S/ 800 de S/ 1,000: app «Te sobró S/ 200»; web «Te quedan S/ 200».
- **Arreglo:** Web: usar «Te sobró» cuando el período terminó.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetsListView.swift:364`, `Yala/Resources/es.lproj/Localizable.strings:7341`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:505`

### Lo que te pasaste va en rosa en la app y en ámbar en la web (PRE-26, baja)

- **En el iPhone:** La barra de un presupuesto pasado es rosa; el naranja queda para «En el límite».
- **En la web:** La barra es índigo hasta el límite y ámbar en lo que se pasó, el mismo color que «En el límite».
- **Arreglo:** Decidir un color de «Te pasaste» común; hoy en la web se confunde con «En el límite».
- **Nota:** Puede ser del rediseño de la web; confirmar.
- **Código iPhone:** `Yala/App/Logic/BudgetStatusCounter.swift:51`, `Yala/App/Views/Planning/BudgetDetailView.swift:231`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:117`, `webapp/src/client/app/PresupuestoDetalle.tsx:145`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-29 (YAL-826). Pruebas en `webapp/test/paridad-presupuestos/`.

- **PRE-03** Los días cuentan hoy en la lista, el detalle y el cupo: el 29 de diciembre, 3; el último día, «1 día».
- **PRE-01** «En el límite» desde el 80 %, también en las barras del historial y en el aviso de la Gota.
- **PRE-02** Al 100 % justo, «Llegaste al límite» (estado nuevo `al_limite`), entre los activos. «Te pasaste» solo por encima, con medio céntimo de holgura.
- **PRE-23** Un período cerrado dice «Te sobró».
- **PRE-26** Lo que te pasaste va en rosa en la barra, la cifra y el historial; el ámbar queda para el límite (decisión del 29-dic-2026).

El núcleo es el mismo del conector y Yala IA: sus estados y sus días cambian igual.
