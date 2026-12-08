---
id: 2026-12-08-lote-l22-vaciar-datos-2-4
status: done
priority: high
area: "groups, sync, settings"
created: 2026-12-08
updated: 2026-12-08
card: tablero-lote-l22-vaciar-datos-sin-duplicar-gasto-s3js
source: "roadmap 2.4, puesto 14 (docs/roadmap/2.4/README.md)"
---

# Lote L22 · «Vaciar datos» sin duplicar gastos de grupo (2.4)

Ocho cards, todas inferidas en septiembre-octubre leyendo código. Medidas de nuevo sobre `origin/2.4` el 2026-12-08.

| Card | Ticket | Qué quedó |
|---|---|---|
| Dos vaciados seguidos en dos dispositivos | `consecutive-wipes-whole-convergence-ignores-the-second-division` | **Arreglado**: la entera de un borrado cede ante el reparto nuevo. Prueba con mutante. → done |
| Complemento del vaciado puenteado dos veces | `wipe-division-complement-can-be-bridged-twice` | **Ya resuelto** por 9o4n (PR 623) y la limpieza de sobrantes (PR 911). Prueba del escenario con mutante. → done |
| Relevo de 72 h que se cruza con el origen | `wipe-division-takeover-can-cross-a-late-origin-before-the-mirror` | Dinero doble ya frenado (marca de aprobación, PR 288; prueba con mutante). Queda la pata virtual repetida de una liquidación: opciones. |
| Receptor tardío que infiere por fechas | `late-remote-wipe-infers-the-origin-converged-from-row-dates` | Sin dinero doble desde 9o4n y la limpieza de sobrantes. Recomendado B (dejarlo / descartar). |
| Petición dormida de un vaciado en solo-grupos | `dormant-convergence-request-from-a-groups-only-wipe` | La recomendación del triage perdería patas: no se aplicó. Opciones. |
| Señal de vaciado quemada en la ventana del eje | `remote-wipe-signal-is-burned-even-when-the-session-ignores-it` | Sin cambios; depende del hermano `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`. |
| Supervivientes que apuntan a lo que el origen borró | `late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted` | Conservar en el corte no basta (el borrado llega por el espejo). Opciones. |
| Libro de conservados y borradores | `groups-detach-ledger-cannot-verify-conserved-drafts` | Pide campo de schema con deploy coordinado. Opciones. |

Hallazgo abierto: `group-case-b-two-pointer-drafts-classify-both-virtual-legs`.

## Decisiones de Jürgen (2026-12-08, en el chat)

Aprobó las seis recomendaciones: pata repetida de una liquidación → A (lote propio); receptor que deduce por fechas → B
(ticket descartado); petición dormida al restaurar → B (lote propio); señal quemada → C (se cierra con el hermano);
supervivientes → B, resucitar (lote propio); borradores conservados → A (espera al enlace del hermano).
