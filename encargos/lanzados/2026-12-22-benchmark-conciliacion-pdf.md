Yala
# Benchmark de modelos para leer páginas densas de estados de cuenta (60+ filas)
---
card: YAL-708
cierre: cierra-sola
esfuerzo: medium
release: no
escrito: 2026-12-22
pruebas-ui: no
depende: Yala/conciliacion-pdf-lectura
toca: docs/propuestas/2026-12-22-benchmark-conciliacion-pdf/, gateway/bench/fixtures/make_dense_statements.py, gateway/bench/cases/conciliacion-pdf/, tickets/done/benchmark-conciliacion-pdf.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Si, todo lo que recomiendes»).

**Privacidad (obligatorio):** usa solo datos **sintéticos**: estados de cuenta ficticios (banco, titular, comercios, montos y fechas inventados) con la misma forma que los reales: páginas A4 con texto vectorial seleccionable, páginas densas de 60 o más filas, y la misma página como imagen escaneada. No uses ni copies estados de cuenta reales, contraseñas de PDF ni datos personales de nadie.

## Contexto

Al conciliar un PDF de estado de cuenta, las páginas densas (unas 60 filas) fallaban. La sesión anterior («Leer bien los PDF de conciliación: texto del PDF, más tiempo y páginas en paralelo») arregla la causa principal: la app cortaba a los 20 s, mandaba cada página como foto aunque tuviera texto digital, leía en serie, y el gateway tenía `maxOutputTokens: 6000` y `retries: 0` en `photo.read`. Hoy `photo.read` usa `gpt-6-luna` con `reasoningEffort: "low"` (`gateway/src/ai/routes.ts`).

Falta saber, con páginas densas, si el modelo actual queda bien o si conviene otro para estados de cuenta.

El banco de modelos ya existe en `gateway/bench/` (ver `gateway/bench/README.md`): `npm run bench -- --task photo.read`, candidatos en `gateway/bench/candidates.ts`, y extractos ficticios de varias páginas generados por `gateway/bench/fixtures/make_statements.py` (casos `stmt-*`). Las claves del banco están en `~/Secrets/yala-ai-bench/` (en la Mini hay openai, gemini, anthropic y xai; en la Max, openai y anthropic).

## Qué se pide

1. Revisa qué dejó la sesión anterior en `origin/2.4` (contrato de lectura por texto nativo, tope de salida y reintento) y mide con esa configuración.
2. Genera fixtures sintéticos con `gateway/bench/fixtures/make_dense_statements.py` (nuevo, puede partir de `make_statements.py`): al menos una página de cuenta y una de tarjeta de crédito con 60–90 filas, cada una en dos formas: **texto nativo** (como lo extraería `PDFPage.string`) e **imagen escaneada** (la página renderizada, sin texto). Guárdalos en `gateway/bench/cases/conciliacion-pdf/`, con su verdad esperada.
3. Compara, en texto nativo y en imagen escaneada: `openai:gpt-6-luna` con `reasoningEffort: "none"` y con `"low"`, `openai:gpt-5.4-mini`, y `gemini:gemini-3.8-flash`. Mide **latencia** (en serie, `--concurrency 1`, como pide el README), **precisión** de filas, importes, fechas y movimientos de más (saldos, subtotales), **cortes de salida** y **costo** por página.
4. **Gasto:** usa solo las claves del banco ya configuradas en la máquina. Si falta la clave de Gemini en esta máquina, no la busques en otro lado ni pidas claves nuevas: mide los demás y dilo. Pon un tope con `--max-usd` (por ejemplo 3 USD) y no repitas corridas sin necesidad. No uses nunca las claves del Worker ni las de producción.
5. No cambies `gateway/src/ai/routes.ts` ni el modelo de producción: si conviene cambiar, déjalo como propuesta.
6. **Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.** El artifact lleva la tabla comparativa (modelo × esfuerzo × texto/imagen: latencia, precisión, cortes, costo), gráficos simples, y una recomendación clara de modelo para estados de cuenta, con el riesgo de cada opción. Guarda copia en `docs/propuestas/2026-12-22-benchmark-conciliacion-pdf/` (por ejemplo `index.html` y los resultados agregados, sin datos reales).

Al terminar, deja la nota en `tickets/done/benchmark-conciliacion-pdf.md`.

## Qué NO hay que tocar

- `gateway/src/ai/routes.ts`, el modelo de producción y el código de la app iOS.
- Los casos y resultados existentes del banco (solo agrega los nuevos).
- Nada de despliegues.
- Nada de estados de cuenta reales ni datos personales.

## Cómo se sabe que está bien

Hay fixtures sintéticos de páginas densas de 60+ filas en texto nativo e imagen escaneada, la comparación de los cuatro candidatos está medida con latencia en serie, precisión, cortes y costo, y el artifact visual muestra la tabla y una recomendación de modelo. Si hubo PR, a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`.
- Commits y PR **sin firma de IA**.
- Esta sesión no necesita simulador. Si lo necesitara, permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA por DeviceMCP, respetando su candado. Nunca datos reales.
- Si un PR abierto toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques. No esperes el CI ni el merge de ningún PR ajeno.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.

## Cierre

Si abriste PR, déjalo en auto-merge. Cierra con `/cerrar-total` y enlaza el artifact visual. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
