/** Qué oferta de Yala Pro se enseña hoy, con las reglas de la app (`ProCampaign`): dentro de sus días y con el título en tu idioma. */
import type { OfertaPro } from "../../../worker/lecturas/plan";

/** La primera cuyo primer y último día abarcan `hoy` (los dos incluidos, en el calendario de la persona). */
export function ofertaDeHoy(ofertas: readonly OfertaPro[], hoy: string): OfertaPro | null {
  return ofertas.find((o) => o.desde <= hoy && hoy <= o.hasta) ?? null;
}

/** Exacto, luego recortando por detrás (`es-AR` → `es`) y al final inglés. */
export function tituloDeOferta(o: OfertaPro, idioma: string): string {
  const partes = idioma.split("-");
  while (partes.length > 0) {
    const t = o.titulo[partes.join("-")];
    if (t) return t;
    partes.pop();
  }
  return o.titulo.en ?? o.titulo.es ?? "";
}
