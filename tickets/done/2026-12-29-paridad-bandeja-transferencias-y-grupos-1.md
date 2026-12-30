---
id: 2026-12-29-paridad-bandeja-transferencias-y-grupos-1
status: done
priority: high
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/bandejaMotor.ts
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/lecturas/bandeja.ts
  - webapp/supabase/ (migración nueva)
---
# Paridad app y web: Bandeja: transferencias, grupos y etiquetas (1 de 2)

**Qué gana la persona.** Un pendiente se guarda como transferencia o se lleva a un grupo, con sus etiquetas y su necesidad.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-transferencias-y-grupos-1`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### Los pendientes de grupo no se pueden completar en la web (BAN-03, alta)

- **En el iPhone:** Eliges cuenta y categoría de tu parte, registras un pago del grupo, aceptas un cambio de monto o enlazas el gasto con uno que ya apuntaste.
- **En la web:** Solo lectura: «Para completarlo y guardarlo, ábrelo en la Bandeja de tu iPhone.»
- **Ejemplo, y prueba de cierre:** Lucía añade una cena en «Viaje a Cusco» y te tocan S/ 40: en la web lo ves, pero no puedes elegir con qué cuenta lo pagas.
- **Arreglo:** En la web: hojas para cuenta y categoría, pago y cambio de monto de un pendiente de grupo, con su función en la base.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:385`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:991`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:283`, `webapp/src/client/app/bandejaMotor.ts:31`, `webapp/src/worker/escrituraBandeja.ts:153`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (29-dic-2026)

La web completa los pendientes de grupo con las mismas reglas que el iPhone: cuenta y categoría si pagaste tú, solo la categoría de tu parte si pagó otro, la cuenta de un pago, ajustar o dejar un cambio de monto, y enlazar con un registro que ya apuntaste. Lo fija `webapp/test/paridad2-bandeja/`. Necesita `web9_11_paridad_bandeja_grupos.sql` aplicado antes de desplegar; sin él siguen solo para leer. El aviso de «Partir» y el gasto de grupo programado quedan en `2026-12-29-bandeja-web-partir-y-gasto-de-grupo-programado`.
