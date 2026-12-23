Yala
# Build 7 · Lote 3: presencia de la mascota en la hoja de Salud financiera, dentro de Grupos y en el resumen con IA de Estadísticas
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: high
card: YAL-679
pruebas-pesadas: si
toca: Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift, Yala/App/Views/Groups/GroupDetailView.swift, Yala/App/Views/Groups/GroupRecordsView.swift, Yala/App/Views/Groups/GroupBalancesView.swift, Yala/App/Views/Groups/GroupStatsView.swift, Yala/App/Views/Statistics/TrendsTabView.swift, Yala/App/Views/Statistics/CategoriesTabView.swift, Yala/App/Views/Shared/AIInsightCardComponents.swift, YalaTests/Build7Lote3PresenciaMascota, capturas/2026-12-21-build7-lote3
release: no

## Contexto
Comentarios de Jürgen del 21-dic-2026 sobre la build 7 de 2.4 (t2513u), con su luz verde para encolar todo (t2517u). Card YAL-679 (paraguas YAL-676).
- «Dentro de la sheet de salud financiera hay un montón de insights con y sin IA y hay cero presencia de la mascota.»
- «dentro de grupos hay cero presencia de mascota, en ninguna pestaña.»
- «el resumen con IA al final de estadísticas Tendencias o Distribución podrían incluir a la mascota.»
Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

Hechos verificados en origin/2.4:
1. **Hoja «Tu salud financiera».** «Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift» no menciona la mascota ni la Gota. Tiene secciones Presupuestos, Compromisos y Ritmo, cada una con «Para mejorar esta parte», con tarjetas de consejo sin IA y tarjetas de IA («Yala IA · Tu resumen de este mes», ícono «sparkles»).
2. **Dentro de un grupo.** «GroupDetailTab» tiene Gastos («records»), Saldos («balances») y Estadísticas («stats»). «GroupRecordsView» y «GroupStatsView» no tienen mascota. «GroupBalancesView» solo la muestra en «Cuentas claras» (punto 22: «Nadie debe nada…», una vez por saldo en cero). La frase de la mascota de Compartido vive en la lista, no dentro del grupo.
3. **Resumen con IA de Estadísticas.** En Tendencias, «TrendsTabView.proAIInsightCard» muestra viñetas con íconos y pie «sparkles». En Distribución, «CategoriesTabView.proAIInsightCard» muestra el texto con cabecera «sparkles». En «Shared/AIInsightCardComponents.swift» la mascota ya aparece en «Analizando…» y en el error («Gota pensando» / «Uy»), pero no en el resumen ya escrito.

## Qué hay que hacer
1. Sumar presencia coherente de la mascota, con el mismo lenguaje visual que ya usa en el Panel, la Bandeja y las observaciones de Estadísticas («GotaQueHabla», «InsightCard»):
   - en la hoja «Tu salud financiera», acompañando los insights con y sin IA de «Para mejorar esta parte» (y, si queda natural, la frase de cabecera);
   - dentro de un grupo, en Gastos, Saldos y Estadísticas, sin duplicar la Gota de «Cuentas claras»;
   - en el resumen con IA al final de Estadísticas › Tendencias y › Distribución.
2. Respetar Ajustes › Yala IA («Mostrar a Yala IA» y los sitios): con la mascota apagada, cada pantalla queda exactamente como hoy.
3. No cambiar textos de IA generados, cálculos ni datos; es presencia visual.
4. Usa **Mobbin** como referencia de diseño y respeta los tokens de Yala.
5. Capturas antes/después con la mascota encendida y apagada, claro y oscuro, en «capturas/2026-12-21-build7-lote3/».

## Reglas de compilación, simuladores y limpieza
- Permiso explícito para hasta **2 simuladores en la Max o 1 en la Mini**, o el **iPhone 14 de QA por DeviceMCP** (sin reintentar en bucle si sale ocupado).
- Compilar una sola vez y correr pruebas filtradas sin recompilar.
- Al lanzar y al cerrar, borrar sin preguntar el DerivedData de este worktree y las cachés de XcodeBuildMCP de worktrees retirados/mergeados; apagar y limpiar los simuladores abiertos por esta sesión.

## Qué NO hay que tocar
- El botón +, «BotonMas», la tarjeta compacta de Salud financiera del Panel, el texto de la mascota en Compartido y Personalización (lote 2).
- Hojas de ayuda de widgets, «Ir a» de Estadísticas, «Presupuestos para ti» e Integraciones (lote 1).
- Cálculo de la nota de salud, saldos de grupos y generación de resúmenes IA.
- «Yala/App/Models/SessionState.swift» y «Yala/Utils/L10n.swift» (los toca otra sesión en cola): claves nuevas en tablas .strings propias en los 16 idiomas.
- gateway/, webapp/, Web/.

## Cómo se sabe que está bien
- Con la mascota encendida, aparece de forma coherente en la hoja de Salud financiera, en las tres pestañas de un grupo y en el resumen con IA de Tendencias y Distribución; con la mascota apagada, todo queda como hoy.
- Compila limpio y pruebas en verde. Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: ocho pantallas ya existentes y tres piezas pequeñas nuevas.
Por qué: es presencia visual, sin datos ni cálculos.

**D2 · ¿Un globo por consejo en «Para mejorar esta parte», o la Gota presenta la tarjeta?** → La Gota presenta: dice «Para mejorar esta parte» en su globo y debajo sigue la tarjeta de siempre; en la fila de Yala IA, la Gota chica ocupa el sitio de la chispa.
Por qué: es el patrón de Ahead en Mobbin (mascota con globo que abre una lista de tarjetas) y las filas siguen enteras y tocables. Alternativa descartada: un globo por consejo, como en Observaciones; serían cuatro Gotas grandes seguidas.

**D3 · ¿La cabecera de la hoja?** → Sí: la frase de consejo bajo la nota la dice la Gota. Es la única que saluda en la hoja; las demás van quietas.

**D4 · ¿Compromisos y Ritmo?** → La Gota chica va en las sugerencias que ya existen («Por dónde empezar», cobros que se repiten). Donde no hay consejo no se inventa uno.

**D5 · ¿Qué dice dentro de un grupo?** → Un dato útil por pestaña, sin nombres ni montos: Gastos, cuántos hay; Saldos, cuántos pagos faltan para quedar a mano; Estadísticas, la categoría con más gasto.
Por qué: en Grupos la mascota no toma partido, y así no hay nada que tapar con «Ocultar montos». Alternativa descartada: repetir la frase de Compartido, que la cambia el lote 2.

**D6 · ¿Y con el grupo en cero?** → «Cuentas claras» sigue saliendo una vez por saldo. Después, la Gota dice «Por ahora no hay nada que saldar.». Nunca las dos a la vez.

**D7 · ¿El resumen con IA de Tendencias y Distribución?** → El mismo globo que ya dice «Analizando…» y el error envuelve el resumen escrito, firmado «Yala IA», con sus viñetas y su «Regenerar». La tarjeta de antes de generar no cambia: el encargo pide el resumen ya escrito.

**D8 · ¿Qué interruptor manda?** → Salud y Estadísticas, «Presupuestos, estadísticas e hitos» (el de la nota del Panel y las observaciones); dentro del grupo, «Grupos». La maestra apaga todo.

**D9 · ¿El detalle de persona de Compartido?** → No cambia: usa las mismas vistas, pero no es «dentro de un grupo».
