---
id: 2026-12-05-guias-de-configuracion-desfasadas-con-ios-27-y-gmail
status: backlog
priority: medium
area: "guias, apple-pay, correo-banco, web"
created: 2026-12-05
updated: 2026-12-28
source: "encargo guias-web-en-video (5-dic-2026), visto al grabar en el simulador iOS 27.2"
---

# Las guías de Apple Pay y del correo del banco describen pasos que iOS 27 y Gmail ya no muestran así

Visto al grabar los videos de las guías, en el simulador iOS 27.2 con la app Atajos real.

1. **Apple Pay (web y tutorial de la app, pasos 1-4).** Dicen «entra en Automatización, toca +, elige Wallet… Crear
   nuevo atajo». En iOS 27 la automatización vive dentro de «Nuevo atajo»: se toca +, y en la hoja de abajo la pestaña
   «Automatización» y «Wallet» (como ya dice la pantalla de Avisos del banco). El paso 4 pide «Entrada de atajo y luego
   Cantidad»: en iOS 27 «Entrada de atajo» añade un bloque «Recibir… de Ningún lado» y no ofrece «Cantidad»; la variable
   que trae el disparador de Wallet es **«Transacción»**. Medido sin hacer un pago real: hay que comprobar en un iPhone
   qué variable llena de verdad importe y comercio antes de cambiar el texto.
2. **Tutoriales › «Registrar con Apple Pay, 4 pasos»**: la guía tiene 5.
3. **Correo del banco, paso 4 de la web**: dice que Gmail manda un código. El propio código de la app
   (`UITestHooks.bankEmailFakeGmailLink`) dice que desde 2025 Gmail manda un enlace sin código; la app sabe de los dos.

## Qué queda (28-dic-2026)

La web ya dice lo mismo que la guía de la app 2.4 (`2026-12-27-guias-web-al-dia-con-2-4`): el + y la pestaña
«Automatización» de iOS 27, y el enlace de Gmail en vez del código. **Sigue abierta la segunda mitad del punto 1**: en la
app y en la web, Apple Pay pide «Entrada de atajo» y luego «Cantidad» o «Comercio», y eso nadie lo ha visto en un iPhone
con iOS 27 (`.sinVerificar` en `IntegracionGuiaCatalogo`). Si la variable es otra, cambian la app, la web, el video y el PDF.

## Hecho cuando

Los pasos de la web, del tutorial de la app y de los PDF dicen lo que se ve en iOS 27 (y en iOS 26 si se mantiene), con
la variable comprobada en un iPhone, y los videos de Apple Pay y del correo se regraban si cambian los pasos.
