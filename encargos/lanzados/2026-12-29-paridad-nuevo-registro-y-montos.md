Yala
# Elegir bien la moneda y la cuenta y escribir igual los montos
---
card: YAL-825
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/api.ts, webapp/src/client/app/apuntar/CapturaIA.tsx, webapp/src/client/app/apuntar/SelectorCategoria.tsx, webapp/src/client/app/apuntar/sugerencias.ts, webapp/src/client/i18n/es.ts, webapp/src/worker/escrituraMovimientos.ts, webapp/src/client/app/FilaRegistro.tsx, webapp/src/client/app/Monto.tsx, webapp/src/client/app/Reportes.tsx, webapp/src/client/app/estadisticas/Grafica.tsx, webapp/src/client/app/format.ts, webapp/src/client/i18n.ts, webapp/test/paridad-nuevo-registro-y-montos/, tickets/backlog/2026-12-29-paridad-nuevo-registro-moneda-y-cuenta.md, tickets/done/2026-12-29-paridad-nuevo-registro-moneda-y-cuenta.md, tickets/backlog/2026-12-29-paridad-formato-de-montos.md, tickets/done/2026-12-29-paridad-formato-de-montos.md
---

## Contexto

Escrito el 2026-12-29 10:45 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-nuevo-registro-moneda-y-cuenta.md` — **Nuevo registro: la moneda y la cuenta correctas**. Elegir dólares usa tu cuenta en dólares, un gasto pide su categoría y ves el tipo de cambio. (NUEVO-01, NUEVO-02, NUEVO-10, NUEVO-11, NUEVO-12, NUEVO-13, NUEVO-26)
   - `tickets/backlog/2026-12-29-paridad-formato-de-montos.md` — **Los montos se escriben igual**. Cada registro con sus céntimos, dólares de cada país con su símbolo, y el signo menos en el mismo sitio. (AJU-02, AJU-16, AJU-44, AJU-45, AJU-46, AJU-47, EST-52)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - La web pide permiso antes de usar Yala IA, con el mismo permiso guardado en la cuenta.
   - El ojo tapa todos los montos, como la web.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

5. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-nuevo-registro-y-montos/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

6. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-825` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de olas posteriores, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` está en auto-merge.

## Cierre

Deja el PR con auto-merge y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se mergeó, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

Decidido antes de escribir, con el código de la app como referencia (29-dic-2026):

- **Forma del monto (AJU-16, 44, 45):** la de la app, en todos los idiomas: símbolo de `CurrencyUtils.symbol`, espacio, signo ASCII y cifra («S/ -20.00», «€ 1.234,50»). Los ejemplos de los tickets lo escriben así.
- **Puntos y comas (AJU-46):** de la región del navegador (`navigator.languages`, la primera con región); sin región, del idioma de Yala. Vale para montos y porcentajes, no para fechas ni textos.
- **Cifra corta (AJU-47):** un solo formato, el de la app: «1.5K» en ejes; en las celdas del calendario, el de la app («340», «1.2k»).
- **Porcentaje de cambio (EST-52):** `ComparisonChange` entero, también en Estadísticas, que tenía su propia copia.
- **Precisión completa (AJU-02):** `Monto` y `money()` ganan `completa`. Va en cada pantalla que nombra el arreglo y que en la app usa `forceFullPrecision`. Totales y gráficas siguen con los decimales elegidos. Amplía el `toca:` del ticket a esas pantallas.
- **Categoría obligatoria (NUEVO-02, 26):** en la hoja, la captura con IA, «Registrar ahora» y el servidor al CREAR. Editar un registro viejo sin categoría se deja guardar, para no bloquear un cambio de nota. Se quita la opción «Elegir en el iPhone» donde es obligatoria.
- **Tasa (NUEVO-10, 11):** ruta de lectura nueva `/api/tasa?de&a&dia` con la misma conversión que el guardado. La tasa corregida viaja como `tasa` (preferida por unidad de la divisa) y el servidor la acepta con los topes de la app, solo si la divisa no es la preferida y no es transferencia. Sin SQL.
- **Cuenta que sale puesta (NUEVO-12):** el filtro de una sola cuenta, la última usada (guardada en el navegador, como la app la guarda en el teléfono), la única cuenta; si nada de eso vale, vacía, como la app.
- **Sugerencias (NUEVO-13):** consenso de la app por dato, sin pisar lo elegido.
- **Preguntado a Jürgen (preguntar-bot), sigo con la recomendación:** (1) las monedas que no son de tus cuentas se conservan en «Otras monedas»; (2) la forma de los montos es la de la app.
