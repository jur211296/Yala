/** Lo que comparten las piezas del Flujo de caja: los nombres de los meses, los importes dentro de una frase y el círculo. */
import { Fragment, useEffect, useRef, type ReactNode } from "react";
import { locale, localeNumeros } from "../../i18n";
import { conTexto } from "../../i18n/areas/flujo-linea";
import type { Importe } from "../../../worker/lecturas/flujo";
import { money, moneyParts } from "../format";
import { colorSeguro, iconoLucide } from "../simbolos";

const enMinuscula = (s: string) => (enEspanol() ? s.toLocaleLowerCase(locale()) : s);
const fecha = (dia: string) => new Date(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10) || 1));
export const conMayuscula = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);
export const enEspanol = () => locale().startsWith("es");

/** «mayo», o «mayo de 2027» si se pide el año. En español, siempre en minúscula: `Intl` escribe «Mayo» en es-PE. */
export function nombreMes(mes: string, conAnio = false): string {
  return enMinuscula(new Intl.DateTimeFormat(locale(), { month: "long", ...(conAnio ? { year: "numeric" } : {}) }).format(fecha(mes)));
}
/** El mes, con su año si no es el de hoy. */
export const nombreDelMes = (mes: string, hoy: string) => nombreMes(mes, mes.slice(0, 4) !== hoy.slice(0, 4));
export const mesCorto = (mes: string) => new Intl.DateTimeFormat(locale(), { month: "short", year: "2-digit" }).format(fecha(mes));
export const soloMes = (mes: string) => enMinuscula(new Intl.DateTimeFormat(locale(), { month: "short" }).format(fecha(mes)));
/** «1 de enero». */
export const diaYMes = (dia: string) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long" }).format(fecha(dia));
/** «24 dic». */
export const diaCorto = (dia: string) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short" }).format(fecha(dia));
/** «agosto y octubre», del más antiguo al último. */
export const listaDeMeses = (meses: readonly string[]) => new Intl.ListFormat(locale(), { type: "conjunction" }).format([...meses].sort().map((m) => nombreMes(m)));

/** Una plantilla («%1$@», «%2$d», «%@», «%%») con piezas dentro: un importe va en su propia pieza, para que el ojo lo tape. */
export function conHuecos(plantilla: string, ...piezas: ReactNode[]): ReactNode {
  let i = 0;
  return plantilla.split(/(%\d\$[@d]|%[@d%])/).map((x, k) => {
    if (x === "%%") return <Fragment key={k}>%</Fragment>;
    const hueco = /^%(?:(\d)\$)?[@d]$/.exec(x);
    return <Fragment key={k}>{hueco ? piezas[hueco[1] ? Number(hueco[1]) - 1 : i++] : x}</Fragment>;
  });
}

/** Un importe sin decimales. `sinDivisa`: solo la cifra, para la tabla y las cápsulas, que ya dicen la divisa. */
export function redondo(importe: number, divisa: string, o: { signo?: boolean; sinDivisa?: boolean } = {}): string {
  const p = moneyParts(Math.round(importe), divisa, { sign: o.signo });
  if (!p) return "—";
  return o.sinDivisa ? p.signo + p.entero : p.antes + p.signo + p.entero;
}

export const Redondo = ({ importe, divisa }: { importe: number; divisa: string }) => <span className="amt-s flu-red">{redondo(importe, divisa)}</span>;
/** Un importe dentro de una frase. */
export const Dinero = ({ importe, divisa, aproximado }: { importe: number; divisa: string; aproximado?: boolean }) => (
  <span className="amt-s flu-red">
    {aproximado ? "≈ " : ""}
    {money(importe, divisa)}
  </span>
);

const cifra = (n: number, decimales: number) => new Intl.NumberFormat(localeNumeros(), { minimumFractionDigits: decimales, maximumFractionDigits: decimales }).format(n);
/** «500.00 USD»: el código detrás, porque con dos monedas en pantalla «$» no dice de cuál se habla. */
export const Original = ({ de }: { de: Importe }) => (
  <span className="amt-s flu-red">
    {cifra(de.importe, 2)} {de.divisa}
  </span>
);
/** «3.70», o «0.0270» en una tasa menor que uno; con «≈» si no es la de sus días. */
export const tasaEnTexto = (factor: number, aproximada: boolean) => `${aproximada ? "≈ " : ""}${cifra(factor, factor < 1 ? 4 : 2)}`;

/** «2 pagos + extra». */
export function cuantosPagos(textos: { uno: string; varios: string; unoExtra: string; variosExtra: string }, cuantos: number, extra: boolean): string {
  return cuantos === 1 ? (extra ? textos.unoExtra : textos.uno) : conTexto(extra ? textos.variosExtra : textos.varios, cuantos);
}

export function Disco({ de, chico }: { de: { icono: string | null; color: string | null }; chico?: boolean }) {
  const Icono = iconoLucide(de.icono);
  return (
    <span className={`circ flu-disco${chico ? " chico" : ""}`} style={{ background: colorSeguro(de.color, "var(--ant)") }} aria-hidden="true">
      <Icono size={chico ? 12 : 15} strokeWidth={2.2} aria-hidden={true} focusable={false} />
    </span>
  );
}

/** Lo que se desliza a lo ancho, con el mes elegido a la vista (`.sel`): con muchos meses, el de hoy quedaba fuera. */
export function Deslizable({ mes, children }: { mes: string; children: ReactNode }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const caja = ref.current;
    const sel = caja?.querySelector(".sel, [aria-pressed='true']");
    if (!caja || !sel) return;
    const [c, m] = [caja.getBoundingClientRect(), sel.getBoundingClientRect()];
    // En la tabla, la columna de los nombres se queda fija y tapa lo que pasa por debajo.
    const izquierda = caja.querySelector("th")?.getBoundingClientRect().right ?? c.left;
    if (m.left < izquierda || m.right > c.right) caja.scrollLeft += (m.left + m.right) / 2 - (izquierda + c.right) / 2;
  }, [mes]);
  return (
    <div className="flu-desl" ref={ref}>
      {children}
    </div>
  );
}
