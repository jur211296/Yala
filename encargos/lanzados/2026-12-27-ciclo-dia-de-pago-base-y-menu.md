Yala
# Mes desde tu día de cobro: base del ciclo y opción nueva en el menú de período
---
card: YAL-788
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/cifra-grande-elegida-una-vez
toca: Yala/App/Models/SharedModels.swift, Yala/App/Models/SessionState.swift, Yala/App/Logic/PeriodStepLogic.swift, Yala/App/Logic/Helpers/PreviousPeriodHelper.swift, Yala/App/Logic/ComparativeLabelsLogic.swift, Yala/App/Logic/CicloDeCobro/, Yala/App/Views/Filters/PeriodSelectorComponents.swift, Yala/App/Views/Filters/PeriodSelectorLabel.swift, Yala/App/Views/Shared/PeriodNavigationHeader.swift, Yala/App/Views/Panel/HeroMonthView.swift, Yala/App/Views/Statistics/Components/StatisticsPeriodControl.swift, Yala/App/Views/Settings/PersonalizationSettingsView.swift, YalaTests/CicloDeCobro/, tickets/done/2026-12-27-ciclo-dia-de-pago-base-y-menu.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Depende de `Yala/cifra-grande-elegida-una-vez`. Si su PR todavía está abierto y necesitas su código, parte de su rama `encargo/2026-12-27-cifra-grande-elegida-una-vez` y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

Jürgen eligió la opción A para el ciclo del mes según el día de pago (YAL-27, t2581u-4): una opción más en el menú de período. Y dejó dos inquietudes: «Lo del nombre me da preocupación que no entiendan que es “Mi mes”, nada lo explica. Y que pasa si tengo más de una TC con diferentes fechas de corte?»
- Propuesta: `tickets/done/maquetas-ciclo-dia-de-pago.md` (PR #1722). Artifact: https://claude.ai/artifact/MmZa3NG5kUPYsN5btE22CW. La maqueta (parche y capturas) está en la Mini, en `~/Claude/entregas/Yala--maquetas-ciclo-dia-de-pago/`. Si corres en la otra máquina, léela por `ssh mini` o cópiala a tu carpeta temporal. Es solo referencia: no subas el parche de la maqueta.
- En A, la primera vez que se toca la opción Yala pregunta «¿Qué día te pagan?»; después se cambia en el mismo menú. En el Panel se lee el nombre y, debajo, las fechas. «Este mes» no cambia.
- **Tarjetas de crédito:** este ciclo es un solo día elegido por la persona, el día en que le pagan. Cada tarjeta de crédito ya tiene su propio `creditCardStatementDay` («Día de corte») y `creditCardPaymentDay` («Día de pago») en `Yala/Models/Account.swift`, y su estado de cuenta lo calcula `CreditCardStatementLogic`. Son independientes: el ciclo nuevo no lee ni cambia los días de ninguna tarjeta.

Es la primera de dos piezas. La segunda lleva el ciclo a Presupuestos, a los avisos de Estadísticas y a Informes.

## Qué se pide

1. **Ciclo:** un mes que va del día en que te pagan al día anterior del mes siguiente (con el 25: del 25 nov al 24 dic). Días 29 a 31: en los meses cortos empieza el último día. El día elegido se guarda de forma persistente. El pago quincenal queda fuera.
2. **Opción A en el menú de período** del Panel y de Estadísticas, junto a «Este mes», con el ciclo actual y el anterior. La primera vez pregunta «¿Qué día te pagan?»; luego se cambia desde el mismo menú. Las flechas de período avanzan y retroceden de ciclo en ciclo, y la comparación con el período anterior usa el ciclo anterior.
3. **Nombre que se explique solo.** Conserva «Mi mes» como nombre corto, pero nunca lo muestres a secas: en el menú lleva un subtítulo que diga qué es y sus fechas (por ejemplo «Desde el día que te pagan · 25 nov – 24 dic»; antes de configurarlo, «Empieza el día que te pagan»). En la píldora y en la cabecera van el nombre y el rango de fechas. Si el menú nativo no admite subtítulo, pon la explicación en la misma fila o en la hoja de configuración, de modo que nadie tenga que adivinar.
4. **Convivencia con tarjetas de crédito.** Llama a la fila de configuración «Día en que te pagan» (no «Día de pago», que ya es el de cada tarjeta). En la hoja donde se elige el día, una línea breve aclara que es el día en que cobras y que no cambia el día de corte ni el de pago de tus tarjetas. No leas ni escribas los días de las tarjetas.
5. «Período predeterminado» de Ajustes admite el ciclo nuevo. Un valor guardado por esta versión no debe romper una versión anterior que lea la misma preferencia.
6. El menú cabe entero en el iPhone SE: la fila del día va en una línea y en la sección de «Personalizado». Con letra grande, la píldora del Panel queda alineada.
7. Implementación: elige la forma menos invasiva (un caso nuevo de `DetailPeriod` o el rango personalizado con marca de ciclo). Si agregar un caso obliga a tocar `switch` exhaustivos fuera del `toca:`, haz solo esas líneas mínimas y anótalas en el cierre.
8. Pruebas en `YalaTests/CicloDeCobro/`: rangos, meses cortos, ciclo anterior, comparación, persistencia y que dos tarjetas con cortes distintos conservan su estado de cuenta con el ciclo activo. Capturas en SE y grande, claro, oscuro y letra grande.
9. Nota en `tickets/done/2026-12-27-ciclo-dia-de-pago-base-y-menu.md` con lo que queda para la segunda pieza.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- «Este mes» y los demás períodos existentes siguen igual.
- No cambies `CreditCardStatementLogic` ni los días de corte y pago de las tarjetas.
- No toques `gateway/`, `webapp/` ni `Web/`.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Con día 25, el Panel y Estadísticas cuentan del 25 al 24 al elegir la opción, y «Este mes» sigue contando del 1 al fin de mes.
- La opción se entiende sin explicación externa: nombre, qué es y fechas.
- Las tarjetas de crédito conservan sus propios ciclos.
- Pruebas de `YalaTests/CicloDeCobro/` en verde.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · ¿Cabe en un PR?** → Sí. Presupuestos, avisos de Estadísticas e Informes quedan para la segunda pieza, como dice el encargo.

**D1 · ¿Caso nuevo de período o rango personalizado con marca?** → Dos casos nuevos de `DetailPeriod`: `payCycle` y `lastPayCycle`.
Por qué: el rango personalizado compara contra «los mismos días antes», no contra el ciclo anterior, y se queda quieto cuando empieza un ciclo nuevo. Alternativa descartada: la marca sobre `.custom`; obligaba a tratarla aparte en cada comparación.

**D2 · ¿Hasta dónde cuenta el ciclo en curso?** → Hasta hoy, como «Este mes»; lo que se enseña es el ciclo entero («25 nov – 24 dic»).
Por qué: así lo fechado por delante no entra en los totales, igual que en los demás períodos en curso. Lo pendiente y lo proyectado sí llegan al último día del ciclo.

**D3 · ¿Contra qué se compara?** → Contra el ciclo anterior, cortado en el mismo punto (3 dic ↔ 3 nov). El ciclo pasado, entero contra entero.

**D4 · ¿Cómo se guarda como «Período predeterminado» sin romper una versión anterior?** → En la clave de siempre se escribe «Este mes» o «Mes pasado», y el ciclo va en una clave propia que solo vale mientras coincidan.
Por qué: una versión anterior que lee un valor desconocido abre en «Todo el tiempo» (`SessionState.init`), y la clave se sincroniza entre dispositivos.

**D5 · ¿El día viaja a otros dispositivos?** → No en esta pieza: se guarda en el teléfono, como la cifra grande. Sincronizarlo pide una clave nueva en el servidor, y `gateway/` está fuera.

**D6 · ¿Qué pasa en los otros sitios que usan el mismo menú (Informes)?** → No ofrecen la opción todavía. Si el Panel la tenía puesta, Informes enseña las fechas del ciclo.

**D7 · ¿Qué hace elegir el día?** → Guarda y pone «Mi mes», la primera vez y al cambiarlo.
