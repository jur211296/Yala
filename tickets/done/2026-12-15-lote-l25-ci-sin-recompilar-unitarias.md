---
id: 2026-12-15-lote-l25-ci-sin-recompilar-unitarias
status: done
priority: medium
area: "ci, tests"
created: 2026-12-15
updated: 2026-12-16
card: YAL-39
source: "Encargo del 15-dic-2026 (lote L25 parte 2, card YAL-39, paraguas YAL-113)"
---

# Lote L25 · parte 2: el CI de un PR compila sin repetir trabajo

Card: [YAL-39](https://linear.app/yala-pe/issue/YAL-39). La parte 1 (pruebas lentas) entró aparte.

## Cierre (2026-12-16)

Nada cambia para quien usa la app. Minutos del paso `Build for testing` en el runner del CI:

| Caso | Antes | Después |
|---|---:|---:|
| Nadie tocó Swift | 10,2-15,9 min | 25 s |
| Tocar una prueba | 7,1 min | 1,4 min |
| Una extensión nueva en la app (el caso de la card) | 37,4 min | 37,2 min: **no mejora** |

Qué se hizo: el módulo de `YalaTests` sale vacío en el CI (nadie lo importa), cada fichero conserva la fecha con la que
se compiló y la caché se pide primero por el commit base. Pruebas: las mismas 19 355 listadas con y sin el cambio;
19 389 en verde en la Max. Detalle, mediciones y lo que no sirvió: `docs/ci/compilacion-de-las-pruebas.md`.
Informe: https://claude.ai/artifact/G1C9mAiszdzwBHa8aGrSL8. Capturas: no hay, el cambio no se ve.

### Decidido sin consultar

- No partir `YalaTests` en varios targets: ganaba ~10 % y cambiaba el nombre con el que se filtran las pruebas.
- Ampliación fuera del `toca`: tres scripts en `qa/scripts/` (dos nuevos), la regla `.claude/rules/ci-qa.md` y una nota de memoria.
- Las mediciones en el runner van en la rama `medir/l25-ci`, que no se mergea.

### Queda fuera, con card

- [YAL-513](https://linear.app/yala-pe/issue/YAL-513): el caso caro. Compilar cada tercio de las pruebas en su tanda.
- [YAL-489](https://linear.app/yala-pe/issue/YAL-489): el push a 2.4 repite lo que compiló el PR.
- [YAL-490](https://linear.app/yala-pe/issue/YAL-490): llevar el mismo cambio a `pruebas-rapidas.sh`.
- `qa/ci-unit-tiempos.json` sigue con los tiempos de antes de la parte 1: pide tres corridas ya mergeadas.
