/** Una página escaneada de un PDF, pintada en un lienzo del navegador para mandarla como foto a la IA (`lecturaConIA.ts`). */
import { hacenFalta, type ImagenPdf, type PaginaEscaneada } from "./estadoDeCuentaPdf";
import { aLienzo, type Foto } from "./lecturaConIA";

async function abrirImagen(im: ImagenPdf): Promise<CanvasImageSource | null> {
  try {
    if (im.jpeg) return await createImageBitmap(new Blob([im.jpeg as BlobPart], { type: "image/jpeg" }));
    if (im.puntos) return await createImageBitmap(new ImageData(im.puntos.rgba, im.puntos.ancho, im.puntos.alto));
  } catch {
    // Un JPEG que el navegador no sabe abrir: la página se da por no leída.
  }
  return null;
}

/** Pinta una página escaneada y la devuelve en JPEG, o `null` si no se puede enseñar entera: con un trozo en blanco parecería leída. */
export async function fotoDePagina(p: PaginaEscaneada): Promise<Foto> {
  const faltan = [...p.sinAbrir];
  if (hacenFalta(p, faltan)) return null;
  const { ancho, alto, matriz } = aLienzo(p);
  const lienzo = document.createElement("canvas");
  lienzo.width = ancho;
  lienzo.height = alto;
  const ctx = lienzo.getContext("2d");
  if (!ctx) return null;
  ctx.fillStyle = "#fff";
  ctx.fillRect(0, 0, ancho, alto);
  let pintadas = 0;
  for (const im of p.imagenes) {
    const imagen = await abrirImagen(im);
    if (!imagen) {
      faltan.push(im.matriz);
      if (hacenFalta(p, faltan)) return null;
      continue;
    }
    ctx.setTransform(...matriz);
    ctx.transform(...im.matriz);
    // El cuadro de una imagen del PDF va de abajo arriba, y el del lienzo, de arriba abajo.
    ctx.transform(1, 0, 0, -1, 0, 1);
    ctx.drawImage(imagen, 0, 0, 1, 1);
    pintadas++;
  }
  return pintadas > 0 ? lienzo.toDataURL("image/jpeg", 0.85) : null;
}
