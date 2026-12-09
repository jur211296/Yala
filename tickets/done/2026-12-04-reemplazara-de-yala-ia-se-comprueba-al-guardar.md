---
id: 2026-12-04-reemplazara-de-yala-ia-se-comprueba-al-guardar
status: done
priority: medium
area: "ai-chat, groups"
created: 2026-12-04
updated: 2026-12-04
card: tablero-pulido-2-3-1-favorito-marcado-al-cerrar-xrcy
source: "encargo pulido 2.3.1 (barrido de QA de 2.3.1)"
---

# «Anotar deuda» de Yala IA puede reemplazar algo que el aviso no enseñó

El aviso «Reemplazará…» se calculaba al pintar la tarjeta. Si lo de debajo cambiaba antes de confirmar, se guardaba sin enseñarlo.

## Hecho cuando

Al guardar se vuelve a comprobar. Si hay algo que reemplazar que no se vio, se enseña el aviso y se pide confirmar otra vez. Si la consulta falla, error y no se guarda.

## Resolución

`ChatGuidedReplaceGate` decide con lo que se enseñó y lo que hay al guardar. Si lo de ahora ya estaba en el aviso, guarda. Si no, enseña el aviso nuevo con «Mientras confirmabas, cambió lo que esta deuda reemplaza…» (`iaGuided.debt.replacesChanged`, 16 idiomas). Si la consulta falla, error y no guarda. «Saldo inicial» de Grupos tiene la misma carrera en su formulario, no en `InitialBalanceService`: queda en `2026-12-04-saldo-inicial-grupos-reemplazo-al-guardar`. Prueba: `YalaTests/Pulido231Hallazgos/ReemplazoDeudaYalaIATests`.
