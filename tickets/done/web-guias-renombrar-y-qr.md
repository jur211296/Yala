---
id: web-guias-renombrar-y-qr
status: done
area: "web, integraciones, enlaces universales"
created: 2026-12-25
updated: 2026-12-25
card: YAL-55
source: "encargo 2026-12-25-web-guias-renombrar-y-qr (Jürgen, t2575u; ronda 2 de Integraciones, t2318u)"
---

# Guías de la web: «Avisos de apps» y «Correos», y un QR que abre la guía en el iPhone

> **Nada de esto se ve hasta desplegar `Web/`, y conviene que salga junto con la 2.4.** El archivo de asociación entrega
> los enlaces de las guías a la app, y la 2.3.1 no sabe abrirlos: con ella, el código abriría Yala sin ir a la guía.

## Qué cambia para quien usa Yala

- La web llama a las guías como la app: «Avisos de apps» (`/guias/avisos-de-apps/`) y «Correos» (`/guias/correos/`), en
  la guía, el índice, la portada y `llms.txt`. Las direcciones de antes y sus PDF redirigen con 308.
- Los pasos dicen «Previsualización» y «Cartera», como el iPhone, y la ruta de 2.4 («Ajustes, Integraciones»).
- En la computadora, cada guía lleva un código QR. En las cuatro que la app tiene (Avisos de apps, Correos, Apple Pay y
  Conecta tu IA) se elige en qué paso vas y Yala abre esa guía en ese paso. La Bandeja y Dividir una boleta no tienen
  guía en la app: su código abre la misma página en el teléfono.
- Con Ajustes o la guía abiertos, el código siguiente los cierra y lleva al paso nuevo. Con un registro a medias, espera.

## Decisiones

- **El número del QR es el paso de la app, no el de la página.** Avisos tiene 6 pasos en la web y 9 en la app:
  `appSteps` (`guides.ts`) dice cuál corresponde a cuál, y una prueba lo cruza con el catálogo.
- **El archivo de asociación nombra seis guías y exige `?paso`**, en vez de `/guias/*`: con el comodín, un enlace normal a
  una guía, un PDF o una guía sin versión en la app abrirían Yala y la persona no podría leer la página.
- En iOS 26, Avisos tiene un paso menos: la app busca el paso por su nombre, no por su número.
- Los PDF de Avisos de apps y Apple Pay siguen solo con texto (`pdf.py --sin-capturas`): sus capturas son de la 2.3.

## Qué se tocó

- Web: `guides.ts`, `GuideQR.astro` (nuevo), `guias/[slug].astro`, `guias/index.astro`, `home.ts`, `llms.txt`,
  `_redirects`, `vercel.json` (el sitio aún puede salir de Vercel), `apple-app-site-association` y los medios renombrados.
- App: `IntegracionesGuiasWeb`, `IntegracionGuiaEnlace`, `SceneRoot`, `YalaAppDelegate` y, fuera del `toca:`, lo que hace
  falta para presentar la guía: `RouterIntent.presentIntegrationGuide`, `RouterConsumerGateLogic`, `ContentView`,
  `ProfileDestination` y `ProfileView`.
- Pruebas: `YalaTests/GuiasWebEnlace/` y `YalaUITests/GuiasWebEnlace/`.

## Pendiente

1. Dan: desplegar `Web/` cuando salga la 2.4.
2. Después, en un iPhone con la 2.4: escanear el código de «Avisos de apps» con el paso 3 elegido → Yala abre la guía en
   «4 de 9» (en iOS 26, «4 de 8»). Abrir `https://yala-app.pe/guias/la-bandeja/` desde Notas → se abre la web.
