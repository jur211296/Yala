---
card: YAL-55
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-25
toca: Web/src/content/guides.ts, Web/src/pages/guias/[slug].astro, Web/src/pages/guias/index.astro, Web/src/content/featuresNew.ts, Web/src/content/home.ts, Web/src/components/site/SiteShell.astro, Web/public/_redirects, Web/public/.well-known/apple-app-site-association, Web/public/llms.txt, Yala/App/Logic/Integraciones/IntegracionesGuiasWeb.swift, Yala/App/Logic/IntegracionesGuia/IntegracionGuiaEnlace.swift, Yala/App/Logic/EnlaceUniversalPro/EnlaceUniversalProLogic.swift, Yala/App/Scenes/SceneRoot.swift, YalaTests/GuiasWebEnlace/, tickets/done/web-guias-renombrar-y-qr.md
---
# Web: renombrar las guías del banco, redirigir las viejas y poner un QR por guía que abra la guía en el iPhone

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover el backlog de producto de 2.4: a la cola directo lo ya decidido. YAL-55 ya está decidida: Jürgen aprobó el 8-dic (t2318u) la ronda 2 de Integraciones.

Pedido de la card: la app ya dice «Avisos de apps» y «Correos» (`integraciones24.name.avisos`, `integraciones24.name.correos`); la web (`Web/src/content/guides.ts`) sigue con «Aviso del banco» (`aviso-del-banco`) y «Correo del banco» (`correo-del-banco`). Hay que renombrar esas guías con sus direcciones y redirigir las viejas; corregir «Mostrar vista previa» a «Previsualización» y «Wallet» a «Cartera»; y poner un código QR en cada guía que abra en el iPhone la guía de Yala en el mismo paso.

Ya preparado en la app: `IntegracionGuiaEnlace` lee `https://yala-app.pe/guias/<guía>/?paso=3` y da la guía y el paso, y arma el enlace que pinta el QR. Su comentario dice que quedaba fuera que el arranque de la app reciba el enlace, el archivo de asociación del sitio y el QR de cada guía. Revisado el 25-dic: `IntegracionGuiaEnlace` no se usa todavía desde el arranque, y `apple-app-site-association` solo abre `/invite` y `/pro`. La tabla de direcciones de la app (`IntegracionesGuiasWeb.slug`) todavía usa `aviso-del-banco` y `correo-del-banco`.

La nota original para Jhon no está en la Max; trabaja con lo que dice la card y este encargo.

## Qué se pide

1. **Renombrar** en la web las guías «Aviso del banco» → «Avisos de apps» y «Correo del banco» → «Correos», con direcciones nuevas acordes (`avisos-de-apps`, `correos`), en títulos, índice, enlaces desde funciones, portada, menú y `llms.txt`. Los archivos de video y PDF pueden conservar su nombre si la página nueva los usa; dilo en el cierre.
2. **Redirigir** las direcciones viejas (`/guias/aviso-del-banco/`, `/guias/correo-del-banco/` y sus PDF si cambian) a las nuevas con 308, en `Web/public/_redirects` o donde la web resuelva redirecciones (Cloudflare Workers).
3. **Corregir textos**: «Mostrar vista previa» → «Previsualización» y «Wallet» → «Cartera» donde salgan en las guías.
4. **QR por guía**: en cada guía, un QR (visible en computadora) que apunte a `https://yala-app.pe/guias/<guía>/?paso=N` del paso que se está viendo, o al primer paso si la página no tiene pasos separados. Usa el mismo formato que arma `IntegracionGuiaEnlace.enlace`.
5. **Abrir el enlace en la app**: que el arranque reciba el enlace universal de guía y abra esa guía en ese paso, reutilizando `IntegracionGuiaEnlace.destino` y el camino que ya usa `/pro` (`EnlaceUniversalProLogic`). Suma `/guias/*` a `apple-app-site-association`. La tabla `IntegracionesGuiasWeb.slug` debe reconocer los nombres nuevos y seguir reconociendo los viejos, para que un QR o enlace antiguo abra la guía.
6. No publiques la web: el PR deja el cambio listo y el despliegue lo hace Dan después.

El `toca:` nombra los archivos probables; confirma en el código. Pruebas nuevas de la app en `YalaTests/GuiasWebEnlace/`. Nota en `tickets/done/web-guias-renombrar-y-qr.md`.

## Qué NO hay que tocar

- El contenido de las guías más allá de los nombres y los dos textos pedidos.
- Otras páginas de la web, la app fuera de las guías de Integraciones y sus enlaces.
- `gateway/`, `webapp/`. No despliegues la web ni subas a TestFlight.

## Cómo se sabe que está bien

- Las guías de la web se llaman «Avisos de apps» y «Correos», con direcciones nuevas, y las viejas redirigen (comprobado con la web construida en local).
- No queda «Mostrar vista previa» ni «Wallet» en las guías.
- Cada guía muestra su QR; capturas de antes y después de las guías en computadora y en teléfono.
- Un enlace `https://yala-app.pe/guias/<guía>/?paso=N` abre en la app esa guía en ese paso, con nombres nuevos y viejos; pruebas que lo fijan. Si puedes, compruébalo en el simulador abriendo el enlace.
- La web construye sin errores; PR a `2.4` en auto-merge. En el cierre, la lista de lo que Dan tiene que desplegar.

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

## Paso 0 (la sesión, 25-dic)

- Los pasos de la web y de la app no se numeran igual: el QR lleva el paso de la app (`appSteps`).
- La página enseña todos los pasos juntos: un selector «Voy en el paso» elige el código; de entrada, el primero.
- `/guias/*` entero en el archivo de asociación abriría Yala con los PDF y con guías que la app no tiene: se nombran seis
  guías y se exige `?paso`.
- La Bandeja y Dividir una boleta no tienen guía en la app: su QR abre la página en el teléfono.
- Presentar la guía pide salir del `toca:` (router, `ContentView`, destinos de Ajustes). Es el único camino; va anotado.
- La página de la función «Correo del banco» (`/funciones/correo-del-banco/`) no es una guía: no se renombra.
