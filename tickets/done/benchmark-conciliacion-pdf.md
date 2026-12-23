---
id: benchmark-conciliacion-pdf
status: done
priority: medium
area: "conciliador, gateway de IA"
created: 2026-12-22
updated: 2026-12-22
card: YAL-708
source: "encargo 2026-12-22-benchmark-conciliacion-pdf"
---

# Qué modelo lee mejor las páginas densas de un estado de cuenta

**Recomendación: dejar `gpt-6-luna` con esfuerzo `low`**, que es lo que ya trae la fila `statement.read`. No se cambió nada
en producción. El informe para decidir: `docs/propuestas/2026-12-22-benchmark-conciliacion-pdf/index.html`.

## Paso 0

- La lectura nueva de PDF (YAL-707) seguía sin mergear al medir. Se midió con su rama: su texto por columnas, su petición,
  12 000 tokens de salida. Las latencias son de una sola llamada, sin el reintento del gateway.
- `gpt-5.4-mini` se midió sin razonar y en `low`; el encargo no decía cuál. Gemini, en `low`, como en el banco.
- El medidor va en `gateway/bench/cases/conciliacion-pdf/medir.ts` y no en `npm run bench`: registrarlo ahí salía del encargo.
- La forma «texto nativo» es la que manda la app (`PDFPageImport.columnText`), no `PDFPage.string` a secas, que pierde columnas.

## Qué se midió

4 páginas sintéticas (cuentas de 64 y 88 movimientos, tarjetas de 66 y 90) × texto e imagen × 5 variantes × 3 lecturas, en
serie. Un movimiento está bien si coinciden importe, signo, fecha y moneda.

| Modelo | Esfuerzo | Página | Exactas | Movimientos bien | Signo bien | Mediana / máx. | USD por página |
|---|---|---|---|---|---|---|---|
| `gpt-6-luna` | none | texto | 11/12 | 90,3 % | 90,3 % | 19,5 / 24,7 s | 0,0021 |
| `gpt-6-luna` | none | imagen | 7/12 | 70,7 % | 70,9 % | 20,6 / 27,9 s | 0,0023 |
| `gpt-6-luna` | low | texto | 12/12 | 100,0 % | 100,0 % | 20,3 / 24,4 s | 0,0021 |
| `gpt-6-luna` | low | imagen | 6/12 | 99,1 % | 99,8 % | 26,1 / 32,2 s | 0,0026 |
| `gpt-5.4-mini` | none | texto | 5/12 | 47,0 % | 47,1 % | 17,6 / 23,9 s | 0,0184 |
| `gpt-5.4-mini` | none | imagen | 2/12 | 74,1 % | 78,6 % | 17,1 / 27,0 s | 0,0192 |
| `gpt-5.4-mini` | low | texto | 9/12 | 96,1 % | 100,0 % | 21,8 / 29,9 s | 0,0247 |
| `gpt-5.4-mini` | low | imagen | 4/12 | 79,0 % | 79,8 % | 25,7 / 35,9 s | 0,0279 |
| `gemini-3.8-flash` | low | texto | 12/12 | 100,0 % | 100,0 % | 27,3 / 43,8 s | 0,0245 |
| `gemini-3.8-flash` | low | imagen | 11/12 | 99,9 % | 100,0 % | 29,1 / 43,5 s | 0,0242 |

- **Ningún corte de salida y ningún saldo o total colado.** La respuesta más larga usó 8 954 tokens: no habría cabido en los
  6 000 de antes.
- **El riesgo que decide es el signo de las tarjetas.** El banco imprime los consumos en positivo; si el modelo lo copia, la
  página entera entra al revés y nada avisa. Páginas de tarjeta
  invertidas: `gpt-6-luna` sin razonar 4 de 12, `gpt-5.4-mini` sin razonar 7 de 12 y en `low` 2 de 12. A `gpt-6-luna` en
  `low` y a Gemini se les repitieron 16 lecturas de tarjeta más: 0 de 28 los dos.
- En escaneos densos, `gpt-6-luna` en `low` falla de uno a cuatro movimientos por página, casi siempre una fecha corrida un día.

## Queda propuesto, sin hacer

- Avisar en la app cuando en una tarjeta casi todo entra como ingreso.
- Gemini solo para escaneos, si resultan frecuentes. Cuesta 9 veces más, y el doble de eso desde el 1 de enero de 2027.

## Límites

Un solo diseño de tabla, escaneo limpio (sin giro ni ruido) y medido desde la Mini, sin el gateway desplegado por medio.

## Repetirlo

```bash
python3 gateway/bench/fixtures/make_dense_statements.py     # macOS con Xcode
cd gateway && npx vite-node bench/cases/conciliacion-pdf/medir.ts -- --out <carpeta> --max-usd 3
```
