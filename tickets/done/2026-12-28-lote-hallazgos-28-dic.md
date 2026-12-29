---
id: 2026-12-28-lote-hallazgos-28-dic
status: done
priority: medium
area: "statistics, reports, import, gateway"
created: 2026-12-28
updated: 2026-12-28
card: YAL-816
source: "Aprobado por Jürgen el 28-dic (t2595u): cuatro hallazgos de los lotes del 27-dic"
---

# Lote del 28-dic: cifras, títulos, importación y campañas Pro

> **Falta desplegar.** El punto 4 no funciona hasta que Dan despliegue `gateway/` después del merge.

## Qué cambia

- **Estadísticas y Resumen:** al cambiar de período, la cifra grande y sus ingresos y gastos ruedan hasta los nuevos también
  con muchos datos. Mientras se calculan, los de antes se ven atenuados; ya no sale el esqueleto. La nota de salud de Resumen
  sigue tapándose hasta que llega la suya.
- **Reportes con letra grande:** «Reportes financieros» se lee entero, en dos líneas, en Comparativa y en Flujo de caja. Al
  desplazar se va con el contenido. A tamaño normal no cambia nada.
- **Importar:** si otro dispositivo cambia el saldo inicial o la categoría mientras se importa un archivo, su cambio se
  conserva y la importación deja lo suyo.
- **Campañas de Yala Pro:** `/config` las publica 24 horas antes de que empiecen en el primer país del mundo, no antes.

## Lo que hay que saber

- **El saldo inicial se mueve en un guardado propio, justo antes del grande.** Si el grande falla, vuelve a su fecha con su
  conversión. Si iOS cierra la app entre los dos, no entra nada del archivo, pero la fecha se queda adelantada: repetir la
  importación la deja como toca, aunque «Deshacer importación» ya no la devuelve a la original.
- **Con «Reducir movimiento»** la cifra de antes se atenúa y cambia de golpe, sin animación.
- **El título propio** solo sale si el del sistema no cabe. A tamaño normal pasa en un iPhone SE en portugués, donde ya le
  faltaba medio punto.
- En «Todo el tiempo», «Este mes» y «Mes pasado» salían cortados con letra grande; ahora van uno debajo del otro.

## Dónde está

`RelevoDePeriodo` (`Movimiento.swift`) y `StatsHeroView`; `ReportTitleLogic` (`FinancialReportView.swift`); `adelantarSaldos`
(`ImportFueraDelHilo.swift`) y `AltaDeMovimiento.colgar`; `campanasPublicadas` (`gateway/src/ofertasPro/campanas.ts`). Pruebas:
`YalaTests/LoteHallazgos28Dic/` y `gateway/test/ofertas-pro.test.ts`. Capturas: `capturas/2026-12-28-lote-hallazgos/`.
