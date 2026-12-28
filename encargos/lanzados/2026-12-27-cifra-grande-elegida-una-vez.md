Yala
# Elegir una vez la cifra grande de toda la app, con «Tu saldo hoy» de fábrica
---
card: YAL-24
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/Views/Panel/HeroMonthView.swift, Yala/App/Views/Panel/PanelSectionsConfigView.swift, Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift, Yala/App/Views/Statistics/StatsHeroView.swift, Yala/App/Views/Statistics/TrendsTabView.swift, Yala/App/Views/Statistics/InfoSheets/HeroInfoSheet.swift, Yala/App/Logic/PanelHeroFigureLogic.swift, Yala/App/Logic/StatsHeroCaptionLogic.swift, Yala/App/Logic/HeroClaroLogic.swift, Yala/App/Logic/CifraGrande/, YalaTests/CifraGrande/, YalaTests/HeroEstadisticasLimpio/HeroEstadisticasLimpioTests.swift, YalaTests/StatsHeroCaptionWiringTests.swift, tickets/done/2026-12-27-cifra-grande-elegida-una-vez.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Jürgen eligió la opción C para la cifra grande de cada vista (YAL-24, t2581u-3): la persona la elige una vez y vale para toda la app; de fábrica, «Tu saldo hoy». Esto sustituye la decisión del 20-nov-2026 (t1832u y, en parte, t1833u) de mostrar «Tu dinero hoy» en Estadísticas.
- Propuesta: `tickets/done/maquetas-hero-de-cada-vista.md` (PR #1724). Artifact: https://claude.ai/artifact/CVT2tvxPjqjEmunKy2gWJz. La maqueta (parche y capturas) está en la Mini, en `~/Claude/entregas/Yala--maquetas-hero-de-cada-vista/`. Si corres en la otra máquina, léela por `ssh mini` o cópiala a tu carpeta temporal. Es solo referencia: no subas el parche de la maqueta.
- En C, el nombre de la cifra es un menú y la opción también está en «Configurar Panel». Opciones: saldo, dinero y «Te queda».
- Hoy, con los mismos datos, el Panel dice 120,002.72 y Estadísticas 121,287.02, y en Tendencias salen las dos cifras en la misma pantalla.

## Qué se pide

1. Construye la opción C: una sola preferencia persistente para la cifra grande del Panel, Estadísticas y Tendencias. De fábrica, «Tu saldo hoy». Guárdala en un almacén propio en `Yala/App/Logic/CifraGrande/`.
2. Se cambia desde el nombre de la cifra (menú) y desde «Configurar Panel». Cada opción del menú lleva su explicación; la maqueta no la mostraba con un `Picker` en línea, así que móntala de otra forma.
3. Distribución y Registros comparten cabecera con Estadísticas (`StatsHeroView`) y cambian igual.
4. Conserva lo demás de la decisión del 20-nov: «al cierre» en períodos cerrados y el hero limpio de Estadísticas (número grande con título más ingresos y gastos con flechas, sin rótulos Ingresos/Gastos ni la línea de X registros o X categorías).
5. «Te queda» solo aparece si la persona lo elige. Si es negativo, usa el texto que ya usa la nota de salud («Te pasaste por»).
6. La hoja del «?» explica las tres cifras, incluida «Te queda».
7. La marca «≈» de la cifra grande sigue a la cifra que se muestra.
8. «Solo gastos» y las métricas Ingresos y Gastos de Tendencias siguen como hoy.
9. Actualiza las pruebas que fijaban «Tu dinero hoy» en Estadísticas y agrega las nuevas en `YalaTests/CifraGrande/`. Capturas en iPhone SE y grande, claro, oscuro y letra grande.
10. Nota en `tickets/done/2026-12-27-cifra-grande-elegida-una-vez.md`.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No cambies el cálculo de saldos, dinero ni disponible: solo cuál se muestra.
- No cambies la nota de salud financiera ni su sección Compromisos.
- No toques `gateway/`, `webapp/` ni `Web/`.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Con la app recién instalada, Panel, Estadísticas y Tendencias muestran «Tu saldo hoy» con la misma cifra.
- Cambiarla en un sitio la cambia en todos y se conserva al reabrir.
- Pruebas de `YalaTests/CifraGrande/` y las del hero en verde.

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

## Paso 0

Decidido antes de construir (modo semi; Jürgen ya eligió la opción C, así que nada de esto es vital):

- **Dónde se guarda:** almacén propio en `Yala/App/Logic/CifraGrande/`, por teléfono, sin sincronizar. Un valor que la versión no conoce vuelve a «Tu saldo hoy».
- **Dónde se cambia:** tocando el nombre de la cifra (Panel, Resumen, Tendencias, Distribución y Registros) y en «Configurar Panel» › «Cifra principal». El nombre lleva una flechita.
- **La explicación de cada opción:** un interruptor con dos textos dentro del menú; iOS pinta el segundo debajo, en chico.
- **Panel:** el saldo y el dinero son siempre los de hoy; «Te queda» sigue al período. Con otra cifra en grande, el saldo pasa a la línea chica.
- **Estadísticas:** «al cierre» con un período cerrado; «Te queda» en pasado.
- **«Te queda» en negativo:** «Te pasaste por» y el importe sin signo.
- **La marca «≈» de «Te queda»:** la del neto (`amountsAreApproximate`, `balanceIsApproximate`), no la suma de sus dos lados.
- **«Solo gastos», métricas Ingresos/Gastos y chips de un lado:** sin menú, como hoy; en «Solo gastos» tampoco sale la fila de «Configurar Panel».
- **Fuera del `toca`, consultado con el bot (opción A en las dos):** `Yala/Utils/DataWipeService.swift`, para que «Vaciar datos» borre la elección, y una línea de `RecordsTabView.swift`, para la marca «≈» del neto en Registros.
