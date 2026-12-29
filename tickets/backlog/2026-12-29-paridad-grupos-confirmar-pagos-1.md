---
id: 2026-12-29-paridad-grupos-confirmar-pagos-1
status: backlog
priority: high
area: "web, groups"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/worker/groupsWrite.ts
---
# Paridad app y web: Grupos: confirmar pagos y ver dónde quedó (1 de 2)

**Qué gana la persona.** Quien recibe un pago lo confirma en la web, y lo apuntado llega a tus cuentas sin abrir el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-confirmar-pagos-1`: ahí está cada diferencia con su captura.

## Arreglos

### Confirmar o rechazar un pago que te hicieron (GRU-06, alta)

- **En el iPhone:** «Sí, lo recibí» y «No me llegó».
- **En la web:** Solo avisa «Confírmalo desde tu iPhone».
- **Ejemplo, y prueba de cierre:** Bruno apunta por Ana un pago de S/ 50 a Carla. Mientras Carla no lo confirme, la deuda sigue en S/ 50; en la web Carla no puede cerrarla.
- **Arreglo:** Poner los dos botones en el aviso de pago pendiente y su escritura en el servidor.
- **Código iPhone:** `Yala/App/Views/Groups/GroupBalancesView.swift:253`, `Yala/App/ViewModels/GroupDetailViewModel.swift:564`, `Yala/App/ViewModels/GroupDetailViewModel.swift:577`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:995`, `webapp/src/client/app/Grupos.tsx:706`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
