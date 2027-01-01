---
name: rojo-ajeno-se-copia-el-parche
description: Si una prueba intermitente ajena tumba el CI y su arreglo ya está en otro PR atascado, se copian sus mismas líneas en un commit aparte (previa consulta)
metadata:
  type: feedback
  indice: raiz
  titulo: "Rojo ajeno: se copia el parche idéntico"
---

Si una prueba intermitente ajena tumba el CI y su arreglo ya vive en otro PR abierto que no entra, se copian esas mismas
líneas en un commit aparte del PR propio, sin esperar al otro.

**Why:** el 31-dic-2026 (YAL-937) `siLlegaUnPagoPorConfirmar_noApuntaNada` fallaba 3 de 4 veces a solas y ya había dejado en
rojo el #1846; el arreglo (4 líneas) estaba en el #1844, en conflicto. Ofrecí A (copiarlas) o B (arriesgar el CI) y llegó «A… no
esperes a que entre el #1844».

**How to apply:** mide cuántas veces falla, busca el arreglo en los PR abiertos, consulta con esas dos opciones y aplica el
parche **idéntico** (`git diff origin/<base>...origin/<rama> -- <fichero>` y `git apply`): igual línea a línea no choca al unirse.
Va a «Decidido sin consultar». Ver [[una-linea-fuera-del-toca]].
