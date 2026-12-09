---
id: 2026-12-08-restos-tasas-2-4
status: done
priority: medium
area: currency
created: 2026-12-08
updated: 2026-12-08
card: tablero-lote-restos-de-tasas-2-4-barrido-1-1-con-ngl5
source: lo que quedó fuera del lote L18 «Tasas de cambio que se corrigen solas» (PR #1395); encolado por Jürgen el 8-dic
---

# Lote restos de tasas 2.4

Cuatro piezas chicas, un PR contra `2.4`. Nada cambia a la vista salvo que el widget de inicio se pone al día antes.

| Pieza | Ticket | Card |
|---|---|---|
| El barrido 1:1 deja un canario con cuántas filas curó | `fx-repair-sweep-has-no-canary` | `tablero-el-barrido-que-corrige-tasas-1-1-antigua-pnkt` |
| Reparar importes fuera del arranque refresca el widget | `fx-repair-outside-boot-does-not-refresh-the-home-widget` | `tablero-reparar-importes-provisionales-fuera-del-jz0c` |
| Deshacer una importación reconvierte el saldo inicial | `import-undo-restores-initial-balance-date-without-reconverting` | `tablero-deshacer-una-importacion-devuelve-la-fec-cyka` |
| Cambiar la divisa de una cuenta avisa una sola vez | `account-currency-migration-posts-rates-notice-twice` | `tablero-cambiar-la-divisa-de-una-cuenta-avisa-do-6wjf` |

Pruebas nuevas en `YalaTests/LoteRestosTasas/` (4 suites, 12 casos), cada una con su mutante verificado. Detalle de cada
pieza en su ticket.
