/**
 * La primera cuota de una compra, con lo que hay escrito en su hoja: qué día cae, si hay que preguntar de qué corte sale y cómo se
 * explica. Las reglas, en `worker/lecturas/cuotasCalculo.ts`. Sin JSX, para probarlo sin navegador.
 */
import { tCuotasCompras as tc } from "../i18n/areas/cuotas-compras";
import { corteYaCerro, primeraCuota, type BaseDeLaPrimeraCuota, type DiasTarjeta, type FraseDeLaPrimera } from "../../worker/lecturas/cuotasCalculo";
import type { BorradorCuotas } from "./api";

export type ValorCuotas = Pick<BorradorCuotas, "cuotas" | "conIntereses" | "tea" | "gracia" | "desde" | "cuotaBanco" | "exacta" | "base">;

/** De qué compra son las cuotas. */
export interface CompraDeCuotas {
  fecha: string;
  dias: DiasTarjeta;
  hoy: string;
  /** Ya es un registro: la primera cuota también cuenta desde hoy, y se pregunta si ya iba en cuotas en el banco. */
  yaExiste: boolean;
  /** Las cuotas que ya tiene, con la base y los meses de gracia que salen de ellas. */
  guardada?: { primerPago: string; base: BaseDeLaPrimeraCuota; gracia: number } | null;
  /** El id de la tarjeta, para ir a ponerle sus fechas. Sin él, aún no se sabe si las tiene: no se dice nada de ellas. */
  tarjeta?: string;
}

/** La TEA guardada (fracción) como se escribe en el campo (%), sin ceros de más. */
export const teaComoTexto = (tea: number) => (tea > 0 ? String(Math.round(tea * 1e6) / 1e4) : "");
/** El campo de la TEA con una que ya se sabe: se enseña redondeada y se guarda entera. */
export const conTea = (tea: number): Pick<ValorCuotas, "tea" | "exacta"> => (tea > 0 ? { tea: teaComoTexto(tea), exacta: { texto: teaComoTexto(tea), tea } } : { tea: "" });

/** Si pasarla hoy cambia la primera cuota: solo entonces se pregunta. */
export const preguntaLaBase = (c: CompraDeCuotas): boolean => c.yaExiste && corteYaCerro(c.fecha, c.hoy, c.dias);
/** Desde dónde se cuenta la primera cuota: lo elegido, lo que ya tenía o, al pasar a cuotas, «Ya iba en cuotas» como en la app. */
export const baseElegida = (c: CompraDeCuotas, b: Pick<ValorCuotas, "base">): BaseDeLaPrimeraCuota => (preguntaLaBase(c) ? (b.base ?? c.guardada?.base ?? "ya_iba") : (c.guardada?.base ?? "la_paso_ahora"));

/** El día de la primera cuota. Sin mover ni la base ni la gracia de lo guardado, se queda donde estaba. */
export function diaDeLaPrimera(c: CompraDeCuotas, base: BaseDeLaPrimeraCuota, gracia: number): string {
  if (c.guardada && c.guardada.base === base && c.guardada.gracia === gracia) return c.guardada.primerPago;
  return primeraCuota(c.fecha, c.dias, gracia, c.yaExiste ? { hoy: c.hoy, base } : undefined);
}

/** Por qué cae ese día (`Cuotas24Text.frase`). `corto`: «5 feb». */
export function textoDeLaPrimera(f: FraseDeLaPrimera, corto: (dia: string) => string): string {
  // En algunos idiomas el mes abreviado ya acaba en punto: la frase no lleva dos.
  return frase(f, corto).replaceAll("..", ".");
}

function frase(f: FraseDeLaPrimera, diaCorto: (dia: string) => string): string {
  const conGracia = (g: number, pago: string) => (g === 1 ? tc.gracia1(diaCorto(pago)) : tc.gracia(g, diaCorto(pago)));
  switch (f.tipo) {
    case "corte":
      return f.gracia === 0 ? tc.corte(diaCorto(f.corte), diaCorto(f.pago)) : f.gracia === 1 ? tc.corteGracia1(diaCorto(f.corte), diaCorto(f.pago)) : tc.corteGracia(diaCorto(f.corte), f.gracia, diaCorto(f.pago));
    case "corte_cerrado":
      return tc.corteCerrado(diaCorto(f.compra), diaCorto(f.corteDeLaCompra), diaCorto(f.corte), diaCorto(f.pago));
    case "ya_corre":
      return f.corte ? tc.yaCorre(diaCorto(f.corte), diaCorto(f.pago)) : tc.yaCorreSinCorte(diaCorto(f.pago));
    case "solo_pago":
      if (f.gracia === 0) return f.desdeHoy ? tc.soloPagoHoy(diaCorto(f.pago)) : tc.soloPago(diaCorto(f.pago));
      return `${f.desdeHoy ? tc.sinCorteHoy : tc.sinCorte} ${conGracia(f.gracia, f.pago)}`;
    case "sin_fechas": {
      const cuenta = f.desdeHoy ? tc.sinFechasHoy(diaCorto(f.cuenta)) : tc.sinFechas(diaCorto(f.cuenta));
      return f.gracia > 0 ? `${cuenta} ${conGracia(f.gracia, f.pago)}` : cuenta;
    }
  }
}
