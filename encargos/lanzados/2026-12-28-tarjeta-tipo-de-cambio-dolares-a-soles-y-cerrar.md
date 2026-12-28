Yala
# Tarjeta de tipo de cambio: descontar dólares pasados a soles y botón «X» para ocultarla
---
card: YAL-794
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Logic/FXPnLLogic.swift, Yala/App/Views/Panel/FXPnLCard.swift, YalaTests/FXPnLLogicTests.swift, YalaTests/FXPnLWiringTests.swift, YalaTests/FXPnLDismiss/, tickets/done/2026-12-28-tarjeta-tipo-de-cambio-dolares-a-soles-y-cerrar.md
---

## Contexto

Escrito el 2026-12-28. Decisiones de Jürgen del 2026-12-28 (t2589u y t2589s14004-respuesta):

1. **Descontar dólares pasados a soles (YAL-794):** desde YAL-775 (PR #1733), pasar soles a una cuenta en dólares ya cuenta como entrada de dólares en `FXPnLLogic`. Falta el camino inverso: si el usuario pasa parte de sus dólares a su cuenta en soles (o a otra moneda) por transferencia entre cuentas propias, hoy esos dólares no se descuentan, el saldo deja de cuadrar y la tarjeta de ganancia/pérdida por tipo de cambio desaparece del Panel. Debe descontar esos dólares en FIFO para que la tarjeta siga apareciendo y calcule solo sobre los dólares que todavía tiene. Pasar dólares a otra cuenta en dólares (misma divisa) no cambia nada.
2. **Botón «X» para ocultar la tarjeta:** Jürgen pidió que la tarjeta lleve una «X» para ocultarla cuando ya la vio y no quiere que se quede estorbando todo el tiempo en el Panel. Al ocultarla con la «X», queda guardada de forma persistente y **solo vuelve a aparecer si el tipo de cambio varía de forma relevante** respecto al momento en que la cerró.

## Qué se pide

1. **Cálculo en `FXPnLLogic`:** consumir los lotes FIFO cuando sale dinero de una cuenta en divisa extranjera mediante transferencia hacia una cuenta en otra moneda (por ejemplo, de dólares a soles). Mantener intactos los traspasos entre cuentas de la misma divisa (dólares a dólares). Si sale el 100 % del saldo, no queda saldo vivo y la tarjeta no se muestra.
2. **Botón «X» en `FXPnLCard`:**
   - Agregar un botón discreto de cierre («X») que oculte la tarjeta sin interferir con el tap que abre `FXPnLDetailSheet`.
   - Animación suave respetando «Reducir movimiento» y accesibilidad clara (VoiceOver, etiqueta de cerrar).
   - Persistir el estado de cierre (por ejemplo, guardando el snapshot relevante al cerrar: tasa/resultado/divisas) en lógica pura y testeable, de modo que la tarjeta **no vuelva a salir** hasta que el tipo de cambio (o el resultado de la tarjeta) tenga una variación relevante respecto al cierre (define un umbral limpio y defendible —p. ej. cambio relevante en la tasa dominante o en el P&L, o cambio de signo— y anótalo en el cierre).
3. **Diseño y Mobbin (regla de Jürgen del 17-dic):** antes de construir el botón «X» en la tarjeta, busca en Mobbin cómo resuelven otras apps el cierre discreto de tarjetas informativas y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre. Sigue el Design System de Yala y los patrones existentes del Panel.
4. **Textos:** si hace falta algún texto nuevo (prefiere claves existentes si ya hay una etiqueta clara de cerrar/ocultar), agrégalo en español neutro latinoamericano y en los 16 idiomas en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.
5. **Pruebas:**
   - Unitarias en `YalaTests/FXPnLLogicTests.swift` y `YalaTests/FXPnLDismiss/` cubriendo: pasar parte de dólares a soles, pasar todos los dólares a soles, traspaso dólares a dólares sin cambio, cierre con «X», persistencia, permanencia oculta ante cambios menores y reaparición ante variación relevante del tipo de cambio.
   - Permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (tope: 2 simuladores en la Max, 1 en la Mini). Compila una vez y corre las pruebas filtradas sin recompilar.
6. **Cierre y entrega:**
   - Commits y PR sin firma de IA (el hook la rechaza).
   - No esperes el CI ni el merge de otro PR; trabaja sobre `origin/2.4` y rebasa una sola vez antes de abrir el PR.
   - Deja la nota en `tickets/done/2026-12-28-tarjeta-tipo-de-cambio-dolares-a-soles-y-cerrar.md` y termina con `/cerrar-total` (cierre autónomo).

## Qué NO hay que tocar

- No cambies el comportamiento de `FXPnLDetailSheet` ni el resto de tarjetas del Panel.
- No cambies la navegación ni el orden de secciones del Panel.

## Paso 0 — decisiones

> Resueltas en semi: son menores y reversibles, se dan por buenas las recomendaciones. Se discuten en el PR.

**D0 · Tamaño** → cabe entero en un PR.

**D1 · ¿Qué es «una variación relevante»?** → el tipo de cambio de la divisa que protagoniza la tarjeta se movió un 2 % o más,
hacia arriba o hacia abajo, respecto al del momento en que se tocó la «X».
Por qué: es lo que pidió Jürgen (el tipo de cambio, no el saldo), y un 2 % no lo da el vaivén de un par de días del dólar.
Alternativa descartada: mirar la ganancia o su signo; cambian al comprar, gastar o pasar dólares sin que el tipo se mueva.

**D2 · ¿Y si aparece otra divisa?** → si la que protagoniza la tarjeta no estaba cuando se cerró, sale: la persona no la ha
visto. Cambiar la moneda preferida también la devuelve, porque las tasas guardadas ya no se comparan.

**D3 · Cuando vuelve, ¿se queda?** → sí, hasta otra «X». Se olvida el cierre de esa divisa al reaparecer; si no, un tipo que
ronda el 2 % la haría entrar y salir sola.

**D4 · ¿Dónde se guarda?** → en este teléfono, y «Vaciar datos» y cerrar sesión lo borran, como la cifra grande elegida.

**D5 · Dólares que salen de una cuenta en negativo hacia soles** → abren deuda por lo que entró en soles, igual que la compra
usa lo que salió. Es la misma regla vista del otro lado.

**D6 · Fuera del `toca:`** → `DataWipeService.swift` (borrar el cierre), `PanelView.swift` (una animación, para que lo de debajo
suba suave) y `Yala/App/Logic/FXPnLDismissal.swift` (nuevo). Ninguna otra sesión viva los toca.

**D7 · Interfaz del gate** → seis clases del Panel de las 25 que elige el script: en `PanelView` solo entra una animación.
Alternativa descartada: las 25 (30 min estimados, el tope entero de la sesión).
