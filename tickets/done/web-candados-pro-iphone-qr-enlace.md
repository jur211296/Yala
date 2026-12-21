---
id: web-candados-pro-iphone-qr-enlace
status: done
area: "pro, web, enlaces universales"
created: 2026-12-20
updated: 2026-12-20
card: YAL-638
source: "encargo 2026-12-20-web-candados-pro-iphone-qr-enlace (Jürgen, «Vamos con todo lo recomendado», t2492u; propuesta 3 de maquetas-revision-paywall)"
---

# Candados Pro de la web llevan al iPhone con QR o botón

Propuesta 3 de la revisión del paywall (`tickets/done/maquetas-revision-paywall.md`). Antes, los candados Pro de Yala web
explicaban que algo era de Pro y no llevaban a ningún sitio. Ahora llevan a la página de Pro de la app en el iPhone.

> **El enlace universal solo funciona en producción cuando se despliegue el sitio (`Web/`) con el AASA nuevo, con OK de
> Jürgen.** Hasta entonces, el QR y el botón abren la página web `yala-app.pe/pro` de hoy (404 en producción hasta el
> despliegue). Nada se desplegó en esta sesión.

## Qué cambia para quien usa Yala

- **Yala web, seis candados.** Yala IA, el resumen con IA del Panel, Apuntar con IA, Salud financiera, el Conciliador y
  Ajustes › Organización (solo con plan gratis). En la computadora enseñan un QR («Ábrelo en tu iPhone»); en el celular,
  el botón «Abrir Yala Pro en el iPhone». El Conciliador cambia «Entendido» por «Ahora no». Salud financiera deja «Ver
  Pro» (que llevaba a Ajustes) por el mismo camino al iPhone.
- **Sitio.** La tarjeta Yala Pro de la portada lleva «Activar Yala Pro en el iPhone», que abre `/pro`.
- **Página `/pro` del sitio** (destino del enlace sin la app o fuera del iPhone): «Yala Pro se activa en tu iPhone», dos
  pasos, «Descargar en App Store», «Abrir en Yala» (`yala://pro`) y, en pantallas anchas, el QR. Diez idiomas, como
  `/invite`. Sin precios.
- **iOS.** `https://yala-app.pe/pro` (enlace universal) y `yala://pro` abren el Panel con la página de Pro (la misma hoja
  que el banner del Panel, `source: "universalLink"`). En la sesión de solo grupos ofrecen activar Yala completo. Las
  invitaciones no cambian.

## Qué se tocó

- Web: `webapp/src/client/app/CandadoProIPhone/` (componente, CSS y textos en 16 idiomas; «Ahora no» sale de
  `mascotaChat.ahoraNo` de la app) y los seis candados.
- Sitio: `Web/public/.well-known/apple-app-site-association` (ruta `/pro`; `/invite` igual), `Web/src/pages/pro.astro`,
  `Web/src/components/home/Home.astro`.
- iOS: `Yala/App/Logic/EnlaceUniversalPro/EnlaceUniversalProLogic.swift`, `YalaAppDelegate.swift`, `SceneRoot.swift` y,
  fuera del `toca:` con OK del bot dueño (opción A), `Models/RouterIntent.swift` (caso `UpgradeFeature.proPage`) y
  `Views/Panel/PanelShell.swift` (su rama). No se tocó `SubscriptionView` ni nada del paywall o de Primeros pasos.
- Pruebas: `YalaTests/EnlaceUniversalPro/EnlaceUniversalProLogicTests.swift`. La web no lleva pruebas nuevas: vitest
  solo recoge `webapp/test/**`; se verificó con capturas del arnés local y las 1935 pruebas existentes en verde.

## Evidencia

Capturas en `~/Claude/entregas/2026-12-20-web-candados-pro-iphone-qr-enlace/evidencia/`: `antes-{claro,oscuro}-1..6-*`
y `despues-{claro,oscuro,celular}-1..6-*` (los seis candados), `antes-7-portada-planes-*` (producción) y
`despues-7-portada-planes-*`, `despues-8-pagina-pro-*`. Sacadas con el Worker real y la nube falsa de las pruebas
(arnés en `…/arnes/`), y `astro dev` para el sitio.

## Pendiente (de Jürgen)

1. Desplegar el sitio `Web/` (AASA y `/pro`) y la web `webapp/`.
2. En el iPhone 14, con una build que traiga este cambio: abrir `https://yala-app.pe/pro` desde Notas o Mensajes → se
   abre Yala en el Panel con la página de Pro. Abrir una invitación de grupo → sigue igual.
