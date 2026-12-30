---
id: 2026-12-29-paridad-metas-usar-y-empezar
status: done
priority: high
area: "web, budgets"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Metas.tsx
  - webapp/src/worker/escrituraPlanificacion.ts
---
# Paridad app y web: Metas: usar el dinero y empezar con lo que ya tienes

**Qué gana la persona.** Pagas algo con una meta, dices de cuál salió y la creas con lo ya ahorrado.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-metas-usar-y-empezar`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede «Usar» el dinero de una meta en la web (PRE-39, alta)

- **En el iPhone:** «Usar» registra el gasto pagado con la meta: monto, descripción, cuenta, categoría y fecha. Baja la meta y no cuenta en tu presupuesto.
- **En la web:** No está el botón; al pie dice «Para usar el dinero de una meta, usa tu iPhone». Registrar el gasto por separado sí cuenta en el presupuesto y no baja la meta.
- **Ejemplo, y prueba de cierre:** Meta Viaje con S/ 2,000 y un pasaje de S/ 800: en la app queda en S/ 1,200 y el presupuesto no se mueve; registrado en la web, la meta sigue en S/ 2,000 y el presupuesto suma S/ 800.
- **Arreglo:** Web: añadir la hoja «Usar» y su guardado, con la marca de gasto de meta.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetaDetailView.swift:164`, `Yala/App/Views/Planning/Metas24/MetaHojas.swift:152`, `Yala/App/ViewModels/BudgetsViewModel.swift:867`
- **Código Web:** `webapp/src/client/app/Metas.tsx:487`, `webapp/src/client/app/Metas.tsx:546`, `shared-core/src/logic/budgets.ts:126`

### Una meta creada en la web no puede empezar con el dinero que ya tienes (PRE-40, media)

- **En el iPhone:** «Para empezar, de lo que ya hay» aparta una parte del saldo actual de tus cuentas; no cuenta como ritmo.
- **En la web:** No está: la meta nace en cero. Si luego agregas el dinero a mano, cuenta como aporte y tu ritmo sube.
- **Ejemplo, y prueba de cierre:** Aportas S/ 300 al mes y ya tenías S/ 3,000: con el apartado inicial de la app el ritmo sigue en S/ 300; agregándolos en la web, al mes siguiente el ritmo dice S/ 3,300 y la fecha estimada se adelanta.
- **Arreglo:** Web: añadir la sección al crear y guardar el reparto inicial.
- **Nota:** El caso sale de leer los dos cálculos, que son iguales; no se ejecutó.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetaEditorView.swift:109`, `Yala/App/Logic/Metas24/MetasCalculo.swift:305`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:416`, `webapp/src/client/app/Metas.tsx:683`, `webapp/src/worker/lecturas/metasCalculo.ts:243`

### No se puede decir de qué meta salió el dinero cuando baja una cuenta (PRE-41, media)

- **En el iPhone:** El aviso se toca: «¿De qué meta salen?» y repartes la baja.
- **En la web:** Sale el mismo aviso como texto, sin botón.
- **Ejemplo, y prueba de cierre:** Una cuenta baja S/ 500 más de lo que tenía sin asignar: en la web lo ves pero no lo resuelves.
- **Arreglo:** Web: hoja para elegir de qué metas sale.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetasListView.swift:186`, `Yala/App/Views/Planning/Metas24/MetaHojas.swift:277`
- **Código Web:** `webapp/src/client/app/Metas.tsx:184`

### No se puede poner la TREA ni registrar intereses de una cuenta de ahorro en la web (PRE-43, media)

- **En el iPhone:** Al tocar una cuenta pones su TREA, si es depósito a plazo y cuándo vence, ves el interés que daría y registras el que te pagaron.
- **En la web:** Las cuentas no se tocan; la TREA solo se ve si ya la pusiste.
- **Arreglo:** Web: hoja de la cuenta con TREA, depósito a plazo y «registrar interés».
- **Nota:** Tampoco hay otra pantalla de la web que guarde la TREA.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetasListView.swift:246`, `Yala/App/Views/Planning/Metas24/MetaHojas.swift:352`, `Yala/App/Views/Planning/Metas24/MetaHojas.swift:460`
- **Código Web:** `webapp/src/client/app/Metas.tsx:192`, `webapp/src/worker/lecturas/metas.ts:228`

### Falta el atajo «Repartir» para el dinero sin asignar (PRE-42, baja)

- **En el iPhone:** «Tienes S/ X sin asignar» se toca y eliges meta y monto.
- **En la web:** El aviso es solo texto; hay que pulsar «Agregar» en la tarjeta de una meta y elegir la cuenta.
- **Ejemplo, y prueba de cierre:** Dinero sin asignar en una cuenta: en la app se toca el aviso; en la web se va al botón «Agregar» de una meta.
- **Arreglo:** Web: botón «Repartir» que abra la hoja de agregar con la cuenta puesta y la meta por elegir.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetasListView.swift:209`, `Yala/App/Views/Planning/Metas24/MetaHojas.swift:38`
- **Código Web:** `webapp/src/client/app/Metas.tsx:185`, `webapp/src/client/app/Metas.tsx:725`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-851)

- **PRE-39.** «Usar» en el detalle de la meta. Con el ejemplo: la meta Viaje baja de S/ 2,000 a S/ 1,200 y el presupuesto no se mueve.
- **PRE-40.** Al crear una meta, «Para empezar, de lo que ya hay» aparta una parte de cada cuenta. Con el ejemplo: con S/ 3,000 apartados el
  ritmo sigue en S/ 300 al mes; agregados a mano, sube a S/ 3,300. El caso, que el ticket dejó sin ejecutar, queda fijado con una prueba.
- **PRE-41.** El aviso de la cuenta que bajó tiene su botón: se elige la meta y, si tenía menos, la hoja sigue con lo que falta.
- **PRE-42.** «Repartir» abre la hoja de agregar con la cuenta puesta y la meta por elegir.
- **PRE-43.** Las cuentas se tocan: TREA, depósito a plazo y cuándo vence, el interés que daría y «Registrar interés», que se reparte entre
  las metas de la cuenta.
