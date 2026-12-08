Yala
# Refinamientos 2.4: menú rápido más grande y fácil de tocar
---
toca: Yala/App/Views/Shared/BotonMas.swift, Yala/Resources/de.lproj/BotonMas.strings, Yala/Resources/en-GB.lproj/BotonMas.strings, Yala/Resources/en.lproj/BotonMas.strings, Yala/Resources/es-419.lproj/BotonMas.strings, Yala/Resources/es-AR.lproj/BotonMas.strings, Yala/Resources/es-ES.lproj/BotonMas.strings, Yala/Resources/es.lproj/BotonMas.strings, Yala/Resources/fr.lproj/BotonMas.strings, Yala/Resources/it.lproj/BotonMas.strings, Yala/Resources/ja.lproj/BotonMas.strings, Yala/Resources/nl.lproj/BotonMas.strings, Yala/Resources/pl.lproj/BotonMas.strings, Yala/Resources/pt-BR.lproj/BotonMas.strings, Yala/Resources/pt-PT.lproj/BotonMas.strings, Yala/Resources/pt.lproj/BotonMas.strings, Yala/Resources/zh-Hans.lproj/BotonMas.strings, YalaTests/BotonMas/BotonMasTests.swift, YalaTests/Refinamientos24/, YalaUITests/Refinamientos24/, capturas/2026-12-07-refinamientos-2-4/, tickets/backlog/2026-12-07-refinamientos-2-4.md, tickets/done/2026-12-07-refinamientos-2-4.md
esfuerzo: medium
cierre: cierra-sola
card: tablero-refinamientos-2-4-menu-rapido-mas-grande-t1ck
---

Pedido de Jürgen (7-dic, 21:47 Lima): «esta funcionalidad está muy chévere pero siento las bolas muy pequeñas, quiero que ocupen más espacio, más grandes, más diámetro, que ocupen más pantalla para que lo veas fácil y rápido. Así pequeños y tan cerca, tu dedo puede taparlos». Lo pidió anotado al final de la cola como refinamiento de 2.4. 2.3.1 está en revisión de Apple (tag `v2.3.1`): nada de esto entra en 2.3.1.

Este encargo es un LOTE DE REFINAMIENTOS 2.4: Frank puede sumar más ajustes chicos aquí antes de que arranque. Haz todos los que aparezcan en este archivo al lanzarse, cada uno con su sección; un solo PR.

Card: `tablero-refinamientos-2-4-menu-rapido-mas-grande-t1ck`. Si sumas otro refinamiento con card propia, enlázala al PR.

Antes de empezar: mira en `git log origin/2.4` y en los PR mergeados recientes si esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.

## 1. Menú rápido del «+»: círculos más grandes, más separados y fáciles de tocar
Captura de Jürgen de cómo se ve hoy: `~/Claude/entregas/2026-12-07-primeros-2-4/referencias-refinamientos/menu-rapido-actual.png` (está en la Mini; si corres en la Max, tráela con `scp mini:Claude/entregas/2026-12-07-primeros-2-4/referencias-refinamientos/menu-rapido-actual.png .`). Mírala antes de tocar nada.

Qué es en el código: el abanico de `BotonMas` (`Yala/App/Views/Shared/BotonMas.swift`). En el Panel, en Registros y en Estadísticas el «+» (`FABStackView`) se mantiene pulsado, se vuelve una X y abre un arco con las opciones (escribir, voz, cámara y Yala IA) en círculos de color (`BotonMasCirculo`), sobre un radio fijo de 104 pt (`radio`) y con el hueco del gesto `ladoGesto`. Hoy los círculos son pequeños y quedan muy pegados: el dedo, que está encima del «+», tapa la opción que quiere elegir.

Qué se pide:
- Círculos del abanico claramente más grandes (más diámetro) y más separados entre sí, con un arco más amplio que ocupe más pantalla, para verlos y acertarles rápido sin que el dedo los tape. Nada de «un poquito»: el cambio tiene que notarse a simple vista en la captura de después.
- Mínimo de Apple para tocar: 44 pt; apunta bastante más arriba (el tamaño que elijas, anótalo en «Decidido sin consultar» con el motivo).
- Que la opción resaltada al arrastrar y la que se elige al soltar sigan coincidiendo con el nuevo tamaño y radio (`BotonMasAbanico.cercana`): ajusta su radio por defecto y sus pruebas en `YalaTests/BotonMas/BotonMasTests.swift`.
- Nada sale de la pantalla ni del área segura, y nada tapa ni se mete debajo de la barra de pestañas; en el SE (pantalla chica), el Pro Max, en horizontal y en iPad.
- Tamaños de letra grandes y de accesibilidad: el abanico sigue usable y los iconos se ven bien.
- Con «Reducir movimiento», abre y cierra sin animación de resorte, como hoy.
- El «+» en sí NO cambia: Jürgen lo aprobó más pequeño y fino el 2-dic-2026 (`compactFabSize`). Tampoco cambia la hoja que sale con un toque corto, salvo que necesites alinearla y lo anotes.
- Si el chip «Hoy» u otro elemento de la captura queda encima o debajo del abanico más grande, resuélvelo dentro de `BotonMas.swift`; si solo se arregla fuera del `toca:`, `BLOQUEANTE:` con el archivo.
- Prueba nueva en `YalaTests/Refinamientos24/` que fije el diámetro mínimo y la separación mínima entre círculos (con mutante: si la achicas, cae).
- Hecha cuando: en el Panel los círculos son claramente más grandes y separados, se eligen bien arrastrando y soltando, nada choca con la barra de pestañas ni con el borde, y hay capturas `capturas/2026-12-07-refinamientos-2-4/antes.png` y `despues.png` (abanico abierto en el Panel, mismo dispositivo y modo), más una en el SE y una con letra de accesibilidad.

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Reglas
- Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador).
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error. El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Si cambian textos, van en los 16 archivos `BotonMas.strings` (10 idiomas y sus variantes regionales), todos en el `toca:`.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas.
- Ticket por archivo en backlog (`tickets/backlog/2026-12-07-refinamientos-2-4.md`), que pasa a done al cerrar. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano, con las capturas antes y después lado a lado.
- Secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», si aplica.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

1. **Base y PR:** `origin/2.4` existe y está viva (el `CLAUDE.md` la da por borrada el 6-dic: dato viejo). La rama nace de
   `origin/2.4` y el PR va contra `2.4`, como pide el encargo.
2. **¿Ya hecho?** No: `git log origin/2.4` no trae cambios al abanico desde el lote de fluidez del 2-dic.
3. **Tamaño:** círculos de 64 pt (antes 48; Apple pide 44). Es el tamaño de los de la hoja (62) redondeado y deja la
   opción resaltada en 80 pt.
4. **Radio:** 168 pt (antes 104), con 4 opciones quedan ~23 pt entre círculos (antes ~6). Se encoge solo si el contenedor
   no da (iPhone SE girado), con mínimo 140 pt, para que nada salga de la pantalla; la medida es del contenedor del «+».
5. **Nombre de la opción resaltada:** pasa a capa encima del círculo (ya no empuja el círculo hacia abajo) y, en la mitad
   derecha del arco, se alinea al borde derecho para no salirse con letra grande. Letra topada en AX1.
6. **Sin cambios:** el «+», la hoja del toque corto, los textos (no hay strings nuevos) y Reducir movimiento.
7. **Pruebas:** unitaria en `YalaTests/Refinamientos24/` (diámetro, hueco, cabe en SE/girado/iPad, soltar elige) con
   mutante; XCUITest en `YalaUITests/Refinamientos24/` que mantiene, arrastra y suelta sobre una opción.
8. **Capturas:** antes y después en el iPhone 17 Pro (Panel, abanico abierto), más SE y letra de accesibilidad, con
   `axe touch --down` y `simctl io screenshot`.
