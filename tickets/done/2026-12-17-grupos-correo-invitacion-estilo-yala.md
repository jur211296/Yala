---
id: 2026-12-17-grupos-correo-invitacion-estilo-yala
status: done
priority: medium
area: groups
created: 2026-12-17
updated: 2026-12-18
card: YAL-562
source: encargo 2026-12-18-grupos-correo-invitacion-estilo-yala (pedido de Jürgen del 17-dic, «más estilo Yala, con el logo y todo»)
---
# Grupos: correo de invitación con el estilo de Yala

El correo con el que alguien invita a otra persona a un grupo ya no dice «Yala» en texto morado: lleva el logo de
Yala, una franja con el cian y el rosa del logotipo, la inicial del grupo en una insignia como la de la app y el
botón índigo de la app. Tiene modo oscuro (el logo pasa a blanco) y, si el cliente bloquea las imágenes, el logo queda
como «Yala» en la letra y el color de la marca. Los textos de los 16 idiomas son los de siempre.

Vista previa para Jürgen (antes y después; español, inglés y japonés en claro y oscuro; imágenes bloqueadas):
https://claude.ai/artifact/T4yuQ127NYGcHkCpQSrfEZ

## Qué se hizo

- `gateway/src/groups/invitarPorCorreo/plantilla.ts`: el HTML sale de `componerHtml`. Tablas y estilos en línea,
  520 px, letra del sistema (con japonesa y china), logo PNG de `yala-app.pe` a 240×80 sin enlace, modo oscuro por
  `prefers-color-scheme` y `[data-ogsc]`, botón con celda de fondo y `v:roundrect` para Outlook de escritorio, y texto de
  vista previa con el cuerpo que ya existía. Asunto, texto plano, `nombreSeguro` y escapado no cambian.
- `gateway/test/groups.invitarPorCorreo.plantilla.test.ts` (nuevo): logo PNG con alt y medidas, sin SVG ni base64, un
  solo destino clicable y el logo fuera de cualquier enlace, bloque de modo oscuro, botón de Outlook, preheader en los
  16 idiomas, título y botón por idioma, texto plano completo y nombres raros escapados.
- Gateway: `npm test` 1356 en verde, `tsc` limpio.

## Referencias de Mobbin

- [Artsy, correo en Apple Mail](https://mobbin.com/screens/595d948c-51f6-4374-9ac5-b74ac9961bad): logo centrado con aire y título grande centrado.
- [Up, «You're invited to join»](https://mobbin.com/screens/d70d50da-bfe2-4132-84a8-17d26c6da33d): un toque de brillo en una invitación; aquí, la estrella del logo y la franja.
- [Grain, invitar al equipo](https://mobbin.com/screens/26574049-06c7-48f0-a8bb-82d076197593): logo pequeño, una frase y una sola acción.

## Capturas

`~/Claude/entregas/2026-12-18-grupos-correo-invitacion-estilo-yala/evidencia/` en la Max: `antes.png`, `despues.png`,
`despues-2-oscuro.png`, `despues-3-sin-imagenes.png` (Chrome sin cuenta, 600 px).

## Decidido sin consultar

- Logo publicado sin recorte nuevo: el logotipo está centrado en su PNG de 1200×400, así que el margen hace de aire.
- Franja de color cian → índigo → rosa arriba de la tarjeta, con índigo liso de respaldo para Outlook.
- Insignia con la inicial del grupo (no añade textos que traducir).
- Preheader con el `cuerpo` existente: ningún texto nuevo en los 16 idiomas.
- Capturas fuera del repo (en la carpeta de entregas), no en `capturas/` del árbol: el `toca:` no incluía esa ruta.

## Queda fuera

- Encender el envío, el proveedor y el despliegue: los hace Dan.
- Gmail no lee el modo oscuro por CSS: muestra la versión clara (o la invierte) y el logo índigo se sigue leyendo.
- Los emoji con unión (👨‍👩‍👧) ya los separaba `nombreSeguro`; la insignia muestra su primera figura.
