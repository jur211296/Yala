/**
 * Las piezas de Cuotas que comparten las compras, los préstamos y las ventas, en su pantalla y en Planificados: las fechas, una fila
 * con un tramo por cuota, y los datos y el calendario de un detalle.
 */
import type { ReactNode } from "react";
import { HandCoins, Landmark, ShoppingBag } from "lucide-react";
import type { AvanceEnFila } from "../../worker/lecturas/pagos";
import { locale } from "../i18n";
import { tCuotas as tq, tPrestar as tr } from "../i18n/areas/cuotas";
import { moneyCompleto, moneyParts } from "./format";
import "./cuotas.css";

export const conFormato = (o: Intl.DateTimeFormatOptions) => {
  const f = new Intl.DateTimeFormat(locale(), o);
  return (d: string) => f.format(new Date(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10))));
};
/** «oct 2027», «15 mar 2027», «15 mar» y «octubre». */
export const mes = conFormato({ month: "short", year: "numeric" });
export const dia = conFormato({ day: "numeric", month: "short", year: "numeric" });
export const diaCorto = conFormato({ day: "numeric", month: "short" });
export const mesSuelto = conFormato({ month: "long" });
/** El español de Perú escribe el mes suelto con mayúscula; aquí va en medio de una frase. */
export const enFrase = (s: string) => (locale().startsWith("es") ? s.toLocaleLowerCase(locale()) : s);
export const nombreDelMes = (d: string) => enFrase(mesSuelto(d));

/** «150.00 de 300.00»: lo cobrado de una cuota, sin la divisa, que ya está al lado. */
export function sinDivisa(v: number, divisa: string): string {
  const p = moneyParts(v, divisa, { completa: true });
  return p ? p.entero + p.decimales : "—";
}

export const mayuscula = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);

// ─── Las piezas de la lista ────────────────────────────────────────────────────────────────────────────────────

/** Con más cuotas, un tramo por cuota ya no se distingue: va una sola barra. */
export const MAX_TRAMOS = 60;

/** Un tramo por cuota, de 0 (falta) a 1 (hecha). Lo que se cobra va del color de los ingresos. */
export function Tramos({ llenos, entra, apagada }: { llenos: number[]; entra?: boolean; apagada?: boolean }) {
  const n = llenos.length;
  const tono = apagada ? " apagada" : entra ? " entra" : "";
  if (n > MAX_TRAMOS) {
    return (
      <span className={`cuo-tramos${tono}`} aria-hidden="true">
        <i>
          <b style={{ width: `${(llenos.reduce((s, x) => s + x, 0) / n) * 100}%` }} />
        </i>
      </span>
    );
  }
  return (
    <span className={`cuo-tramos${n > 24 ? " juntos" : ""}${tono}`} aria-hidden="true">
      {llenos.map((x, i) => (
        <i key={i}>{x > 0 ? <b style={{ width: `${Math.min(1, x) * 100}%` }} /> : null}</i>
      ))}
    </span>
  );
}

export const ICONO = { compra: ShoppingBag, prestamo: Landmark, venta: HandCoins } as const;

/** Una compra, un préstamo o una venta: qué es, la cifra, sus tramos, por cuál va y cuánto queda. */
export function FilaCuota({ tipo, titulo, nota, rotulo, cifra, tramos, va, queda, apagada, id, abierta, onOpen }: {
  tipo: keyof typeof ICONO;
  titulo: string;
  nota?: ReactNode;
  /** Encima de la cifra: «al mes». */
  rotulo?: string;
  cifra?: ReactNode;
  tramos: number[];
  va: ReactNode;
  queda?: string;
  apagada?: boolean;
  /** Para devolverle el foco al cerrar. */
  id: string;
  abierta: boolean;
  onOpen: () => void;
}) {
  const Icono = ICONO[tipo];
  return (
    <button className="cuo-fila" type="button" data-id={id} onClick={onOpen} aria-current={abierta ? "true" : undefined}>
      <span className="cuo-a">
        <span className={`cuo-disco${apagada ? " apagada" : tipo === "venta" ? " entra" : ""}`} aria-hidden="true">
          <Icono focusable={false} />
        </span>
        <span className="cuo-t">
          <b>{titulo}</b>
          {nota ? <small className="amt-s">{nota}</small> : null}
        </span>
        {cifra ? (
          <span className="cuo-q">
            {rotulo ? <small>{rotulo}</small> : null}
            {cifra}
          </span>
        ) : null}
      </span>
      <Tramos llenos={tramos} entra={tipo === "venta"} apagada={apagada} />
      <span className="cuo-p">
        <b>{va}</b>
        {queda ? <span className="amt-s">{queda}</span> : null}
      </span>
    </button>
  );
}

export const nota = (...partes: (string | null)[]) => partes.filter(Boolean).join(" · ");

/** «Cuota 9 de 24 · Debes S/ 6,200», o «Terminado» (`ScheduledPaymentRowView.prestamoLineText`). */
export function textoDePrestamo(p: AvanceEnFila, divisa: string): string {
  if (p.terminado) return tq.terminado;
  return [p.cuota === null ? null : tq.cuotaDe(p.cuota, p.cuotas), tr.debes(moneyCompleto(p.debes, divisa))].filter(Boolean).join(" · ");
}

export function Datos({ filas }: { filas: (readonly [rotulo: string, valor: ReactNode, dinero?: boolean] | null)[] }) {
  return (
    <div className="det-list">
      {filas.map((f) =>
        f ? (
          <div className="det-row" key={f[0]}>
            <span>{f[0]}</span>
            <span className={f[2] ? "amt-s" : undefined}>{f[1]}</span>
          </div>
        ) : null,
      )}
    </div>
  );
}

export function Calendario({ titulo, children, foco }: { titulo: string; children: ReactNode; foco?: React.Ref<HTMLOListElement> }) {
  return (
    <>
      <h3 className="cuo-h3">{titulo}</h3>
      <ol className="det-list cuo-cal" aria-label={titulo} ref={foco} tabIndex={foco ? -1 : undefined}>
        {children}
      </ol>
    </>
  );
}

export function FilaCalendario({ titulo, detalle, importe, divisa, estado, toca, icono, adelantada }: {
  titulo: string;
  detalle: ReactNode;
  importe: number;
  divisa: string;
  /** Debajo del importe. */
  estado?: ReactNode;
  toca: boolean;
  icono?: ReactNode;
  /** Una cuota adelantada: ya no se paga en su mes. */
  adelantada?: boolean;
}) {
  return (
    <li className={toca ? "toca" : adelantada ? "cuo-adelantada" : undefined}>
      {icono}
      <span className="cuo-c">
        <b>{titulo}</b>
        <span>{detalle}</span>
      </span>
      <span className="cuo-m">
        <span className="amt">{moneyCompleto(importe, divisa)}</span>
        {estado}
      </span>
    </li>
  );
}
