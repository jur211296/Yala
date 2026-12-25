---
name: vigilar-el-ci-por-numero-de-corrida
description: Un vigilante de CI se ata al número de corrida y al commit, no a «la última de la rama»; y un verde de push en la rama de trabajo solo dice que compila
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Vigila el CI por número de corrida"
---

Un vigilante de CI se ata al número de corrida y comprueba su `headSha`. Antes de actuar por un verde, se consulta directo y se mira qué pasos corrieron.

**Why:** 25-dic-2026, build 9 de 2.4. Mi vigilante pedía `gh run list --branch 2.4 --event push -L 1` y una vez dio «completed/success» mientras la corrida de la punta seguía en cola; los nombres de los trabajos no eran los suyos. No se subió nada porque consulté directo. Después dije que las unitarias de la punta habían pasado: el job «Unit tests» de un push solo compila y salta las pruebas.

**How to apply:** `gh run view <id> --json headSha,attempt,status,conclusion,jobs`; el relanzado conserva el id y sube `attempt`. Un verde mucho más rápido de lo normal se abre paso por paso. Para decir «las pruebas pasaron», cita la corrida del PR o la suite local.
