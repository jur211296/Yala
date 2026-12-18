# Que las pruebas de la app vuelvan a pasar en el CI con la imagen nueva de GitHub, y que entre el PR de la build 5
---
toca: .github/workflows/qa.yml, qa/scripts/ci-simulador.sh, qa/scripts/ci-simulador-test.sh, qa/scripts/ci-simulador-fondo.sh, qa/scripts/ci-simulador-fondo-test.sh, qa/scripts/ci-reintentar-rojos.sh, .claude/rules/ci-qa.md, tickets/backlog/2026-12-17-ci-imagen-nueva-sin-tiempo.md, tickets/done/2026-12-17-ci-imagen-nueva-sin-tiempo.md
cierre: cierra-sola
esfuerzo: high
card: YAL-556
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17, 10:55 Lima, desde la sesión que subió la build 5. Jürgen lo aprobó en el chat: de tres opciones (arreglar primero el CI, mergear él el PR saltándose el check, o un cuarto intento) eligió «1», arreglar primero el CI. Si lees esto más de 3 días después, comprueba antes que siga pasando.

Card: https://linear.app/yala-pe/issue/YAL-556

## Contexto (medido el 17-dic)
- El PR #1545 (https://github.com/jur211296/Yala/pull/1545) solo cambia el número de build y documentos. Su corrida de QA es la 50034429451. Tres intentos, los tres caídos por tiempo en las tandas 2 y 3 de «Unit tests». Ninguna prueba en rojo en los registros que se pudieron leer.
- Imagen nueva: `xcode-27-arm64` 20261216.0451.1, publicada el 16-dic a las 18:04 UTC. Imagen anterior: 20261123.0387.2.
- Tanda 2, intento 1 (job 154245272923), imagen nueva: 5.032 pruebas en verde y corte a los 40 min. Huecos muy grandes: 606 s en «el asistente guarda la foto propia en un pago personal», 249 s en `dayOneMovements_countInPanelAvailableAndWidget…`, 224 s en `noSession_noOp()`, que dura 0,045 s.
- Tanda 2, intento 2 (job 154304700177), imagen nueva: 38 min sin ejecutar ninguna prueba. Lo último del registro es `IDESchemeActionSDKRecord` de xcodebuild.
- Tanda 1, intento 1 (job 154245272662), imagen anterior: verde, 16 min de pruebas. Las tres tandas del PR #1534, con el mismo código de app, también verdes en la imagen anterior (25 a 32 min el job entero).
- Tanda 3 (tres intentos) y tanda 2 del intento 3: agotaron el tiempo y su registro da 404. No se sabe en qué imagen corrieron.
- Descartado: el runtime. Las dos imágenes usan Xcode 27.1 (27A9275) e iOS 27.0 (24A434), y en la nueva el simulador arranca en 81-87 s.
- Es correlación, no causa probada. Precedentes de imágenes que rompieron el CI: `.claude/rules/ci-qa.md`, «El runtime del simulador nunca pasa del SDK», y las cabeceras de `qa/scripts/ci-simulador.sh`.

## Qué se pide
1. Confirma que sigue pasando: corridas recientes de QA con pruebas de la app, su imagen (línea `Entorno:` del paso del simulador) y su resultado. Mira si GitHub publicó otra imagen o si hay un aviso en actions/runner-images. Si ya se arregló solo, no cambies nada: ve al punto 4.
2. Busca la causa con la menor cantidad de corridas. Compara los dos registros de la tanda 2 con uno verde: qué ocupa la máquina (procesos, CPU, memoria, disco) mientras xcodebuild se atasca. Una instrumentación corta del paso vale si hace falta, y se deja solo si sirve para la próxima vez.
3. Arregla lo que sea la causa, en los ficheros de `toca`. No vale solo subir el tope: hubo un intento de 38 min sin ninguna prueba. Si la solución es repetir rápido una tanda que no arranca, que corte pronto, avise con el motivo y nunca dé verde sin pruebas ejecutadas. Cada cambio de script lleva su banco.
4. Con el arreglo en `origin/2.4`, haz que el PR #1545 lo recoja (un merge de `origin/2.4` en su rama, o rebase con `--force-with-lease`: todos sus commits son de la sesión de la build 5) y comprueba que sus checks pasan y que se mergea. Un `gh run rerun` no recoge el arreglo. Esta es una excepción expresa a «no se espera el CI»: este PR y el tuyo sí se esperan.
5. Al figurar #1545 como MERGED, cierra la card YAL-525 (subida de la build 5) si sigue abierta, con `tablero cerrar YAL-525 --veredicto done`.

## Cómo se sabe que está bien
- Las tres tandas de «Unit tests» pasan en una máquina con la imagen nueva, con el número de pruebas de siempre (la línea `Entorno:` del registro lo prueba), y el PR #1545 está MERGED.
- O queda demostrado que la imagen nueva no tiene arreglo de nuestro lado: informe con la prueba, card en «Espera decisión» con 2 o 3 opciones, y #1545 sin forzar.

## Qué NO hay que tocar
- Código de la app ni pruebas de la app. Nada de quitar pruebas, ponerlas en cuarentena o hacer opcional el check para que pase.
- Nunca `--admin`, ni saltarse un check requerido, ni tocar el ruleset de GitHub.
- Gasto: las corridas macOS cuestan minutos. Tope de 6 corridas de CI de la app en total, contando las de los dos PR. Nada de runners más grandes ni de pago. Si el tope no alcanza, para y deja la decisión en la card.
- La build 5 de TestFlight ya está subida y no se vuelve a subir. El número de build no cambia.
- No cambies la versión de Xcode del CI: va con la release, no con un incidente.

## Entrega
- PR contra 2.4 con el arreglo, la regla en `.claude/rules/ci-qa.md` y el ticket en `tickets/`. Artifact corto con la causa, la prueba y el antes y después de los tiempos.

## Paso 0 (decidido por la sesión, 2026-12-17)

- **¿Sigue pasando?** Sí. Del 16 al 17-dic, con registro legible: con la imagen 20261123 las tandas completan siempre
  ~6.300-6.600 pruebas; con la 20261216.0451.1 solo 1 de 9. No hay imagen posterior. GitHub lo reconoce hoy en
  actions/runner-images#15374 y propone usar el simulador 27.2 en vez del 27.0.
- **Los «404» de los registros**: los de tandas canceladas por el tope del job son reales; los demás se leen con
  `gh api --allow-escape-sequences`.
- **Experimento**: una corrida, una variante por tanda (27.0 con reposo · 27.2 · 27.0 de control) y un medidor de la máquina.
- **Presupuesto**: 6 corridas en total; 1 reservada para el PR de la build 5.
- **Qué no se hace**: tocar pruebas, cambiar de Xcode, hacer opcional el check, subir topes.
