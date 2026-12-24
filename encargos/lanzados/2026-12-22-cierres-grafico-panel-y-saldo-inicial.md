Yala
# Arreglar los dos cierres inesperados de 2.3.1: el gráfico del Panel y guardar una cuenta con saldo inicial

---
cierre: cierra-sola
esfuerzo: high
release: no
card: YAL-696, YAL-697
escrito: 2026-12-22
toca: Yala/App/Logic/Helpers/TrendProcessingHelper.swift, Yala/Models/TransactionItem.swift, Yala/Services/InitialBalanceService.swift, YalaTests/CierresGraficoYSaldoInicial/, tickets/done/cierres-grafico-panel-y-saldo-inicial.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («ENCOLA los dos cierres inesperados»).

## Contexto

En la versión publicada, 2.3.1 (5), la app se cierra sola en dos sitios. Las dos cards siguen en Backlog y en `origin/2.4` las funciones siguen igual (último cambio de `TrendProcessingHelper.swift`: julio; de `TransactionItem.swift`: 18-dic, sin tocar estas funciones).

1. **Gráfico de tendencia del Panel** (card «Yala se cierra sola al calcular el gráfico del Panel», Sentry YALA-IOS-1H). Van 12 cierres de una sola persona, del 21-dic 13:22 al 22-dic 07:12 (hora de Lima), y Sentry lo marca en aumento. Se cae en `TrendProcessingHelper.calculateYDomain` (línea 84), llamado desde `PanelViewModel.calculateTrendData`. Pista sin confirmar: un monto que no es un número válido (NaN o infinito) deja el rango del gráfico al revés.
2. **Guardar una cuenta con saldo inicial** (card «Yala se cierra sola al guardar una cuenta con saldo inicial», Sentry YALA-IOS-1J). Van 2 cierres de una persona, el 22-dic a las 07:24 y 07:25 (hora de Lima). Se cae al convertir el monto en `TransactionItem.recalculatePreferredCurrency`, llamado desde `InitialBalanceService.setInitialBalance`. Pista sin confirmar: el monto del saldo inicial no es un número válido o es demasiado grande.

Puede ser la misma causa (un monto no válido que llega a una conversión o a un rango). Míralo, pero no lo des por hecho.

Lee cada card con `tablero ver YAL-696` y `tablero ver YAL-697`. Si puedes leer el detalle del cierre en Sentry (stack, contexto), úsalo; si no tienes acceso, sigue con las pistas y dilo en el cierre.

## Qué se pide

1. Reproduce cada cierre con una prueba que falle antes del arreglo.
2. Encuentra la causa real de cada uno y di si comparten causa.
3. Arréglalos de forma que un monto no válido nunca cierre la app: se descarta o se trata como corresponda, sin inventar cifras ni cambiar montos válidos.
4. Revisa si el mismo camino de conversión de `recalculatePreferredCurrency` puede cerrar la app desde otros sitios que guardan montos, y cúbrelo solo si es el mismo arreglo pequeño.
5. Pruebas nuevas en `YalaTests/CierresGraficoYSaldoInicial/`.

## Qué NO hay que tocar

- Cómo se ven el gráfico del Panel y el formulario de cuenta, salvo lo mínimo para no cerrarse.
- El cálculo de saldos con montos válidos.
- `gateway/`, `webapp/`, `Web/` y los widgets.
- No marques nada en Sentry ni cambies su configuración.

## Cómo se sabe que está bien

Cada cierre tiene una prueba que fallaba antes y pasa después, con montos no válidos y extremos (NaN, infinito, valores enormes, vacíos). Los montos normales dan el mismo resultado que antes. Pruebas en verde y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente en el código; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN») por Device MCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún PR ajeno. Si otro PR abierto toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques.
- Textos nuevos en todos los idiomas, en español neutro latinoamericano para es-419.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción (gateway, panel, Supabase, CloudKit, APNs, Sentry) ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: tres ficheros de la app más una puerta en el lector de montos.
Por qué: es un solo arreglo pequeño. Alternativa descartada: partirlo en dos PR, uno por cierre.

**D2 · ¿Qué es un monto no válido?** → El que no es finito o no cabe en `Decimal` (desde ~1e145 sale NaN).
Por qué: es lo que rompe, medido. Alternativa descartada: un tope de producto (p. ej. un billón), que rechazaría montos
hoy aceptados; se propone en una card.

**D3 · ¿Qué hace el formulario con él?** → Lo lee como texto que no es un número: no deja guardar.
Por qué: `parseDecimal` ya contesta 0 a lo ilegible. Alternativa descartada: un aviso nuevo, que cambia el formulario.

**D4 · ¿Y si llega igual al saldo inicial?** → Se conserva el saldo inicial que había; sin ninguno, nace en 0.
Por qué: no inventa cifras ni borra una buena. Alternativa descartada: guardarlo, que cerraría la app en cada arranque.

**D5 · ¿Y en la conversión?** → 0 en la divisa principal, tasa 1 y sin marca de provisional.
Por qué: ninguna tasa futura lo arregla. Alternativa descartada: provisional, que lo reintenta en cada arranque.

**D6 · ¿Y el gráfico?** → El rango ignora los puntos no válidos; si no queda ninguno, usa el de sin datos.
Por qué: quien ya tiene la fila guardada tiene que poder abrir el Panel. Alternativa descartada: tocar sus datos.

**D7 · `AmountInputHelper.swift` está fuera del `toca`** → Se toca una línea.
Por qué: el punto 4 del encargo pide cubrir otras entradas si es el mismo arreglo, y ninguna sesión ni PR lo toca.
