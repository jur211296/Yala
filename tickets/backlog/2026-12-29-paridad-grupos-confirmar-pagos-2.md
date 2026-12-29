---
id: 2026-12-29-paridad-grupos-confirmar-pagos-2
status: backlog
priority: high
area: "web, groups"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/GastoGrupo.tsx
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/groups.ts
  - webapp/src/worker/groupsWrite.ts
---
# Paridad app y web: Grupos: confirmar pagos y ver dónde quedó (2 de 2)

**Qué gana la persona.** Quien recibe un pago lo confirma en la web, y lo apuntado llega a tus cuentas sin abrir el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-confirmar-pagos-2`: ahí está cada diferencia con su captura.

## Arreglos

### Lo que apuntas en la web no llega a tus cuentas hasta abrir la app (GRU-08, alta)

- **En el iPhone:** Eliges la cuenta y el gasto o el pago sale en tus registros al guardar.
- **En la web:** No pide cuenta ni lo dice: tu parte y el dinero que salió no aparecen en Registros, Panel ni Bandeja hasta que abres Yala en el iPhone.
- **Ejemplo, y prueba de cierre:** Pagas S/ 90 por tres y lo apuntas en la web: tu saldo en la web sigue igual. Al abrir la app te deja un pendiente en la Bandeja para elegir la cuenta.
- **Arreglo:** Pedir la cuenta en la web y crear el registro en el servidor. Mientras tanto, avisar que falta completar el gasto en el iPhone.
- **Nota:** Los pendientes de grupo de la Bandeja tampoco se pueden completar en la web.
- **Código iPhone:** `Yala/App/Views/Groups/GroupExpenseFormView.swift:505`, `Yala/App/Views/Groups/GroupExpenseFormView.swift:1097`, `Yala/App/Views/Groups/SettlementFormView.swift:306`, `Yala/Services/Groups/GroupTransactionBridge.swift:174`, `Yala/Services/Groups/GroupTransactionBridge.swift:1260`, `Yala/Services/Groups/GroupTransactionBridge.swift:1360`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:326`, `webapp/src/client/app/Grupos.tsx:426`, `webapp/src/worker/lecturas/bandeja.ts:372`

### Un pago sin confirmar no dice quién lo apuntó (GRU-35, baja)

- **En el iPhone:** En la deuda avisa del pago pendiente, y el pago dice quién falta que confirme y quién lo registró.
- **En la web:** El pago dice «por confirmar» y hay un aviso general arriba.
- **Ejemplo, y prueba de cierre:** Bruno apuntó un pago de Ana a Carla: en la web no se sabe que fue Bruno.
- **Arreglo:** Añadir quién lo registró y el aviso junto a la deuda.
- **Código iPhone:** `Yala/App/Views/Groups/GroupBalancesView.swift:529`, `Yala/App/Views/Groups/GroupBalancesView.swift:744`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:706`, `webapp/src/client/app/Grupos.tsx:995`

### El detalle de un gasto no dice dónde quedó en tus cuentas (GRU-59, baja)

- **En el iPhone:** «En tus finanzas» enseña la cuenta y lleva a tu registro.
- **En la web:** No aparece.
- **Ejemplo, y prueba de cierre:** Pagaste la cena con la tarjeta: en la web el gasto no lo dice.
- **Arreglo:** Añadir el bloque con el registro enlazado.
- **Código iPhone:** `Yala/App/Views/Groups/GroupExpenseDetailSheet.swift:468`
- **Código Web:** `webapp/src/client/app/GastoGrupo.tsx:1`

### Después de guardar un gasto, la app te deja seguir (GRU-61, baja)

- **En el iPhone:** Pantalla de éxito con «Agregar otro gasto» y «Partir tu parte».
- **En la web:** Cierra la hoja y muestra un aviso.
- **Ejemplo, y prueba de cierre:** Apuntar cinco gastos de un viaje: en la web hay que volver a abrir la hoja cada vez.
- **Arreglo:** Añadir «Agregar otro» al aviso.
- **Código iPhone:** `Yala/App/Views/Groups/GroupExpenseFormView.swift:217`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:868`

### Deshacer justo después de saldar (GRU-26, baja)

- **En el iPhone:** Aparece «Deshacer» unos segundos.
- **En la web:** No hay; toca ir a Pagos y eliminar el pago.
- **Ejemplo, y prueba de cierre:** Saldas por error S/ 50: en la web son tres pasos más.
- **Arreglo:** Añadir «Deshacer» al aviso de pago guardado.
- **Código iPhone:** `Yala/App/Views/Groups/GroupDetailView.swift:583`, `Yala/App/ViewModels/GroupDetailViewModel.swift:613`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:866`, `webapp/src/client/app/GrupoGestion.tsx:547`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
