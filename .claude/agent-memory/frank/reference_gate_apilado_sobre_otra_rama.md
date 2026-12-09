---
name: gate-apilado-sobre-otra-rama
description: Lote apilado o de rama de integración (2.3.1, 2.4) — los selectores del gate van con --base de esa rama, no origin/2.3
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Gate apilado sobre otra rama"
---

Encargo con `depende:` cuyo PR aún no entró en 2.3 (25-nov, lote 4 sobre el lote 3 de la Bandeja): la rama se apila con
`git reset --keep origin/<rama-de-la-que-depende>` antes del primer cambio, y al mergear el de abajo se rebasa.

**Why:** los dos tocaban `InboxViewModel`; partir de 2.3 era conflicto seguro. Y los selectores del gate miran contra
`origin/2.3`: `interfaz-de-lo-tocado.py` sin `--base` metía las clases del lote de abajo (ya pasadas en su gate).

**Lo mismo con un lote que parte de `2.3.1` (3-dic, lote L09):** `checklist-elegir.py` sin `--base origin/2.3.1` metió 10
ítems de código ajeno (todo lo de 2.3.1 que no está en 2.3) y dio «revisor aplica»; con la base real, exit 3. Igual
`interfaz-de-lo-tocado.py`. Y `git worktree` nace en `main`: `git reset --keep origin/2.3.1` antes del primer cambio.

**How to apply:** `interfaz-de-lo-tocado.py --base origin/<rama-de-abajo>`; al revisor de checklist, decirle que su
alcance es `git diff origin/<rama-de-abajo>`. El PR se abre contra 2.3 y dice en la primera línea que va apilado.

**Lo mismo con un lote de 2.3.1 o 2.4 (3-dic, lote E de Solo gastos):** los dos selectores siguen leyendo contra
`origin/2.3` y arrastran todo lo que la rama de integración lleva encima (clases e ítems de checklist de otros lotes ya mergeados). Con
`--base origin/2.3.1` (y `checklist-elegir.py --base origin/2.3.1 --reglas origin/2.3`) quedaron 21 clases y 0 ítems.
