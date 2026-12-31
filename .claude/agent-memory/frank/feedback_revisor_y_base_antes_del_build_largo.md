---
name: revisor-y-base-antes-del-build-largo
description: "Antes del build de pruebas largo (10-15 min en la Mini): avanza la rama a origin y pasa el revisor de la checklist; los dos obligan a recompilar si van después"
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Revisor y base antes del build largo"
---

El revisor de la checklist lee el árbol sin compilar, y ponerse sobre la punta de `origin/2.4` tampoco necesita build: los
dos van ANTES de compilar las pruebas, no en el orden numérico del gate.

**Why:** en YAL-892 (31-dic-2026) fueron después. La base se movió con el build ya hecho y el revisor encontró un pago de
más real: tres compilaciones de 10-15 min para un cambio que necesitaba una o dos.

**How to apply:** con el código escrito, `git fetch` + `git merge --ff-only origin/2.4` (sin commits propios vale con el árbol
sucio; si un fichero choca, se aparta su parche y se vuelve a poner), revisor, y entonces `pruebas-rapidas.sh compilar`.
Relacionada: [[gate-en-serie-tambien-contra-ti]].
