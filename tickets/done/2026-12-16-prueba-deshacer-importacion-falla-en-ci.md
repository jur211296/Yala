---
id: 2026-12-16-prueba-deshacer-importacion-falla-en-ci
status: done
priority: high
area: "tests, ci, rendimiento"
created: 2026-12-16
updated: 2026-12-16
card: YAL-514
source: "encargo 2026-12-16-arreglo-prueba-deshacer-importacion-ci-2-4"
---

# La prueba de deshacer una importación de 3.000 registros falla en el CI por su tope de tiempo

`LoteL30DeshacerTests` exige que editar, deshacer, etiquetar, borrar, leer etiquetas e importar 3.000 registros terminen
en menos de 3 s fijos. En la Mac pasa; en el CI de GitHub, más lento y cargado, cae sin que el código esté mal
(corrida 49878789433: importar 7,9 s, líneas 74, 172 y 183). Es un check requerido y frena el auto-merge de todos los PR
de 2.4.

## Hecho cuando

El tope se mide contra una referencia de la misma máquina y la misma corrida, las comprobaciones de datos no cambian,
la prueba sigue cayendo con la forma lenta de antes (mutante) y pasa 6 de 6 corridas (3 con la máquina cargada).

## Resolución (2026-12-16)

El tope ya no son segundos fijos. Cada paso se mide también con 100 registros en la misma prueba, antes y después de la
operación grande (cuenta la más lenta), y la de 3.000 puede costar como mucho 60 veces eso
(`YalaTests/LoteL30TopeRelativo/TopeRelativo.swift`: `filasReferencia = 100`, `holgura = 2`, piso 0,5 s, cuelgue 60 s).
Aplica a los 11 pasos de las 6 pruebas con tiempo, incluido «leer las etiquetas» de la hoja. Las comprobaciones de datos
no cambian. `LoteL30MedicionTests` no afirma tiempos: no se tocó.

Medido en la Mini (iPhone 17 Pro, iOS 27.2):

- Código de hoy: crece entre ×13 y ×31 de 100 a 3.000, en 3 corridas sin carga, 3 con seis procesos `yes` y una más dentro
  de la suite completa. 7 de 7 verdes.
- **Mutante** (relaciones fila a fila como antes del lote L30: `RelacionesEnLote.reasignar`, `ponerEtiquetas`,
  `soltarAntesDeBorrar` y la lectura de etiquetas de la hoja): crece entre ×100 y ×353; caen 6 de las 7 pruebas (9
  pasos). Revertido; no va en el PR. Importar y quitar una etiqueta no caen con él, como tampoco caían con el tope fijo:
  con 3.000 filas el código viejo no era lento ahí.
- Con 300 filas de referencia no separaba: el código viejo ya era cuadrático en la referencia (×29-×72 frente a ×16 del
  bueno). Por eso 100.

Medición completa: https://claude.ai/artifact/7u2p9Y3WqRSqeSHinwc858

## Decidido sin consultar

- Referencia de 100 filas, medida antes y después, y límite ×60: lo más robusto medido; el encargo proponía 300.
- La Max no se midió: la sesión corrió en la Mini y la regla de una sesión de Yala por máquina no deja ocupar su simulador.
