---
id: 2026-12-14-bandeja-chip-avisos-traducciones
status: done
priority: medium
area: inbox
created: 2026-12-14
updated: 2026-12-14
card: YAL-433
source: Pieza 3 de 3 del chip «Avisos» (card YAL-433, https://linear.app/yala-pe/issue/YAL-433/bandeja-traducir-los-textos-del-chip-avisos-a-los-demas-idiomas). Depende de la pieza 1 (YAL-431).
---
# Bandeja: los textos nuevos del chip «Avisos» en los otros 14 idiomas

Card: [YAL-433](https://linear.app/yala-pe/issue/YAL-433/bandeja-traducir-los-textos-del-chip-avisos-a-los-demas-idiomas).
Artifact con las capturas: https://claude.ai/artifact/DwwYTxGMDiKKk9aiSS348s

## Qué cambia para quien usa la app

La pieza 1 dejó seis textos nuevos del chip «Avisos» solo en español e inglés: el encabezado de la franja «Por vencer»
de Pendientes, los cuatro encabezados por día de la lista (Hoy, Ayer, Esta semana, Antes) y el botón «Leído» al deslizar
un aviso. En alemán, francés, japonés y el resto, esos sitios no tenían texto propio. Ahora los 16 idiomas tienen las 60
claves de `Avisos24.strings`.

| Idioma | Por vencer | Hoy | Ayer | Esta semana | Antes | Leído |
|---|---|---|---|---|---|---|
| de | Fällig | Heute | Gestern | Diese Woche | Früher | Gelesen |
| en-GB | Coming due | Today | Yesterday | This week | Earlier | Read |
| es-419 · es-AR · es-ES | Por vencer | Hoy | Ayer | Esta semana | Antes | Leído |
| fr | À échéance | Aujourd’hui | Hier | Cette semaine | Plus tôt | Lue |
| it | In scadenza | Oggi | Ieri | Questa settimana | Prima | Letto |
| ja | 期限間近 | 今日 | 昨日 | 今週 | それ以前 | 既読 |
| nl | Te betalen | Vandaag | Gisteren | Deze week | Eerder | Gelezen |
| pl | Do zapłaty | Dzisiaj | Wczoraj | Ten tydzień | Wcześniej | Przeczytany |
| pt-BR · pt-PT · pt | A vencer | Hoje | Ontem | Esta semana | Antes | Lido |
| zh-Hans | 即将到期 | 今天 | 昨天 | 本周 | 更早 | 已读 |

Los días reusan las palabras que la app ya usa en `date.today`, `date.yesterday` y `period.thisWeek` de cada idioma.
«Lue» va en femenino porque el francés ya trata el aviso como femenino («Non lue»).

## Qué se probó

- Paridad de textos y lógica de Avisos: `LocalizationParityTests`, `L10nArgumentOrderTests`, `ChipAvisosLogicaTests`,
  `Avisos24LogicaTests` — 52 casos en verde.
- Interfaz de lo tocado (`interfaz-de-lo-tocado.py` contra la pieza 1): `Avisos24UITests` entera, 8 de 8 en verde en el
  iPhone 17 Pro.
- Que quepa: iPhone SE 3.ª gen., iOS 27.2, texto XXXL, en alemán y japonés (claro y oscuro) y en polaco e italiano
  (los más largos: «Przeczytany», «In scadenza»). La franja, el encabezado «Hoy» y el botón al deslizar caben enteros;
  no hizo falta abreviar ninguna traducción.

## Saltado o asumido sin preguntar

- Los encabezados «Esta semana» y «Antes» no salen con la siembra de pruebas (todos los avisos son de las últimas 20 h),
  así que no tienen captura. Se asumió que caben: son una línea de encabezado y el más largo, «QUESTA SETTIMANA»,
  ocupa menos de media pantalla del SE con letra grande (inferido, no medido).
- Las capturas no van al repo: el `toca:` no incluye carpeta de capturas. Viven en
  `~/Claude/entregas/2026-12-14-chip-avisos-bandeja-traducciones/evidencia/` y en el artifact.

## Decidido sin consultar

- «Por vencer» en alemán, neerlandés y polaco se tradujo por la palabra que cubre también lo vencido y el pago de la
  tarjeta («Fällig», «Te betalen», «Do zapłaty»), porque la franja también los lista.
- La rama nace de la de la pieza 1 (aún en cola de auto-merge al empezar), no de `2.4`, porque las claves en español
  solo existen ahí.

## Lección

- En este simulador, `axe tap` no llegó a tocar los chips de la Bandeja; `axe touch --down --up --delay 0.15` y el `tap`
  de XcodeBuildMCP sí. Y el chip cambia de altura según el idioma: se ubica por su marco real (`axe describe-ui`), no
  por coordenadas fijas.

## Encontrado

- Dos pruebas de `Avisos24UITests` fallan en el iPhone SE porque cuentan las filas visibles y la quinta no entra en
  pantalla: card [YAL-437](https://linear.app/yala-pe/issue/YAL-437/bandeja-dos-pruebas-del-chip-avisos-fallan-en-el-iphone-se-porque).
