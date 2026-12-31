/**
 * Leer con IA las fotos o las páginas escaneadas de un estado de cuenta (YAL-868, CTA-09), como `EstadoDeCuentaLector` en el iPhone:
 * hasta 10 por vez, tres a la vez, cada una con su resultado, y volver a leer solo las que fallaron. Un PDF con texto no pasa por
 * aquí: se lee en el navegador (`estadoDeCuentaPdf.ts`).
 */
import type { CuotaTabla, MovimientoLeido } from "./conciliadorCuotas";
import { importeDelMes } from "./conciliadorCuotas";
import type { PaginaEscaneada } from "./estadoDeCuentaPdf";

/** Las fotos o páginas que se leen en una vez (`PDFPageImport.maxPagesPerBatch`). */
export const PAGINAS_CON_IA = 10;
const A_LA_VEZ = 3;

export interface LecturaDePagina {
  movimientos: MovimientoLeido[];
  cuotas: CuotaTabla[];
}
/** `null`: el navegador no pudo abrir esa imagen. */
export type Foto = string | null;
export type Pagina<E> = { ok: true; lectura: LecturaDePagina } | { ok: false; error: E | null };

/**
 * Lee cada foto y devuelve su página, en orden. Las de `antes` que ya se leyeron no se vuelven a pedir: cada una gasta un uso. Si un
 * fallo le pasaría igual a las demás (`corta`: sin permiso, sin plan, sin cupo, sin conexión), las que faltan no se piden.
 */
export async function leerFotos<E>(o: {
  fotos: readonly Foto[];
  antes?: readonly (Pagina<E> | undefined)[];
  leer: (imagen: string) => Promise<LecturaDePagina>;
  error: (err: unknown) => E;
  corta: (e: E) => boolean;
  alAvanzar?: (pagina: number) => void;
}): Promise<Pagina<E>[]> {
  const out: (Pagina<E> | undefined)[] = o.fotos.map((_, i) => (o.antes?.[i]?.ok ? o.antes[i] : undefined));
  const cola = o.fotos.map((_, i) => i).filter((i) => !out[i]);
  let cortado: E | null = null;
  let hechas = 0;
  const pedidas = [...cola];
  if (pedidas.length > 0) o.alAvanzar?.(pedidas[0]! + 1);
  const obrero = async () => {
    for (let i = cola.shift(); i !== undefined; i = cola.shift()) {
      const foto = o.fotos[i];
      if (cortado !== null) out[i] = { ok: false, error: cortado };
      else if (!foto) out[i] = { ok: false, error: null };
      else {
        try {
          out[i] = { ok: true, lectura: await o.leer(foto) };
        } catch (err) {
          const e = o.error(err);
          out[i] = { ok: false, error: e };
          if (o.corta(e)) cortado = e;
        }
      }
      hechas++;
      if (hechas < pedidas.length) o.alAvanzar?.(pedidas[hechas]! + 1);
    }
  };
  await Promise.all(Array.from({ length: A_LA_VEZ }, obrero));
  return out as Pagina<E>[];
}

/**
 * Todo lo leído, junto. Las páginas de detalle no siempre repiten la moneda: si el documento escribe una sola, vale para lo que no la
 * dice (`PDFPageImport.inheritingDocumentCurrency`).
 */
export function juntarPaginas(paginas: readonly Pagina<unknown>[]): LecturaDePagina {
  const leidas = paginas.flatMap((p) => (p.ok ? [p.lectura] : []));
  const movimientos = leidas.flatMap((l) => l.movimientos);
  const cuotas = leidas.flatMap((l) => l.cuotas).filter((c) => importeDelMes(c) !== null);
  const monedas = [...new Set([...movimientos, ...cuotas].map((x) => x.moneda).filter((m): m is string => !!m))];
  const suya = monedas.length === 1 ? monedas[0]! : null;
  return { movimientos: movimientos.map((m) => ({ ...m, moneda: m.moneda ?? suya })), cuotas: cuotas.map((c) => ({ ...c, moneda: c.moneda ?? suya })) };
}

// ─── Una página escaneada, como foto ───────────────────────────────────────────────────────────────────────────

/** El lado mayor que aprovecha el modelo (`photo.read`) y la calidad del JPEG, como la foto de «Apuntar con IA». */
const LADO_MAX = 1536;

/** De los puntos de la página (con la `y` hacia arriba) a los del lienzo, con el giro con el que se enseña. */
export function aLienzo(p: Pick<PaginaEscaneada, "caja" | "giro">, lado = LADO_MAX): { ancho: number; alto: number; matriz: [number, number, number, number, number, number] } {
  const [x0, y0, x1, y1] = [Math.min(p.caja[0], p.caja[2]), Math.min(p.caja[1], p.caja[3]), Math.max(p.caja[0], p.caja[2]), Math.max(p.caja[1], p.caja[3])];
  const [w, h] = [x1 - x0, y1 - y0];
  const k = lado / Math.max(w, h);
  const [ancho, alto] = (p.giro % 180 === 0 ? [w * k, h * k] : [h * k, w * k]).map((v) => Math.max(1, Math.round(v))) as [number, number];
  if (p.giro === 90) return { ancho, alto, matriz: [0, k, k, 0, -y0 * k, -x0 * k] };
  if (p.giro === 180) return { ancho, alto, matriz: [-k, 0, 0, k, x1 * k, -y0 * k] };
  if (p.giro === 270) return { ancho, alto, matriz: [0, -k, -k, 0, y1 * k, x1 * k] };
  return { ancho, alto, matriz: [k, 0, 0, -k, -x0 * k, y1 * k] };
}
