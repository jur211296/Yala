---
name: medir-trabajos-de-actions-sin-duplicar
description: Al medir trabajos de GitHub Actions con filter=all, un relanzamiento copia los trabajos ya hechos y se cuentan dos veces; hay que quitar duplicados antes de hablar de ocupación o minutos
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: Medir trabajos de Actions sin duplicar
---

`actions/runs/<id>/jobs?filter=all` devuelve, en cada intento, también los trabajos que ese intento no repitió, con
otro id y las mismas horas. El 23-dic-2026 eso daba 14 Mac a la vez; sin duplicados, 5. Se quitan por
`(run, name, started_at, completed_at, runner_id)`.

Para saber si un trabajo sin máquina es cola nuestra o de GitHub: cuenta los Mac ocupados en sus últimos 15 min. Con
menos de 5, es GitHub. Relacionado: [[notas-testflight-sin-emoji-y-runner-sin-maquina]].
