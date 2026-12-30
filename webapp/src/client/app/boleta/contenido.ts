/**
 * Lo que se enseña del reparto de una boleta, persona por persona (paridad, NUEVO-55): el detalle desplegable de la hoja, la
 * imagen y el texto para compartir. Port de `DividirBoletaImageBuilder` de la app. Puro: las cifras salen de
 * `desgloseDeBoleta`, así que los renglones de cada quien suman exactamente su parte.
 *
 * La imagen y el texto van a otras personas: hablan en tercera persona y con nombres, nunca «Yo» ni «Me deben».
 */
import { centimos, desgloseDeBoleta, esExtra, pesoEnDivision, type Entre, type LineaDeBoleta } from "../../../worker/groupsWrite";
import type { TextosBoleta } from "../../i18n/areas/grupos";

/** Una persona en la boleta. `nombre`, como va a la imagen; `tono`, el color de su inicial. */
export interface PersonaVista {
  clave: string;
  nombre: string;
  tono: number;
}

export interface Renglon {
  texto: string;
  importe: string;
}

export interface ContenidoDeBoleta {
  titulo: string;
  fecha: string;
  /** «A Jürgen le deben» o, con una sola deuda, «Caro le debe a Jürgen». */
  titular: string;
  titularImporte: string;
  /** «Pagó Jürgen · total S/ 110.00». */
  pie: string;
  /** Quien pagó, primero; después quien le debe. Sin los que no deben nada. */
  personas: { nombre: string; tono: number; pago: boolean; importe: string; renglones: Renglon[] }[];
}

/** «500 ml» y «1 L» son medidas, no cantidades. */
const MEDIDAS = new Set(["ml", "l", "lt", "lts", "litro", "litros", "cl", "cc", "g", "gr", "grs", "gramos", "kg", "oz"]);

/** El nombre sin la cantidad que la IA deja dentro: «12 Pollo» y «Pollo ×12» → «Pollo». */
export function sinCantidad(descripcion: string): string {
  const s = descripcion.trim();
  const delante = /^\d{1,3}(?:\s*[xX]\s+|\s*×\s*|\s+)(\p{L}.*)$/u.exec(s);
  if (delante && !MEDIDAS.has(delante[1]!.split(/[\s.]/)[0]!.toLowerCase())) return delante[1]!;
  return /^(.*\p{L}.*?)(?:\s+[xX]\s*|\s*×\s*)\d{1,3}$/u.exec(s)?.[1] ?? s;
}

/** Centésimas de punto → «33,33 %» en el idioma de la página. */
const porcentaje = (unidades: number, idioma: string) => new Intl.NumberFormat(idioma, { style: "percent", maximumFractionDigits: 2 }).format(unidades / 10_000);

interface Partida {
  lineas: readonly LineaDeBoleta[];
  /** En el orden del reparto. */
  claves: readonly string[];
  entre: Entre;
  dinero: (centimos: number) => string;
  /** El nombre de un extra sin descripción. */
  nombreDeTipo: (tipo: LineaDeBoleta["tipo"]) => string;
  idioma: string;
  tb: TextosBoleta;
}

/** Los renglones de cada persona: qué le toca y de qué manera («Pizza · 3/4 de S/ 60.00»). */
export function renglonesDeBoleta({ lineas, claves, entre, dinero, nombreDeTipo, idioma, tb }: Partida): Map<string, Renglon[]> {
  const { porPersona, quienes } = desgloseDeBoleta(lineas, claves, entre);
  const comoVa = (l: LineaDeBoleta, pagan: readonly string[], persona: string): string => {
    if (esExtra(l.tipo)) return l.reparto === "proporcional" ? tb.enProporcion : pagan.length > 1 ? tb.igualEntre(pagan.length) : tb.entero;
    const total = dinero(centimos(l.importe));
    const pesos = l.division && l.personas.length ? pagan.map((p) => pesoEnDivision(l.division!, p)) : [];
    const suma = pesos.reduce((s, p) => s + p, 0);
    if (suma > 0) {
      const suyo = pesoEnDivision(l.division!, persona);
      if (suyo === suma) return tb.entero;
      if (l.division!.modo === "monto") return tb.montoFijoDe(total);
      return tb.parteDe(l.division!.modo === "porciones" ? `${suyo}/${suma}` : porcentaje((suyo * 10_000) / suma, idioma), total);
    }
    return pagan.length > 1 ? tb.parteDe(`1/${pagan.length}`, total) : tb.entero;
  };
  return new Map(
    claves.map((p) => [
      p,
      (porPersona.get(p) ?? []).map((x) => {
        const l = lineas[x.linea]!;
        const nombre = sinCantidad(l.descripcion) || nombreDeTipo(l.tipo) || tb.boleta;
        return { texto: `${nombre} · ${comoVa(l, quienes[x.linea]!, p)}`, importe: x.centimos < 0 ? `−${dinero(-x.centimos)}` : dinero(x.centimos) };
      }),
    ]),
  );
}

export function contenidoDeBoleta(
  partida: Partida,
  o: { personas: readonly PersonaVista[]; parteDe: (clave: string) => number; pagadoPor: string; titulo: string; fecha: string },
): ContenidoDeBoleta | null {
  const { tb, dinero } = partida;
  const quienPago = o.personas.find((p) => p.clave === o.pagadoPor);
  if (!quienPago) return null;
  const deudas = o.personas.filter((p) => p !== quienPago && o.parteDe(p.clave) > 0);
  const total = o.personas.reduce((s, p) => s + o.parteDe(p.clave), 0);
  if (total <= 0) return null;
  const renglones = renglonesDeBoleta(partida);
  const fila = (p: PersonaVista, pago: boolean) => ({ nombre: p.nombre, tono: p.tono, pago, importe: dinero(o.parteDe(p.clave)), renglones: renglones.get(p.clave) ?? [] });
  return {
    titulo: o.titulo,
    fecha: o.fecha,
    titular: deudas.length === 1 ? tb.debeA(deudas[0]!.nombre, quienPago.nombre) : tb.aLeDeben(quienPago.nombre),
    titularImporte: dinero(total - o.parteDe(quienPago.clave)),
    pie: tb.pagoTotal(quienPago.nombre, dinero(total)),
    personas: [...(o.parteDe(quienPago.clave) > 0 ? [fila(quienPago, true)] : []), ...deudas.map((p) => fila(p, false))],
  };
}

/** Lo mismo que la imagen, para pegarlo en un chat. */
export function textoDeBoleta(c: ContenidoDeBoleta, conDetalle: boolean, tb: TextosBoleta): string {
  return [
    c.titulo,
    c.fecha,
    "",
    `${c.titular}: ${c.titularImporte}`,
    c.pie,
    "",
    ...c.personas.flatMap((p) => [
      `${p.nombre}${p.pago ? ` (${tb.pagoSuParte})` : ""}: ${p.importe}`,
      ...(conDetalle ? p.renglones.map((r) => `  - ${r.texto}: ${r.importe}`) : []),
    ]),
    "",
    tb.hechoCon,
  ].join("\n");
}
