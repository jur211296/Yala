/** Una imagen lista para subir a la IA: reducida en el navegador y en JPEG. Aparte de la hoja para usarla también con las páginas de un PDF. */

import { FOTO_LADO_MAX } from "./fotos";

/** La calidad JPEG de lo que sube. */
const FOTO_CALIDAD = 0.85;
/** El tope del Worker es de 4 MB decodificados: por encima de esto, se vuelve a comprimir más. */
const FOTO_MAX_DATAURL = 5_000_000;

/** Las medidas reducidas para que el lado mayor no pase de `max`. Nunca se amplía. */
export function medidasReducidas(ancho: number, alto: number, max = FOTO_LADO_MAX): { ancho: number; alto: number } {
  const mayor = Math.max(ancho, alto);
  if (mayor <= max || mayor <= 0) return { ancho, alto };
  const k = max / mayor;
  return { ancho: Math.max(1, Math.round(ancho * k)), alto: Math.max(1, Math.round(alto * k)) };
}

/** Lo pintado, en `data:image/jpeg;base64,…`. `null`: el navegador no pudo. */
export function jpegDe(lienzo: HTMLCanvasElement): string | null {
  let url = lienzo.toDataURL("image/jpeg", FOTO_CALIDAD);
  if (url.length > FOTO_MAX_DATAURL) url = lienzo.toDataURL("image/jpeg", 0.6);
  return url.startsWith("data:image/jpeg;base64,") ? url : null;
}

/** La foto elegida, reducida y en JPEG. `null`: el navegador no pudo abrirla. */
export async function fotoReducida(archivo: Blob, lado = FOTO_LADO_MAX): Promise<string | null> {
  let imagen: ImageBitmap;
  try {
    imagen = await createImageBitmap(archivo);
  } catch {
    return null;
  }
  const { ancho, alto } = medidasReducidas(imagen.width, imagen.height, lado);
  const lienzo = document.createElement("canvas");
  lienzo.width = ancho;
  lienzo.height = alto;
  const ctx = lienzo.getContext("2d");
  if (!ctx) return null;
  // Fondo blanco: un PNG con transparencia saldría negro en JPEG.
  ctx.fillStyle = "#fff";
  ctx.fillRect(0, 0, ancho, alto);
  ctx.drawImage(imagen, 0, 0, ancho, alto);
  imagen.close();
  return jpegDe(lienzo);
}
