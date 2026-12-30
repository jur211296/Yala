/**
 * Las páginas de un PDF como fotos, en el navegador (NUEVO-42), el port de `PDFPageImport` de la app. El PDF y su contraseña no salen
 * de aquí: a la IA van las páginas ya convertidas en imagen, y cada una gasta una foto del cupo.
 *
 * `pdfjs-dist` pesa, así que solo se baja al elegir un PDF.
 */
import { escalaDePagina } from "./fotos";
import { jpegDe } from "./imagen";

declare const __ARCHIVOS_DE_PDF__: string;

export type PdfAbierto =
  /** Las páginas que caben, en orden, y cuántas tiene el documento. */
  | { que: "paginas"; paginas: string[]; total: number }
  | { que: "clave" }
  | { que: "claveMala" }
  /** No es un PDF, está dañado o no tiene páginas. */
  | { que: "malo" };

/** Abre el PDF y pinta sus primeras `hueco` páginas. */
export async function abrirPdf(archivo: Blob, clave: string | null, hueco: number): Promise<PdfAbierto> {
  const pdfjs = await import("pdfjs-dist/legacy/build/pdf.min.mjs");
  const base = new URL(__ARCHIVOS_DE_PDF__, window.location.origin).href;
  pdfjs.GlobalWorkerOptions.workerSrc = `${base}lector.js`;
  const tarea = pdfjs.getDocument({
    data: new Uint8Array(await archivo.arrayBuffer()),
    ...(clave ? { password: clave } : {}),
    cMapUrl: `${base}cmaps/`,
    standardFontDataUrl: `${base}standard_fonts/`,
    wasmUrl: `${base}wasm/`,
    useWasm: false,
  });
  try {
    const doc = await tarea.promise;
    const paginas: string[] = [];
    for (let n = 1; n <= Math.min(doc.numPages, hueco); n++) {
      const pagina = await doc.getPage(n);
      const { width, height } = pagina.getViewport({ scale: 1 });
      const viewport = pagina.getViewport({ scale: escalaDePagina(width, height) });
      const lienzo = document.createElement("canvas");
      lienzo.width = Math.floor(viewport.width);
      lienzo.height = Math.floor(viewport.height);
      await pagina.render({ canvas: lienzo, viewport, background: "#fff" }).promise;
      const url = jpegDe(lienzo);
      if (url) paginas.push(url);
    }
    return paginas.length > 0 ? { que: "paginas", paginas, total: doc.numPages } : { que: "malo" };
  } catch (err) {
    const { name, code } = err as { name?: string; code?: number };
    if (name === "PasswordException") return { que: code === pdfjs.PasswordResponses.INCORRECT_PASSWORD ? "claveMala" : "clave" };
    return { que: "malo" };
  } finally {
    void tarea.destroy();
  }
}
