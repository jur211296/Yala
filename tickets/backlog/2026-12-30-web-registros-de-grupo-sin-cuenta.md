---
id: 2026-12-30-web-registros-de-grupo-sin-cuenta
status: backlog
priority: low
area: "web, grupos"
created: 2026-12-30
updated: 2026-12-30
source: Sesión de YAL-893 (salud financiera en la web).
toca:
  - webapp/supabase/
  - webapp/src/worker/lecturas/sinCuenta.ts
  - webapp/src/worker/escrituraSinCuenta.ts
---
# Yala web: los registros de grupo que quedaron sin cuenta no salen en el aviso

**Qué pasa.** Si pagaste un gasto de grupo con una cuenta y la eliminaste, ese registro queda sin cuenta. El iPhone lo incluye en
«Registros sin cuenta» cuando puede probar que es la parte que salió de tu cuenta (`GroupLegKindLogic`); la web no lo cuenta ni lo mueve.

**Por qué quedó fuera (YAL-893).** La prueba sale de los gastos del grupo, que la web lee por el gateway, y al moverlo hay que rehacer lo que
apunta ese gasto. Moverlo sin la prueba puede contar el gasto dos veces.

**Mientras tanto.** El aviso del iPhone sí lo incluye, y moverlo allí lo arregla también en la web.
