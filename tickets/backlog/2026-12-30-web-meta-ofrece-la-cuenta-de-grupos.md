---
id: 2026-12-30-web-meta-ofrece-la-cuenta-de-grupos
status: backlog
priority: low
area: "web, budgets"
created: 2026-12-30
updated: 2026-12-30
source: Visto al hacer YAL-871 (metas y categorías iguales en la app y la web).
toca:
  - webapp/src/client/app/Metas.tsx
---
# «Nueva meta» en la web ofrece la cuenta de Grupos y luego no deja guardar

**Qué pasa.** En la web, «Cuentas que la llenan» enseña también «Grupos PEN», la cuenta que Yala usa para tus grupos. Si la eliges, al guardar
dice «Elige al menos una cuenta.». La app no la ofrece (`MetasServicio.leer` deja fuera las de sistema).

**Arreglo.** Quitarla de la lista. `/api/registros/filtros` no dice cuál es de sistema; `/api/metas/disponible`, que el formulario ya pide al
crear, solo trae las que valen.

**Cómo se sabe que está listo.** Con una cuenta de Grupos, el formulario de la web enseña las mismas cuentas que el iPhone.
