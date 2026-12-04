---
id: 2026-12-04-revision-escapes-2026-12
status: done
priority: medium
area: "qa, verificacion, reglas"
created: 2026-12-04
updated: 2026-12-04
source: "rutina mensual P5 de la verificación (primer viernes); card «Revisión de escapes de diciembre 2026»"
---

# Revisión de escapes de diciembre 2026: contar, atribuir a un gate y podar

Card del tablero: «Revisión de escapes de diciembre 2026» (tablero-revision-de-escapes-de-diciembre-2026-0mvc).
Segunda revisión mensual. Ventana: 18-nov al 4-dic de 2026. El informe entero está en
`docs/verificacion/escapes/2026-12.md`; las propuestas, en el artifact
[«Escapes de diciembre 2026»](https://claude.ai/artifact/5Yy3UnS1fLAaZyuBH9nx6t).

## Qué se hizo

- **Medición.** 113 arreglos en 95 PRs de `2.3`/`2.3.1`, y 3 de la web en `1.0`. El blame dio 84 escapes, más 1 de
  la web. Cinco revisores de solo lectura los repasaron en lotes de 17: 43 atribuciones confirmadas, 24 refutadas y
  18 dudosas. Con el origen corregido quedan 40 escapes de la rama y 26 publicados.
- **Ramas que cambian.** `2.3` ya no existe. `medir_escapes.py` y `ultimo_disparo.py` miden ahora sobre
  `origin/HEAD`. «Publicado» se lee en `1.0` tal como estaba al aterrizar cada arreglo. El merge de `1.0` a la rama de
  trabajo ya no cuenta como aterrizaje propio, y `--excluir-pr` deja medir `1.0` sin el merge que cerró la versión. El
  método tiene una sección nueva, «Ramas de versión que cambian».
- **Propuestas.** Los patrones que salieron en dos PRs de origen distintos pasaron por un revisor independiente. Lo
  que sobrevivió va como propuesta en el informe y en el artifact: un ítem (guardado de Grupos que falla), dos pruebas
  con trinquete (lecturas enteras de movimientos, D1 sin reintento) y el aviso de `Origen:` en el CI. Nada entró al
  YAML. Dos tickets nuevos con card: el reintento D1 que falta en el gateway y el permiso de IA sin versión.
- **Poda.** Los 30 ítems de la checklist se dispararon en los últimos 90 días: no se archiva ninguno. De las reglas,
  6 candidatas a «no aplica», y el revisor dio por buena 1: una línea de `swiftui-ds.md` sobre el fondo `.compact` y
  dos vistas ya borradas. Pasó a `.claude/rules/archivo/swiftui-ds.md` §1.
- **Punteros.** 23 `regla:` de la checklist apuntaban a líneas desplazadas, porque las reglas crecieron desde el
  17-nov. Se recalcularon buscando el texto. El de `campo-de-modelo-es-campo-de-cloudkit` apuntaba a una entrada que
  se archivó el 17-nov, y ahora apunta a la entrada viva del container personal.

## Qué se probó

- `qa/scripts/checklist-confiabilidad-test.sh`: todo en verde (30 ítems).
- `medir_escapes.py` con los cambios da las mismas cifras que la cuenta a mano: 113 arreglos; 37 publicados, 47 de la
  rama, 2 del mismo PR y 27 sin código. Sobre `origin/1.0` con `--excluir-pr 1313`: 3 arreglos.
