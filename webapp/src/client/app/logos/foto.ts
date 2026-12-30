/** La foto que se sube como logo: el centro, en un cuadrado de 256 px y en JPEG, como la guarda la app (`PagoLogoPropioFoto`). */
const LADO = 256;
/** El tope del bucket son 100 KB; en base64, un tercio más. */
const MAX_BASE64 = 130_000;

/** Lo que se recorta de una imagen de `ancho`×`alto`: el cuadrado del centro. */
export function cuadradoDelCentro(ancho: number, alto: number): { x: number; y: number; lado: number } {
  const lado = Math.min(ancho, alto);
  return { x: Math.floor((ancho - lado) / 2), y: Math.floor((alto - lado) / 2), lado };
}

/** El JPEG en base64, sin la cabecera `data:`. `null`: el navegador no pudo abrirla. */
export async function fotoDeLogo(archivo: Blob): Promise<string | null> {
  const imagen = await createImageBitmap(archivo).catch(() => null);
  if (!imagen) return null;
  const { x, y, lado } = cuadradoDelCentro(imagen.width, imagen.height);
  const lienzo = document.createElement("canvas");
  lienzo.width = lienzo.height = LADO;
  const ctx = lienzo.getContext("2d");
  if (!ctx || lado < 1) return null;
  // Fondo blanco: un PNG con transparencia saldría negro en JPEG.
  ctx.fillStyle = "#fff";
  ctx.fillRect(0, 0, LADO, LADO);
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(imagen, x, y, lado, lado, 0, 0, LADO, LADO);
  imagen.close();
  for (const calidad of [0.85, 0.7, 0.5]) {
    const [cabecera, datos] = lienzo.toDataURL("image/jpeg", calidad).split(",");
    if (cabecera !== "data:image/jpeg;base64" || !datos) return null;
    if (datos.length <= MAX_BASE64) return datos;
  }
  return null;
}
