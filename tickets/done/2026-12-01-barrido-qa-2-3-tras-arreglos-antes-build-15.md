---
id: 2026-12-01-barrido-qa-2-3-tras-arreglos-antes-build-15
status: done
priority: high
area: "qa, grupos, inicio de sesión, activación, dividir-boleta"
created: 2026-12-01
updated: 2026-12-01
source: "encargo 2026-12-01-barrido-qa-2-3-tras-arreglos-antes-build-15"
---

# Segundo barrido de la 2.3 en el iPhone 14 tras los arreglos, antes de la build 15

Sobre `origin/2.3` del 1-dic (`d2b8e16b94`) más los dos PR de arreglos aún en cola, con Yala Dev en el iPhone 14 por
Device MCP contra staging. Detalle: `docs/qa/barrido-2-3-tras-arreglos-antes-build-15/lista.md`; lo que queda para
Jürgen (nada en el iPhone, tres vistos buenos): `tanda.md`. Decisiones del Paso 0 en el encargo.

- **Los dos arreglos pasan en el iPhone 14.** «Solo crear mi cuenta» con Google entra en ~3 s como usuario nuevo;
  activar Yala completo desde solo Grupos en la nube llega al Panel; Dividir una boleta reparte «Entre todos» entre toda
  la mesa con la boleta real.
- **Flujos críticos repetidos:** Google por las dos puertas (nuevo y que vuelve, dos veces), crear grupo, gasto de grupo,
  registro personal, Dividir una boleta con foto y texto. La voz real no se pudo (el iPhone no oye el Mac); el dictado no
  cambió desde el QA guiado del 30-nov.
- **Cards nuevas:** H7, los gastos de grupo traídos al activar cambiaban de forma al volver a entrar y pasaban a la
  Bandeja (alta, 2.3; Jürgen pidió arreglarlo antes de la build 15: hecho en esta sesión, PR #1275, card en done); H6, Nuevo registro sin cuentas no deja crear una (media, 2.4); H8, redondeo por línea en
  Dividir una boleta (baja, 2.4).
- Pruebas del barrido: ninguna de código (los dos PR de la mañana corren su CI). Las del arreglo de H7 van en su PR:
  unitarias 122 en 10 suites e interfaz 47 en 13 clases, en verde.
