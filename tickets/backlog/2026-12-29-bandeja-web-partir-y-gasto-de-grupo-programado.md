---
id: 2026-12-29-bandeja-web-partir-y-gasto-de-grupo-programado
status: backlog
priority: low
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-29
source: Encontrado al cerrar YAL-852 (BAN-03 a BAN-16).
toca:
  - webapp/src/client/app/BandejaGrupo.tsx
  - webapp/src/worker/escrituraBandejaGrupos.ts
  - webapp/src/worker/lecturas/bandeja.ts
  - webapp/supabase/ (migración nueva)
---
# Bandeja web: el aviso de «Partir» y el gasto de grupo programado

**Qué gana la persona.** Los dos pendientes de grupo que la web todavía manda al iPhone se resuelven ahí mismo.

## Qué pasa hoy

La web ya completa un gasto o un pago de grupo, acepta un cambio de monto y enlaza con un registro (YAL-852). Quedan dos avisos solo para leer, con «ábrelo en la Bandeja de tu iPhone»:

1. **Tus líneas ya no suman tu parte.** Partiste tu parte de una cena en dos categorías y alguien cambió el gasto. La web ya sabe partir tu parte desde el gasto del grupo (YAL-850), pero el aviso de la Bandeja no lleva ahí.
2. **Gasto de grupo programado.** Llega el día de un gasto que se repite en el grupo y hay que confirmarlo.

## Cómo se sabe que está listo

- El aviso de líneas se resuelve en la web y las líneas vuelven a sumar tu parte.
- El gasto programado se confirma en la web y aparece en el grupo una sola vez, aunque el iPhone también esté abierto.
