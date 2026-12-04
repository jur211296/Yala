---
id: 2026-12-04-web-rediseno-preview
status: backlog
area: web
priority: medium
created: 2026-12-04
updated: 2026-12-04
source: encargo 2026-12-04-web-rediseno-con-preview (card tablero-redisenar-la-web-de-yala-con-tus-eleccio-ir3c)
---

# Rediseño de yala-app.pe con preview para comentarios

## Qué pasa

Jürgen eligió una alternativa por sección sobre las propuestas del 4-dic
([docs/web-renovacion-2026-12/README.md](../../docs/web-renovacion-2026-12/README.md)). Este ticket construye
esas elecciones en `Web/` y las deja en un preview navegable desde el celular. No sale a producción: el merge
y el deploy los decide Jürgen después de comentar.

## Las elecciones

| # | Sección | Elige | Nota |
|---|---|---|---|
| 1 | Hilo de la portada | A · Llega solo, comparte, entiende | |
| 2 | Hero | A · Se anota solo | Video estilo tutorial en vez de pantallazo |
| 3 | Funciones | C · Un día con Yala | Sin el tablero de cards; fuera «Entiende» |
| 4 | Yala IA y Tu IA | A · Dos puertas | |
| 5 | Compartido | A · Tres maneras | La boleta de B, rotativa dentro de A |
| 6 | Bandeja | A · Todo llega a un solo lugar | |
| 7 | Precios | A · Las ocho puertas | Sin cambios de precio ni de Pro |
| 8 | Privacidad | A · Tú eliges dónde viven | Vuelve «Lo que no hacemos» |
| 9 | Ayuda | A · Por temas | Con el arreglo del tema claro |
| 10 | Navegación y pie | A · Las palabras de la app | |
| 11 | Invitación | A · Qué te espera, con QR | Sin importes reales |
| 12 | Páginas por función | A · Once páginas con imagen | |
| 13 | Yala web y cierre | A · Franja y cierre | Sin fecha. La nota firmada se quitó el 4-dic (Jürgen descartó dos redacciones) |

## Decisiones del Paso 0

Están en el encargo (`encargos/lanzados/2026-12-04-web-rediseno-con-preview.md`, sección «Paso 0»). Las que
cambian el alcance:

- Idiomas: español e inglés en el preview, con interruptor a seis. Los que salen conservan sus páginas legales.
- Textos nuevos en `Web/src/content/`; `translations.ts` no se edita (lo cambia el PR de legales).
- `Web/vercel.json` queda fuera del `toca`: sus redirecciones por idioma del navegador son un pendiente.
- La app se graba sin tocar `Yala/` ni `YalaUITests/`.
- «Lo que NO hacemos» vuelve dentro de Privacidad con el texto de la sección 12 de la política.

## Dónde queda cada cosa

- Dirección de diseño: `docs/web-renovacion-2026-12/direccion-de-diseno.md`
- Idiomas: `docs/web-renovacion-2026-12/idiomas.md`
- Tutoriales y guías: `docs/web-renovacion-2026-12/tutoriales.md`
- Fuente de video: `docs/web-renovacion-2026-12/video-fuente/`
- Guías de muestra: `Web/public/guias/`

## Dónde verlo

- Preview (no es producción, lleva `noindex`): <https://yala-rediseno-preview.vercel.app/?_vercel_share=OOICuSG16omtsSTblhUmFSShBRyxrUEU>.
  Es un deploy de preview de Vercel con una dirección fija y un enlace compartible; cada tanda de cambios se sube ahí
  (`vercel build` + `vercel deploy --prebuilt` + `vercel alias set`, nunca `--prod`).
- Artifact con cada sección, su captura y un lugar para el veredicto: <https://claude.ai/artifact/Q1xfEyVYRUm6FGzeDcXuwX>.
- Rama: `encargo/2026-12-04-web-rediseno-con-preview`. Sin PR hasta el visto bueno de Jürgen.

## Estado (4-dic)

Primera entrega hecha: las 13 secciones, 19 piezas de la app real en cuatro versiones, dos guías completas y una
con pasos y PDF. Verificado en el preview real a 360, 390, 430 y 1280 px, en claro y oscuro: sin desborde lateral,
sin imágenes rotas y con el tema respetado. Lighthouse en local: rendimiento 99, accesibilidad 95 antes del último
arreglo.

## Pendiente de Jürgen

Comentarios sobre el preview. El merge a `2.3.1`, el paso a `1.0` y el deploy son suyos.
