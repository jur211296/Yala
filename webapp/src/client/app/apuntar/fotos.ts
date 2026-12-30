/**
 * Las reglas de leer varias fotos y páginas en una tanda (NUEVO-42 y NUEVO-51), sin JSX para probarlas: cuántas caben, qué pasa cuando
 * una falla y qué se vuelve a leer.
 */
import { tNuevo } from "../../i18n/areas/nuevo-registro";
import { estadoDeCaptura, type EstadoCaptura } from "../api";

type Archivo = { type: string; name: string };

/** Fotos y páginas por tanda, como en la app (`PDFPageImport.maxPagesPerBatch`). */
export const FOTOS_MAX = 10;

/** Lado mayor de la foto que sube (el `maxEdge` de `photo.read`). */
export const FOTO_LADO_MAX = 1536;

/** Un PDF se reconoce por su tipo o, si el sistema no lo dice, por el nombre. */
export const esPdf = (a: Archivo): boolean => a.type === "application/pdf" || (!a.type && /\.pdf$/i.test(a.name));

/** A cuánto se pinta una página para que se lea la letra chica sin pasar del lado mayor de una foto. */
export function escalaDePagina(ancho: number, alto: number, lado = FOTO_LADO_MAX): number {
  const mayor = Math.max(ancho, alto);
  return Number.isFinite(mayor) && mayor > 0 ? lado / mayor : 1;
}

export interface Foto {
  clave: number;
  /** Lo que sube, ya reducido. */
  url: string;
  /** «Foto 2», «Página 3 de estado.pdf». */
  nombre: string;
  /** `no`: no se pudo leer. `fuera`: se acabó el cupo antes de llegar a ella. Las dos se pueden reintentar. */
  estado: "lista" | "leyendo" | "leida" | "no" | "fuera";
}

/** Un HEIC (la foto del iPhone), que Chrome y Firefox no abren. */
export const esHeic = (a: Archivo): boolean => /^image\/hei[cf]/i.test(a.type) || /\.hei[cf]$/i.test(a.name);

export const porLeer = (fotos: readonly Foto[]): Foto[] => fotos.filter((f) => f.estado !== "leida");

/** Con estos se acabó el cupo o falta el plan: las que siguen fallarían igual, así que no se piden. */
const FRENAN: readonly EstadoCaptura[] = ["pro", "prueba", "dia", "rafaga", "permiso"];

export interface Tanda<R> {
  leidas: { foto: Foto; r: R }[];
  /** Por qué falló, si algo falló: el que frenó la tanda o el último. */
  fallo: { estado: EstadoCaptura; err: unknown } | null;
}

/** Lee de una en una (el cupo es por ráfaga) las que faltan. Una que falla no frena a las demás, salvo que se acabe el cupo. */
export async function leerTanda<R>(fotos: readonly Foto[], leer: (f: Foto) => Promise<R>, marcar: (clave: number, estado: Foto["estado"]) => void): Promise<Tanda<R>> {
  const leidas: Tanda<R>["leidas"] = [];
  let fallo: Tanda<R>["fallo"] = null;
  const cola = porLeer(fotos);
  for (const [i, foto] of cola.entries()) {
    marcar(foto.clave, "leyendo");
    try {
      leidas.push({ foto, r: await leer(foto) });
      marcar(foto.clave, "leida");
    } catch (err) {
      const estado = estadoDeCaptura(err);
      fallo = { estado, err };
      if (FRENAN.includes(estado)) {
        for (const f of cola.slice(i)) marcar(f.clave, "fuera");
        break;
      }
      marcar(foto.clave, "no");
    }
  }
  return { leidas, fallo };
}

/** Lo que se dice de las que faltan, o `null` si se leyeron todas. */
export function avisoDeFaltantes(fotos: readonly Foto[], fallo: EstadoCaptura | null, deEstado: (e: EstadoCaptura) => string): string | null {
  const no = fotos.filter((f) => f.estado === "no").length;
  const fuera = fotos.filter((f) => f.estado === "fuera").length;
  const partes = [
    no === 0 ? null : no === 1 ? tNuevo.fallaUna : tNuevo.fallanVarias(no),
    fuera === 0 || !fallo ? null : fallo === "dia" ? (fuera === 1 ? tNuevo.fotoFueraDia : tNuevo.fotosFueraDia(fuera)) : fallo === "prueba" ? tNuevo.fotosFueraPrueba(fuera) : deEstado(fallo),
  ].filter((x) => x !== null);
  return partes.length > 0 ? partes.map((x) => (/[.!?。؟]$/.test(x) ? x : `${x}.`)).join(" ") : null;
}
