---
id: 2026-12-27-guias-web-al-dia-con-2-4
status: done
priority: medium
area: "web, integraciones"
created: 2026-12-27
updated: 2026-12-28
card: YAL-778
source: "encargo 2026-12-28-guias-web-al-dia-con-2-4 (Jürgen, t2581u y t2582u)"
---

# Las guías de la web, al día con la 2.4: videos, capturas y pasos

> **Nada de esto se ve hasta desplegar `Web/`, y tiene que salir junto con la 2.4, no antes** (lo despliega Dan). Con la
> 2.3.1, las páginas mandarían a «Integraciones», que esa versión no tiene. Es el mismo despliegue que espera el QR de
> `web-guias-renombrar-y-qr`.

## Qué cambia para quien usa Yala

- Las cuatro guías que la app también tiene van **pantalla a pantalla** con ella: Avisos de apps, 9 pasos (eran 6);
  Correos, 8 (eran 6); Apple Pay, 7 (eran 6); Conecta tu IA, 5. El paso 4 de la página es el «4 de 9» de Yala, y el QR
  abre ese mismo.
- La ruta es la de la 2.4: «Ajustes, Integraciones, …, Empezar». «Ya lo configuré» es «Listo, a probar».
- Correos ya no habla de un código: Gmail manda un enlace, y se toca «Confirmar en Gmail».
- La Bandeja y Dividir una boleta dicen los botones de hoy («Guardar los 2 listos», «Ver cuánto le toca a cada uno»).
- Los seis videos son de la 2.4, en claro y oscuro, y los seis PDF llevan una captura por paso (Avisos y Apple Pay iban
  solo con texto).
- Las páginas de «Correo del banco», «Tu IA» y «Solo gastos», y las respuestas de Ayuda, mandan al sitio de hoy, en
  español e inglés. El correo no «se apaga desde Ajustes»: se borra el filtro, como dice la app.

## Cómo se sostiene

- `GuiasWebEnlaceTests` compara los pasos de la página con el catálogo de la app: si la app suma, quita o reordena un
  paso, la prueba cae.
- Cómo regrabar: `docs/web-renovacion-2026-12/video-fuente/captura/README.md`, «Las guías, con la 2.4».

## Pendiente

1. Dan: desplegar `Web/` junto con la 2.4.
2. Sin comprobar en un iPhone, porque la app lo dice igual: los pasos «Cantidad» y «Comercio» de Apple Pay en Atajos de
   iOS 27 (`2026-12-05-guias-de-configuracion-desfasadas-con-ios-27-y-gmail`).
