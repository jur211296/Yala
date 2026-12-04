# Capa de IA liviana de la Bandeja (`inbox.enrich`) — antes y después

Banco del 2026-12-02, lote L10 de 2.3.1. 20 casos de una persona de Lima (`bench/cases/inbox.enrich.json`): cobros de
Apple Pay, aviso y correo del banco, 12 subcategorías, 3 cuentas y, en 13 casos, planificados cercanos. Dos repeticiones
por caso. El caso de la card está dentro: Apple One (−14,58) e iCloud (−12,76) frente a «APPLE.COM/BILL» de −14,80 y
−12,72.

**Antes** = lo que hace hoy la app sin IA: el nombre tal como llega y la pareja del emparejador
(`BandejaPlanificadoMatchLogic`; la columna `reglas` la fija `BandejaIABancoCasosTests` con la regla real). Sin IA,
Apple Pay y el aviso no proponen categoría ni cuenta en Free (con Pro, Apple Pay sí, por `text.parse`).
**Después** = reglas + la capa, validada como la valida la app (listas de la persona, confianza ≥ 0,5 para la pareja).

## Resultado con el modelo de producción (`openai:gpt-6-luna`, esfuerzo `low`, la fila de `routes.ts`)

| Campo | Antes | Después |
|---|---|---|
| Nombre limpio | 6/40 (15 %) | 40/40 (100 %) |
| Pareja con su planificado (casos con planificados) | 20/26 (77 %) | 26/26 (100 %) |
| Categoría de la lista de la persona | — | 40/40 |
| Cuenta nombrada por el medio de pago | — | 40/40 |
| Caso completo | — | 40/40 |

Las 6 parejas que la regla no acertaba: iCloud con «APPLE.COM/BILL» (la regla da Apple One), Smart Fit con «Gimnasio» y
Claro con «Plan celular» (sin palabra en común). La IA nunca une sola: su pareja sale como «¿Es tu pago X?».

**Coste y tiempo:** 754 tokens de entrada y 100 de salida por cargo (con el razonamiento); **0,126 USD por 1.000
cargos**, p50 1,8 s y p95 3,0 s. Una persona con 10 cargos al día: ~0,04 USD al mes. Todas las llamadas, 200.

## Referencia: `gemini-3.5-flash-lite` (misma tanda)

Sin razonamiento, 40/40; con razonamiento bajo, 39/40 (Starbucks sin categoría). 0,39 USD por 1.000, p50 3,7 s. No se
usa: la política solo nombra a OpenAI (`ai.policy-providers.test.ts`), y `gpt-6-luna` acierta igual a un tercio del
precio.

Repetir: `cd gateway && npm run bench -- --task inbox.enrich --only openai:gpt-6-luna --efforts low --reps 2 --max-usd 0.30`.
