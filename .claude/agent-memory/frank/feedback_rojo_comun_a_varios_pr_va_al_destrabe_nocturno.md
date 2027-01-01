---
name: rojo-comun-a-varios-pr-va-al-destrabe-nocturno
description: Si una prueba intermitente con ticket tumba varios PR, una sesión de conflicto no la arregla ni abre otro PR; queda para el destrabe nocturno de rojos, en lote
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Rojo común a varios PR: destrabe nocturno"
---

Una sesión lanzada solo para resolver un conflicto no arregla una prueba intermitente ajena, ni en su PR ni en uno aparte.
Si ya tiene ticket, queda para el destrabe nocturno de rojos, en lote, y el cierre lo anota.

**Why:** el 1-ene-2027 los PR 1844, 1856, 1861 y 1865 caían por la misma prueba (montos previstos de Presupuestos). Propuse un
PR aparte y la respuesta a mi consulta fue no: el encargo era solo el conflicto.

**How to apply:** busca la causa en el log completo del job (`gh api …/actions/jobs/<id>/logs`), porque `--log-failed` no la
enseña, y comprueba si otros PR caen por lo mismo. Con el arreglo ya hecho en otro PR sí vale
[[feedback_rojo_ajeno_se_copia_el_parche]]; sin él, se anota y se sigue.
