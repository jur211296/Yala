---
name: cruce-con-pr-vivo-se-apila
description: Si otro PR abierto toca la misma función o trae el arreglo que destraba el CI, se monta la rama encima y se resuelve el cruce en la misma sesión; ni esperar ni dejarlo a otra sesión
metadata:
  type: feedback
  indice: raiz
  titulo: Cruce con un PR vivo, se apila
---

Con mi trabajo listo y otro PR en auto-merge tocando la misma función, Jürgen preguntó si dejarlo en auto-merge y lanzar otra sesión
para los conflictos, o esperar (23-dic-2026). Le propuse montar la rama sobre la del otro PR y resolver yo el cruce, y así se hizo.

**Why:** la sesión que escribió una lógica de dinero la tiene fresca; otra la reaprende y se equivoca. Esperar deja la sesión parada.

**How to apply:** `git rebase` sobre la rama del otro PR, resolver, repetir la revisión completa sobre la mezcla y abrir el PR contra
la base de siempre. Avisar a la otra sesión con `turno_merge.py avisar`. Relacionado: [[no-esperar-ci-ajeno]].
