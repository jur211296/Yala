---
id: 2026-12-30-paridad-pagos-asistente-web
status: backlog
priority: medium
area: "web, planning"
created: 2026-12-30
updated: 2026-12-30
source: Respuesta de Jürgen a CTA-32 (YAL-869), 30-dic-2026.
toca:
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/app/PagoDetalle.tsx
---
# Yala web: «Nuevo pago» paso a paso, como en el iPhone

**Qué gana la persona.** Crear un pago planificado en la web responde una pregunta por pantalla, con «Usar formulario» a mano.

**Decidido por Jürgen (30-dic-2026).** La web usa los mismos asistentes que el iPhone donde los haya.

**Por qué sigue abierto.** PAGO-26 se cerró en el PR #1810 con la frase resumen en el formulario, el mínimo del ticket; el asistente no se hizo. Presupuestos, Favoritos y «Nueva cuenta» ya lo tienen en la web. El de Grupos va en `2026-12-29-paridad-grupos-apuntar-con-ayuda`.

**De dónde copiar.**
- iPhone: `Yala/App/Views/Planning/AsistentePagoPlanificado/`.
- Web: `webapp/src/client/app/tarjeta/AsistenteCuenta.tsx` y `pasosDeCuenta.ts`.

**Listo cuando.** Las preguntas, su orden y lo que se guarda son los del iPhone, «Usar formulario» conserva lo respondido, y una prueba en `webapp/test/` fija los pasos.
