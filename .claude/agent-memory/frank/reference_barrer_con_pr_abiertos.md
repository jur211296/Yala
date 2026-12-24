---
name: barrer-con-pr-abiertos
description: Barrer una versión con muchos PR abiertos — juntarlos en local sin commit, cruzarlos por pares y correr la suite sobre la unión; los choques sin conflicto de Git solo salen ahí
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Barrer con PR abiertos: medir la unión"
---

Si lo que hay que barrer sigue en PR abiertos, se mide la unión: `git merge` de los que entran limpios y, al primero que choca,
seguir con `git diff base...pr | git apply --3way --index`, sin commitear. El hook pide el sello del gate en cuanto hay que
resolver un choque a mano, y no se sella un gate que no corrió. La huella del árbol sale de `git write-tree`.

**Why:** el 2026-12-23 había 17 PR abiertos de 2.4 y todos pasaban por separado. Juntos cayeron tres pruebas: #1685 contaba
una lectura fallida y #1693 leía dos veces. Ni Git ni el CI de cada PR lo veían.

**How to apply:** en un barrido, y antes de encolar varios PR del mismo módulo. Guarda un ref por PR y mira si las puntas
cambiaron antes de escribir el informe: ese día el destrabe de la Mini movió dos mientras se medía. Con `axe`, un arrastre que
empieza sobre la Gota flotante no mueve la lista: empieza a la izquierda.
