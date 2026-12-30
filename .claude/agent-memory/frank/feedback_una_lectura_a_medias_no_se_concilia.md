---
name: una-lectura-a-medias-no-se-concilia
description: En conciliar o importar, una página, consulta o tabla que falla no es «no hay»; propone de más y ofrece ajustes falsos (YAL-868)
metadata:
  type: feedback
  titulo: "Una lectura a medias no se concilia"
  indice: lecciones-de-codigo
---

En cualquier pantalla que compara dos listas (conciliar, importar), busca qué pasa si **una de las dos llega incompleta** antes de
dar el trabajo por hecho: una consulta caída, una página escaneada entre páginas con texto, una imagen que el navegador no abre.

**Why:** el 2026-12-30 todas mis pruebas pasaban y el revisor con checklist encontró cinco casos así. El peor: con una página sin
leer, sus gastos salían «solo en Yala» y el botón nuevo «Ajustar» los borraba del saldo.

**How to apply:** un `.catch(() => [])` solo vale si falta la columna (`faltaColumna`). Lo que no se leyó se cuenta y se dice antes de
comparar, y con algo sin leer no se ofrece ninguna corrección de saldo. Pide el revisor aunque la checklist se dispare por otro fichero.

El arnés de capturas de conciliar (IA simulada, subir PDF, ajustar) está en `~/Claude/entregas/Yala--paridad3-conciliar/arnes/`.
