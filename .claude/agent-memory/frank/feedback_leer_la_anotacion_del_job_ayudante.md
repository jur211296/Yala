---
name: leer-la-anotacion-del-job-ayudante
description: Si el veredicto del CI dice «(en el job del ayudante)», la prueba que cayó está en la anotación de ese job; y «Unit tests» cancelado sin Mac no es un rojo
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "El rojo del ayudante está en su anotación"
---

En el destrabe del 29-dic-2026, el encargo dio #1770 por fallo del runner porque el veredicto solo decía «Siguen en rojo:
(en el job del ayudante)». La prueba estaba en la anotación de ese job, en rojo las tres vueltas.

**Why:** relanzar habría gastado 70 min de Mac para caer igual.
**How to apply:** antes de relanzar, `gh api repos/jur211296/Yala/check-runs/<job>/annotations --jq '.[].message'`. «The job was
not acquired by Runner» sí es falta de Macs. Y si solo se canceló «Unit tests», el ayudante corre las dos mitades: espera su
resultado (#1785 entró así). Tras mergear dos PR de `webapp` seguidos, corre `npm run typecheck` en 2.4: ese job no es
requisito y dos PR verdes por separado pueden romperlo juntos (#1786 + #1785). Relacionada: [[rerun-no-recoge-el-arreglo-de-la-base]].
