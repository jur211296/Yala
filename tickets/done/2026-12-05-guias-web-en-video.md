---
id: 2026-12-05-guias-web-en-video
status: done
priority: medium
area: "web, guias"
created: 2026-12-05
updated: 2026-12-05
card: tablero-grabar-en-video-cuatro-guias-de-la-web-a-bz6x
source: "encargo guias-web-en-video (autorizado por Jürgen el 5-dic-2026)"
---

# Las guías de Apple Pay, aviso del banco, correo del banco y Conecta tu IA, en video

Las cuatro páginas de `/guias/` enseñaban una captura fija. Ahora traen su video de la app, en claro y en oscuro, con el
molde de Dividir una boleta y La Bandeja: un clip por paso de la página y la pastilla «n/total».

## Hecho

- Videos en `Web/public/guias/<guía>-es-{light,dark}.{mp4,webm}` y su póster; `guides.ts` ya no les pone `still`.
- Duración y peso (MP4): Apple Pay 47 s y 1,1 MB; Aviso del banco 42-45 s y 1 MB; Correo del banco 36 s y 0,84 MB;
  Conecta tu IA 45 s y 0,8 MB.
- Grabados en el simulador iPhone 17 Pro con el esquema **Yala en Debug** y las semillas `-uitest-*`: Yala Dev enseña
  la dirección de staging del conector y filas de desarrollo en Ajustes. El iPhone 14 estaba tomado por otra sesión.
- Lo que pasa en Atajos, Gmail o Claude se ve con la guía que trae la propia app. En el simulador no se puede comprobar
  que un pago o una notificación disparen una automatización, así que no se graba Atajos.
- Guiones: `docs/web-renovacion-2026-12/video-fuente/captura/guia-*.sh` y `lib-video-guias.sh`.
- Revisado en local: las cuatro páginas, claro y oscuro, escritorio (1440 px) y móvil (390 px).

## Fuera

- Los PDF no se regeneraron (no se pidió).
- El texto de los pasos no se tocó: el desfase con iOS 27 va en
  `tickets/backlog/2026-12-05-guias-de-configuracion-desfasadas-con-ios-27-y-gmail.md`.
