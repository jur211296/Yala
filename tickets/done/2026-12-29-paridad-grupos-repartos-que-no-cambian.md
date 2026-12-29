---
id: 2026-12-29-paridad-grupos-repartos-que-no-cambian
status: done
priority: high
area: "web, groups"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - gateway/src/web/groupsWriter.ts
  - shared-core/src/logic/groupBalances.ts
  - webapp/src/client/app/GrupoGestion.tsx
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/worker/groups.ts
  - webapp/src/worker/groupsWrite.ts
---
# Paridad app y web: Grupos: editar un gasto no cambia lo que debe cada uno

**Qué gana la persona.** Corregir el nombre de un gasto en la web no mueve céntimos ni reparte la parte de quien ya salió.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-repartos-que-no-cambian`: ahí está cada diferencia con su captura.

## Arreglos

### El céntimo que sobra al repartir en partes iguales le toca a otra persona (GRU-01, alta)

- **En el iPhone:** El céntimo que sobra va a la primera persona de la lista en orden alfabético.
- **En la web:** El céntimo que sobra va primero a ti, porque la web te pone al inicio de la lista.
- **Ejemplo, y prueba de cierre:** S/ 10.00 a partes iguales entre Ana, Bruno y Carla; tú eres Carla. App: Ana 3.34, Bruno 3.33, Carla 3.33. Web: Carla 3.34, Ana 3.33, Bruno 3.33.
- **Arreglo:** Ordenar a los participantes igual en los dos lados antes de repartir (por nombre, sin ponerte a ti primero). El orden de pantalla puede quedarse como está.
- **Nota:** Afecta también a Dividir una boleta en un grupo. El cálculo del reparto es el mismo; cambia el orden de entrada.
- **Código iPhone:** `Yala/App/Logic/Calculators/GroupSplitCalculator.swift:50`, `Yala/App/Logic/Calculators/GroupSplitCalculator.swift:63`, `Yala/Services/Groups/GroupService.swift:1627`, `Yala/Services/Groups/GroupService.swift:1641`
- **Código Web:** `webapp/src/worker/groups.ts:558`, `shared-core/src/logic/groupSplit.ts:13`

### «Menos pagos» propone otras parejas cuando hay empates (GRU-02, alta)

- **En el iPhone:** Quien paga a quién sale con un desempate propio del iPhone.
- **En la web:** Con los mismos saldos, a veces propone que pague otra persona.
- **Ejemplo, y prueba de cierre:** Carla y Diego deben 50 cada uno a Ana y a Bruno. Los totales por persona son iguales, pero una de las dos dice «Carla paga 100 a Bruno y Diego 100 a Ana», y la otra «Carla 100 a Ana y Diego 100 a Bruno». En una simulación de 2,000 grupos con ese empate, difirió en 1,039.
- **Arreglo:** Desempatar en la web con el mismo identificador que usa el iPhone y comparar en céntimos.
- **Nota:** Simulación propia con node sobre una copia de las dos reglas; solo pasa cuando dos personas deben o reciben lo mismo.
- **Código iPhone:** `Yala/Services/Groups/DebtSimplificationService.swift:108`, `Yala/Services/Groups/DebtSimplificationService.swift:115`
- **Código Web:** `shared-core/src/logic/groupBalances.ts:212`, `shared-core/src/logic/groupBalances.ts:225`, `shared-core/src/logic/groupMemberRef.ts:41`

### Editar un gasto en la web cambia quién paga el céntimo, aunque solo corrijas el nombre (GRU-03, alta)

- **En el iPhone:** Si solo cambias la descripción, cada uno conserva lo que le tocaba.
- **En la web:** Al guardar vuelve a repartir en partes iguales con su propio orden y el céntimo cambia de persona.
- **Ejemplo, y prueba de cierre:** Gasto de S/ 10.00 creado en la app: Ana 3.34, Bruno 3.33, Carla 3.33. Carla corrige en la web «Taxi» por «Taxi aeropuerto»: queda Carla 3.34, Ana 3.33. Los saldos de todos se mueven un céntimo.
- **Arreglo:** Si no cambian importe ni participantes, conservar el reparto guardado tal cual.
- **Nota:** Leído en el código; no se guardó ningún gasto real.
- **Código iPhone:** `Yala/Services/Groups/GroupExpenseService.swift:172`, `Yala/App/Logic/Calculators/GroupSplitCalculator.swift:63`, `Yala/Services/Groups/GroupService.swift:1641`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:371`, `webapp/src/client/app/GrupoGestion.tsx:398`, `gateway/src/web/groupsWriter.ts:739`

### Editar en la web un gasto con alguien que ya salió se lo reparte a los demás (GRU-04, alta)

- **En el iPhone:** Conserva la parte de quien ya salió del grupo.
- **En la web:** Solo ofrece a los miembros activos: al guardar, la parte de quien salió pasa a los que quedan. Si fue quien pagó, no deja guardar.
- **Ejemplo, y prueba de cierre:** Hotel de S/ 90 entre Ana, Bruno y Carla (30 cada uno). Carla sale. Ana corrige el nombre en la web: queda 45 y 45 en vez de 30, 30 y 30.
- **Arreglo:** Incluir en la edición a quien ya participaba o pagó aunque haya salido, y aceptarlo en el servidor.
- **Código iPhone:** `Yala/Services/Groups/GroupExpenseService.swift:172`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:391`, `webapp/src/worker/groups.ts:556`, `gateway/src/web/groupsWriter.ts:719`

### La web ofrece «Saldar» con quien ya salió, y falla (GRU-27, media)

- **En el iPhone:** Entre otras personas, solo ofrece saldar si quien recibe sigue en el grupo.
- **En la web:** El botón sale en todas las deudas, y al guardar el servidor lo rechaza.
- **Ejemplo, y prueba de cierre:** Carla salió y Bruno le debe S/ 40: en la web pulsas «Saldar» y da error.
- **Arreglo:** Mostrar el botón solo si las dos personas siguen activas, como ya hace la ficha de una persona, o aceptar ese pago en el servidor.
- **Código iPhone:** `Yala/App/Views/Groups/GroupBalancesView.swift:476`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:1031`, `gateway/src/web/groupsWriter.ts:384`

### Saldar: la web deja cambiar quién paga a quién; la app, no (GRU-24, media)

- **En el iPhone:** Saldas una deuda concreta. Eliges «Todo» o «Una parte», ves cuánto queda y te avisa si pagas de más.
- **En la web:** Eliges quién paga, a quién y cuánto, sin ver lo que queda ni aviso si te pasas.
- **Ejemplo, y prueba de cierre:** Debes S/ 50 y escribes 500: la app avisa y pide «Saldar igualmente»; la web lo guarda y ahora te deben 450.
- **Arreglo:** Añadir a la web «Todo / Una parte», lo que queda y el aviso de exceso.
- **Código iPhone:** `Yala/App/Views/Groups/SettlementFormView.swift:659`, `Yala/App/Views/Groups/SettlementFormView.swift:654`, `Yala/App/Views/Groups/SettlementFormView.swift:690`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:426`, `webapp/src/client/app/Grupos.tsx:446`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Hecho el 2026-12-29 (YAL-824). Los seis arreglos están en la web, con su ejemplo como prueba en `webapp/test/paridad-grupos/`
y `gateway/test/paridad-grupos/`.

- **GRU-01, GRU-02:** la web reparte el céntimo y empareja «Menos pagos» con las reglas de la app.
- **GRU-03, GRU-04:** editar sin tocar el importe ni quién participa conserva las partes, también las de quien salió.
- **GRU-27:** «Saldar» no sale si una de las dos personas ya no está en el grupo.
- **GRU-24:** Saldar ofrece «Todo» o «Una parte», dice lo que queda y avisa si se paga de más.

Para que funcione editar un gasto con quien salió hay que aplicar `webapp/supabase/web9_04_editar_gasto_con_quien_salio.sql`
y después desplegar el gateway.
