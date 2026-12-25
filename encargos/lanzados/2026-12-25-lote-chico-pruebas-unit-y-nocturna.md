---
card: YAL-763, YAL-769
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-25
pruebas-pesadas: si
toca: YalaTests/ResumenAproximadosYEstabilidad/CorteDelHeroTests.swift, YalaTests/Avisos24Aprobar/Avisos24AprobarAplicarTests.swift, YalaTests/LoteL30MilesDeRegistros/LoteL30DeshacerTests.swift, qa/scripts/ci-simulador-aligerar.sh, qa/scripts/ci-simulador-fondo.sh, .github/workflows/qa.yml, tickets/done/lote-chico-pruebas-unit-y-nocturna.md
---
# Lote chico de CI: acelerar las tres suites de unit más lentas y medir la nocturna de interfaz con el simulador aligerado

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover ya el lote chico lanzable de 2.4: YAL-722, YAL-127, YAL-703, YAL-763 y YAL-769. Esta sesión hace los dos de pruebas y CI (YAL-763, YAL-769); los tres de la app van en otra sesión, `lote-chico-bandeja-prestamos-y-widget`, sin archivos en común.

Revisado el 25-dic contra `origin/2.4`: los dos siguen abiertos. El `toca:` nombra los archivos probables; si algo está en otro archivo concreto, tócalo y dilo en el cierre.

## Qué se pide

1. **YAL-763 · Tres suites de unit se llevan el 18 % del tiempo de pruebas del CI.** Medido en YAL-738: `CorteDelHeroTests` (223 s en el runner; un solo caso son 60 s en la Mini), `Avisos24AprobarAplicarTests` (210 s) y `LoteL30DeshacerTests` (115 s), de 3 110 s en total. Busca por qué tardan (datos sembrados de más, recálculos repetidos, esperas) y que comprueben lo mismo en menos tiempo. No cambies lo que comprueban ni el código de la app. Mide antes y después en la misma máquina.
2. **YAL-769 · Probar la nocturna de interfaz con el simulador aligerado.** Ticket `tickets/backlog/nocturna-interfaz-con-simulador-aligerado.md`. Los unit apagan 136 servicios de iOS que Yala no usa antes de arrancar (`qa/scripts/ci-simulador-aligerar.sh`, pedido solo por el job de unit con `SIM_ALIGERAR=1` en `qa/scripts/ci-simulador-fondo.sh`); la interfaz corre con el iOS entero. Cada tanda gasta 8-16 min en calentar el simulador y el runner. Riesgo: alguna prueba puede necesitar un servicio apagado (`chronod` para widgets, `assistantd` para Siri, `healthd` para Salud).
   - Prepara el cambio para aligerar **una sola tanda** de interfaz, con el script antes de «Calentar el simulador», detrás de una variable o entrada del workflow para poder apagarlo sin revertir.
   - Mide esa tanda con y sin aligerar (tiempos y rojos) y compara con la noche anterior. Si no puedes lanzar la nocturna en GitHub por tu cuenta, mide en el simulador de la máquina con la misma tanda y dilo; no cambies secretos ni permisos.
   - Deja la decisión escrita con las cifras: si gana y no rompe nada, qué falta para pasarlo a todas las tandas; si rompe una suite, qué servicio quitar de la lista. No lo pases a todas las tandas en esta sesión.

Nota del trabajo en `tickets/done/lote-chico-pruebas-unit-y-nocturna.md`; mueve a `tickets/done/` el ticket de YAL-769 si queda decidido.

## Qué NO hay que tocar

- El código de la app ni lo que comprueban las tres suites.
- Las tandas de unit de la nocturna, que ya van aligeradas.
- Lo de la app del lote chico, la mascota flotante y el lote de cinco detalles chicos.
- `gateway/`, `webapp/`, `Web/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- YAL-763: las tres suites juntas bajan a la mitad (o se explica con cifras por qué no se puede sin perder cobertura) y siguen cazando el fallo para el que se escribieron, comprobado con una mutación. Tabla de antes y después.
- YAL-769: hay cifras de una tanda de interfaz con y sin simulador aligerado, comparadas con la noche anterior, y la decisión tomada y escrita.
- PR a `2.4` en auto-merge. Al cerrar, deja el resultado en las dos cards (YAL-763, YAL-769).

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que cada punto sigue vigente; si alguno ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros. El catálogo de textos (`Yala/Resources`) no se reserva: textos nuevos en su bloque, en los 16 idiomas.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

---

## Paso 0 · decisiones tomadas (sin vitales)

- YAL-763: se arregla la semilla (`CuelguesFixture.swift`, fuera del `toca:`) y el vaciado de L30, no `TestHelpers`, que usa toda la suite.
- `Avisos24AprobarAplicarTests` no se toca: YAL-738 ya la dejó en 0,5 s en el runner.
- YAL-769: se mide en GitHub con una rama de prueba recortada, no con la nocturna entera (ocho horas de cuatro Mac).
- Tanda 15, porque lleva `SiriIntentsUITests`; se apaga con la variable `UI_TANDA_ALIGERADA`, no con un cambio de código.
- No se pasa a todas las tandas: seguimiento en YAL-777.
