/**
 * Lo que se dice de «Gastos de diciembre»: su título, cuánto menos o más que en el anterior a la misma altura y cómo se llama cada tramo y
 * cada línea. La tarjeta del Panel y la de Estadísticas › Tendencias las pinta la misma pieza (`Curva`, en `estadisticas/Tendencias.tsx`).
 */
import { locale } from "../../i18n";
import { tPanel as tp } from "../../i18n/areas/panel";
import { tPreferencias } from "../../i18n/areas/preferencias";
import type { Periodo } from "../../../worker/lecturas/periodos";
import type { Agrupacion, Tendencias, Tramo } from "../../../worker/lecturas/tendencias";
import { money } from "../format";
import { mesEnFrase } from "../preferencias";
import { contraElAnterior, enCurso, esUnMes, type Flujo } from "./gasto";

const fecha = (dia: string) => new Date(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)));
const fmt = (o: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat(locale(), o);
const enMayuscula = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);

/** El título de la tarjeta: «Gastos de diciembre» o «Gastos del período». */
export function tituloDelGasto(p: Periodo, lim: { desde: string; hasta: string }): string {
  return esUnMes(p, lim) ? tPreferencias.gastosDe(mesEnFrase(fecha(lim.desde))) : tPreferencias.gastosDelPeriodo;
}

/** Cómo se llama cada línea: el mes, el año o sus días. */
function nombreDe(lim: { desde: string; hasta: string }, p: Periodo): string {
  if (esUnMes(p, lim)) return enMayuscula(fmt({ month: "long" }).format(fecha(lim.desde)));
  if (p.tipo === "anio" || p.tipo === "anio_pasado") return lim.desde.slice(0, 4);
  return fmt({ day: "numeric", month: "short" }).formatRange(fecha(lim.desde), fecha(lim.hasta));
}

/** El mismo mes de otro año se nombra con su año: «diciembre» contra «diciembre» no diría nada. */
const formaDelMes = (antes: { desde: string }, ahora: { desde: string }): Intl.DateTimeFormatOptions => ({ month: "long", ...(antes.desde.slice(5, 7) === ahora.desde.slice(5, 7) ? { year: "numeric" } : {}) });

function etiqueta(x: Tramo, a: Agrupacion): string {
  switch (a) {
    case "dia":
      return fmt({ weekday: "short", day: "numeric", month: "short" }).format(fecha(x.desde));
    case "semana":
      return fmt({ day: "numeric", month: "short" }).formatRange(fecha(x.desde), fecha(x.hasta));
    case "mes":
      return fmt({ month: "long", year: "numeric" }).format(fecha(x.desde));
    case "anio":
      return x.desde.slice(0, 4);
  }
}

function eje(x: Tramo, a: Agrupacion, p: Periodo): string {
  if (a === "dia") return p.tipo === "semana" || p.tipo === "7dias" ? fmt({ weekday: "short" }).format(fecha(x.desde)).replace(".", "") : String(Number(x.desde.slice(8, 10)));
  if (a === "mes") return fmt({ month: "short" }).format(fecha(x.desde)).replace(".", "");
  return a === "anio" ? x.desde.slice(0, 4) : fmt({ day: "numeric", month: "short" }).format(fecha(x.desde));
}

/** «S/ 214 menos que en noviembre a esta altura». `de`: de qué se habla, lo que salió o lo que entró. */
export function Comparacion({ d, periodo, entero, de = "gastos" }: { d: Tendencias; periodo: Periodo; entero: readonly number[] | null; de?: Flujo }) {
  const c = contraElAnterior(d, entero, de);
  if (!c || !d.anterior) return null;
  const tc = tp.contra;
  const mes = esUnMes(periodo, d.limites) ? mesEnFrase(fecha(d.anterior.desde), formaDelMes(d.anterior, d.limites)) : null;
  const corre = enCurso(periodo);
  const con = mes !== null ? (corre ? tc.enMesHoy(mes) : tc.enMes(mes)) : corre ? tc.antesHoy : tc.antes;
  const frase = c.tipo === "igual" ? tc.igual(con) : tc[c.tipo](money(c.importe, d.divisa), con);
  // Lo que va entre `**` lleva el importe: en negrita y tapado con los montos ocultos.
  return (
    <p className="gg-contra">
      {frase.split("**").map((s, i) => (i % 2 === 1 ? <b key={i} className="amt">{s}</b> : s))}
    </p>
  );
}

/** Los nombres de cada tramo, los del eje y cómo se llama cada línea. `n`: los tramos que se dibujan. */
export function tramosDe(d: Tendencias, entero: Tendencias | null, periodo: Periodo, n: number): { etiquetas: string[]; ejes: string[]; marcas?: readonly number[]; nombres: [string, string] } {
  const antes = entero ? entero.total.tramos : (d.total_anterior?.tramos ?? []);
  const tramos = Array.from({ length: n }, (_, i) => d.total.tramos[i] ?? antes[i]);
  const mes = esUnMes(periodo, d.limites);
  const limAntes = entero?.limites ?? d.anterior;
  return {
    etiquetas: tramos.map((x) => (x ? etiqueta(x, d.agrupacion) : "")),
    ejes: tramos.map((x) => (x ? eje(x, d.agrupacion, periodo) : "")),
    // Un mes marca los días 1, 7, 14, 21 y 28.
    marcas: mes && d.agrupacion === "dia" ? [0, 6, 13, 20, 27] : undefined,
    nombres: [nombreDe(d.limites, periodo), limAntes ? (mes ? enMayuscula(fmt(formaDelMes(limAntes, d.limites)).format(fecha(limAntes.desde))) : nombreDe(limAntes, periodo)) : ""],
  };
}
