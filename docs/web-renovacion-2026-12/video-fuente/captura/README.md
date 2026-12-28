# Cómo se grabaron los medios de la web (4-dic-2026)

Clips y capturas de la app real: Yala Dev de `2.3.1` (la pantalla dice «Versión 2.3 (Build 16)») en el simulador
iPhone 17 Pro de la Max, con las semillas `-uitest-*`. Nada de `Yala/` ni de `YalaUITests/` se tocó: la app se lanza
con `simctl launch` y se conduce desde fuera con `axe`.

Estos guiones son copia de los que corrieron en el scratchpad de la sesión. Allí usaban rutas absolutas; aquí leen
`YALA_CAPTURA_TMP` (por defecto `/tmp/yala-captura`) y `YALA_SIM_UDID`. La copia pasó `bash -n`, pero no se volvió
a correr desde el repo.

## Antes de grabar

1. Compilar: `xcodebuild -project Yala.xcodeproj -scheme "Yala Dev" -destination 'platform=iOS Simulator,id=<udid>' -derivedDataPath <ruta> -jobs 2 build`.
2. `xcrun simctl boot <udid>`, `simctl install <udid> <ruta>/Build/Products/Debug-Dev-iphonesimulator/Yala.app`.
3. `xcrun simctl status_bar <udid> override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4`.
4. `mkdir -p $YALA_CAPTURA_TMP/{raw,stills,guias,shots}`.

## Guiones

| Guion | Qué hace |
|---|---|
| `launch.sh <es\|en> <light\|dark> <semilla> [flags]` | Relanza la app con `-uitest -uitest-reset -uitest-skip-onboarding -uitest-pro`, el tema (`-userTheme 1` claro, `2` oscuro) y el idioma |
| `lib.sh` | Toques, escritura, grabación (`rec_start` / `rec_stop`) y `guion`, que manda los pasos por `axe batch` |
| `ui.py [filtro]` | Lista el árbol de accesibilidad en una línea por elemento |
| `flow-<pieza>.sh <idioma> <tema>` | Graba un clip: `hero`, `boleta`, `anotar`, `findemes`, `saldos` |
| `all-clips.sh` | Los cinco clips en las cuatro variantes |
| `encode.sh` / `encode-all.sh` | A 450 px de ancho, 30 fps: `.mp4` (H.264, `-crf 28`), `.webm` (VP9, `-crf 39`) y póster `.webp` |
| `stills.sh <idioma> <tema> [pieza…]` y `stills-encode.sh` | Capturas fijas y su paso a `.webp` de 660 px |
| `guia-{apple-pay,aviso,correo,conecta-tu-ia,bandeja,boleta}.sh <tema>` y `guia-encode.sh <guia>` | Material paso a paso de las guías (solo español). Ver «Las guías, con la 2.4» |

## Semillas por pieza

| Pieza | Semilla y flags |
|---|---|
| `hero-bandeja`, `bandeja`, `bandeja-ia`, `panel` | `realista -uitest-inbox-joined-draft -uitest-inbox-ai-drafts` |
| `boleta` | `grupos -uitest-deeplink groups -uitest-ai-consent -uitest-receipt-split boleta -userName Camila` |
| `anotar`, `nuevo-registro`, `fin-de-mes`, `presupuestos` | `realista` |
| `saldos`, `compartido`, `persona`, `grupo` | `grupos -uitest-deeplink groups -userName Camila` (las fijas, además `-uitest-seed-compartido-persona`) |
| `yala-ia` | `realista -uitest-ai-consent -uitest-ai-chat-ready -uitest-chat-draft` |
| `yala-ia-pregunta` (solo español) | lo mismo con `-uitest-chat-conversation` |
| `tu-ia`, `correo-banco`, `importar`, `apple-pay` | `realista -uitest-conecta-tu-ia-demo -uitest-bank-email` |
| `modos` | `realista -uitest-bank-email -uitest-fake-attest-support` |
| `solo-gastos` | `realista -uitest-expenses-only` |
| `voz-foto` | `realista -uitest-ai-consent -uitest-voice-result one -uitest-voice-live` |

## Las guías, con la 2.4 (28-dic-2026)

Las seis se regrabaron con el esquema **Yala** en Debug (no Yala Dev) y `lib-video-guias.sh`. Las cuatro de Integraciones
van pantalla a pantalla con la guía de la app: `paso_guia` graba la pantalla de antes, «Siguiente» y la nueva, y
`paso_final` espera el gasto de ejemplo que trae la app (`-uitest-integracion-guia-llega`). Si la app suma o quita un
paso, cambian a la vez el guion, `steps` y `appSteps` de `guides.ts`; `GuiasWebEnlaceTests` lo avisa.

Orden completo, por guía: `guia-<x>.sh light` y `dark` → `guia-encode.sh <carpeta>` → `../guias/video.sh <carpeta>
<nombre>` → `../guias/pdf.py`. Borra antes los `paso*` viejos de la carpeta: `video.sh` monta todos los que encuentre.

- `axe` 1.8 ya ve lo de dentro de las hojas: los toques nuevos van por identificador (`tapi`), no por punto.
- «Conecta tu IA» empieza con la guía ya abierta: la semilla que da la cuenta (`-uitest-conecta-tu-ia-demo`) da Claude
  por conectado, y grabar el camino enseñaría «Conectado» a quien todavía no lo está.

## Trampas medidas ese día

- **Cada `axe` suelto tarda ~1,3 s.** Un clip conducido orden a orden salía de 25 s. Los pasos van por `axe batch`
  (`guion` en `lib.sh`), en una sola sesión.
- **El teclado físico del simulador sigue al idioma de la app.** En español es el latinoamericano: la tilde es la tecla
  47 seguida de la vocal, y «@» es Opción+Q. En inglés es el de EE. UU.: Opción+E y la vocal, y «@» directo. Con el
  mapa equivocado salió «Mart[in» y «Lunch œ». `guion` elige según `$L`.
- **La boleta de ejemplo asigna las líneas por nombre** (Carla, Martín, Rocío). Un nombre mal escrito cambia el reparto.
- **Un arrastre lento sobre una fila la abre.** En el detalle de salud financiera, `swipe --duration 1.2` entraba en el
  presupuesto. Con `0.55` desplaza.
- **El orden de «Para quedar a mano» cambia entre visitas.** `flow-saldos.sh` busca la fila de Ana con la pantalla ya
  puesta.
- **`simctl io recordVideo` solo escribe un fotograma cuando la pantalla cambia.** `encode.sh` rellena con `tpad` y toma
  como inicio el segundo fotograma, que es el primer toque.
- **Tras `scrollto`, la lista de Ajustes sigue moviéndose.** Un toque inmediato caía dos filas más arriba. Se repite
  `scrollto` tras 2 s antes de tocar.
- **`axe` no ve el contenido de las hojas.** Dentro de la Bandeja, la boleta o el registro, los toques van por punto.
- En zsh, `set -- $v` no parte `"es dark"`: salió una tanda entera con el tema vacío.

## Lo que la build Dev enseña y no debería salir publicado

- `tu-ia`: la dirección del conector es la de pruebas (`yala-mcp-staging…workers.dev/mcp`). La captura está desplazada
  al final, pero la dirección asoma arriba: recortar.
- `modos`: debajo de las tarjetas hay una fila «Modo Nube · Auth — Panel DEBUG (solo Yala Dev)»: recortar.
- La semilla trae un presupuesto llamado «Maia 🐶» y los borradores de la Bandeja salen con la categoría «Accesorios y
  juguetes».

## Piezas derivadas (no salen directas de un guion de captura)

| Pieza en `Web/public/media/v4/` | De dónde sale |
|---|---|
| `dia-cafe`, `dia-almuerzo`, `dia-compras`, `dia-cena`, `dia-mes` | `recortes.sh`: un trozo de 402×268 pt de un fotograma de la grabación cruda de cada clip |
| `ia-borradores` | Recorte de `bandeja-ia` (660×440 desde y=735; en inglés, y=770) |
| `datos` | Recorte de `modos` (660×770 desde y=215). La captura entera no se publica: abajo trae la fila «Modo Nube · Auth — Panel DEBUG (solo Yala Dev)» |
| Pósters de `hero-bandeja` | El fotograma al 30 % del clip (la Bandeja ya abierta), no el primero (el Panel) |

## Capturas que se hicieron y no se publican

`tu-ia` (asoma la dirección de pruebas del conector), `modos` (la fila de depuración), y `apple-pay`, `compartido`,
`grupo`, `importar`, `nuevo-registro`, `panel`, `presupuestos` y `yala-ia-pregunta`, que ninguna página usa todavía.
Se regeneran con `stills.sh`.
