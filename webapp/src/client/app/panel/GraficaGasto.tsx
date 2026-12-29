/**
 * «Gastos de diciembre»: la tarjeta que abre la columna ancha del Panel. La cifra del período, cuánto menos o más que en el
 * anterior a la misma altura y las dos líneas: la de ahora, rellena, hasta hoy; la del anterior, en gris, entera.
 *
 * Al pasar, tocar o con las flechas sale la cifra de cada una, y los lectores de pantalla tienen la tabla, como en las
 * gráficas de Estadísticas (`Grafica.tsx`). Con los montos ocultos se van también los números del eje.
 */
import { useId } from "react";
import { locale } from "../../i18n";
import { tPanel as tp } from "../../i18n/areas/panel";
import { tPreferencias } from "../../i18n/areas/preferencias";
import { tTendencias as tt } from "../../i18n/areas/tendencias";
import type { Periodo } from "../../../worker/lecturas/periodos";
import type { Agrupacion, Tendencias, Tramo } from "../../../worker/lecturas/tendencias";
import { Tabla, useActivo, useAncho, visibles } from "../estadisticas/Grafica";
import { money } from "../format";
import { Monto } from "../Monto";
import { mesEnFrase } from "../preferencias";
import { acumulado, contraElAnterior, enCurso, escala, esUnMes } from "./gasto";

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

function Comparacion({ d, periodo, entero }: { d: Tendencias; periodo: Periodo; entero: readonly number[] | null }) {
  const c = contraElAnterior(d, entero);
  if (!c || !d.anterior) return null;
  const tc = tp.contra;
  const mes = esUnMes(periodo, d.limites) ? mesEnFrase(fecha(d.anterior.desde)) : null;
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

const ALTO = 200;
const [ARRIBA, ABAJO, IZQ] = [14, 24, 4];

/** `antes`: la lectura del período anterior entero, si ya llegó. Con un solo tramo no hay línea que dibujar: queda la cifra. */
export function GraficaGasto({ d, antes, periodo }: { d: Tendencias; antes: Tendencias | null; periodo: Periodo }) {
  const [ref, ancho] = useAncho();
  const vivo = useId();
  // Con otra agrupación (años frente a meses) los tramos no se corresponden: queda lo que ya trae la lectura.
  const entero = antes && antes.agrupacion === d.agrupacion ? antes : null;
  const tramosAntes = entero ? entero.total.tramos : (d.total_anterior?.tramos ?? []);
  const ahora = acumulado(d.total.tramos);
  const previa = acumulado(tramosAntes);
  const conPrevia = previa.some((v) => v !== 0);
  const n = Math.max(ahora.length, conPrevia ? previa.length : 0, 1);
  const pasos = escala(Math.max(...ahora, ...(conPrevia ? previa : [0])));
  const tope = pasos.at(-1)!;
  const numero = fmtNumero(tope);
  const der = Math.max(...pasos.map((v) => numero(v).length)) * 8 + 10;
  const w = Math.max(0, ancho - IZQ - der);
  const h = ALTO - ARRIBA - ABAJO;
  const paso = n > 1 ? w / (n - 1) : 0;
  const x = (i: number) => IZQ + (n > 1 ? i * paso : w / 2);
  const y = (v: number) => ARRIBA + h - (Math.max(0, v) / tope) * h;
  const linea = (vs: readonly number[]) => vs.map((v, i) => `${i ? "L" : "M"}${x(i).toFixed(1)} ${y(v).toFixed(1)}`).join("");
  const { activo, manejadores } = useActivo(n, IZQ, paso);

  const tramoDe = (i: number) => d.total.tramos[i] ?? tramosAntes[i];
  const etiquetas = Array.from({ length: n }, (_, i) => (tramoDe(i) ? etiqueta(tramoDe(i)!, d.agrupacion) : ""));
  const mes = esUnMes(periodo, d.limites);
  // Un mes marca los días 1, 7, 14, 21 y 28; lo demás, los que quepan repartidos.
  const marcas = mes && d.agrupacion === "dia" ? new Set([0, 6, 13, 20, 27]) : visibles(n, Math.max(2, Math.floor(w / 60)));
  const nombreAhora = nombreDe(d.limites, periodo);
  const limAntes = entero?.limites ?? d.anterior;
  const nombreAntes = limAntes ? (mes ? enMayuscula(fmt({ month: "long" }).format(fecha(limAntes.desde))) : nombreDe(limAntes, periodo)) : "";
  const series = [
    { nombre: nombreAhora, valores: Array.from({ length: n }, (_, i) => ahora[i] ?? null), clase: "out" },
    ...(conPrevia ? [{ nombre: nombreAntes, valores: Array.from({ length: n }, (_, i) => previa[i] ?? null), clase: "antes" }] : []),
  ];
  const formato = (v: number) => money(v, d.divisa);
  const hoy = ahora.length - 1;
  const rotulos = conPrevia && w > 0 ? colocarRotulos(ahora, previa, x, y, IZQ, IZQ + w, [nombreAhora, nombreAntes]) : null;

  return (
    <>
      <div className="gg-cifra">
        <span className="amt gg-total">
          {d.total.aproximado ? "≈ " : ""}
          <Monto importe={d.total.gastos} divisa={d.divisa} tam="grande" />
        </span>
        <Comparacion d={d} periodo={periodo} entero={entero ? previa : null} />
      </div>
      {!conPrevia && ahora.every((v) => v === 0) ? (
        <p className="empty">{tp.sinDatos}</p>
      ) : n === 1 ? null : (
        <div className="tg gg">
          <div ref={ref} className="tg-plot" tabIndex={0} role="group" aria-label={tituloDelGasto(periodo, d.limites)} aria-describedby={vivo} {...manejadores}>
            {ancho > 0 ? (
              <svg width={ancho} height={ALTO} aria-hidden={true} focusable={false}>
                {pasos.map((v) => (
                  <g key={v}>
                    <line className="gg-rejilla" x1={IZQ} x2={IZQ + w} y1={y(v)} y2={y(v)} />
                    <text className="gg-eje gg-n" x={ancho} y={y(v) + 4} textAnchor="end">
                      {numero(v)}
                    </text>
                  </g>
                ))}
                {[...marcas].map((i) =>
                  tramoDe(i) ? (
                    <text key={i} className="gg-eje" x={x(i)} y={ALTO - 6} textAnchor={i === 0 && n > 1 ? "start" : i === n - 1 && n > 1 ? "end" : "middle"}>
                      {eje(tramoDe(i)!, d.agrupacion, periodo)}
                    </text>
                  ) : null,
                )}
                {hoy > 0 ? <path className="gg-area" d={`${linea(ahora)}L${x(hoy).toFixed(1)} ${y(0)}L${x(0)} ${y(0)}Z`} /> : null}
                {conPrevia ? <path className="gg-antes" d={linea(previa)} /> : null}
                <path className="gg-ahora" d={linea(ahora)} />
                {activo !== null ? <line className="tg-guia" x1={x(activo)} x2={x(activo)} y1={ARRIBA} y2={ALTO - ABAJO} /> : null}
                {hoy >= 0 ? <circle className="gg-punto" cx={x(hoy)} cy={y(ahora[hoy]!)} r={5} /> : null}
                {activo !== null ? series.map((s) => (s.valores[activo] == null ? null : <circle key={s.clase} className={`tg-punto ${s.clase}`} cx={x(activo)} cy={y(s.valores[activo]!)} r={4} />)) : null}
                {rotulos && activo === null
                  ? rotulos.map((r) => (
                      <text key={r.texto} className={`gg-eje gg-rotulo${r.fuerte ? " gg-fuerte" : ""}`} x={r.x} y={r.y} textAnchor="middle">
                        {r.texto}
                      </text>
                    ))
                  : null}
              </svg>
            ) : (
              <div style={{ height: ALTO }} />
            )}
            {activo !== null && ancho > 0 ? (
              <div className="tg-cifra" style={x(activo) > ancho / 2 ? { right: ancho - x(activo) + 8 } : { left: x(activo) + 8 }}>
                <b>{etiquetas[activo]}</b>
                {series.map((s) =>
                  s.valores[activo] == null ? null : (
                    <span key={s.clase}>
                      <i className={`tg-p ${s.clase}`} aria-hidden={true} />
                      {s.nombre} <b className="amt">{formato(s.valores[activo]!)}</b>
                    </span>
                  ),
                )}
              </div>
            ) : null}
            <span id={vivo} className="solo-lectores" aria-live="polite">
              {activo !== null ? [etiquetas[activo], ...series.map((s) => (s.valores[activo] == null ? null : `${s.nombre}: ${formato(s.valores[activo]!)}`))].filter(Boolean).join(", ") : ""}
            </span>
          </div>
          <Tabla titulo={tituloDelGasto(periodo, d.limites)} columna={tt.periodo} etiquetas={etiquetas} ejes={[]} series={series} formato={formato} />
        </div>
      )}
    </>
  );
}

/** Los números del eje, sin decimales; con seis cifras o más, compactos («120 mil»). */
function fmtNumero(tope: number): (v: number) => string {
  const f = new Intl.NumberFormat(locale(), tope >= 100_000 ? { notation: "compact", maximumFractionDigits: 1 } : { maximumFractionDigits: tope < 5 ? 1 : 0 });
  return (v) => f.format(v);
}

interface Rotulo {
  texto: string;
  x: number;
  y: number;
  fuerte: boolean;
}

/**
 * El nombre de cada línea sobre el dibujo, donde las dos van más separadas y por fuera de la suya: la de arriba lleva el
 * suyo encima y la de abajo, debajo. `null` si no caben sin salirse; los nombres siguen en la cifra al tocar y en la tabla.
 */
function colocarRotulos(ahora: readonly number[], previa: readonly number[], x: (i: number) => number, y: (v: number) => number, desde: number, hasta: number, [a, b]: [string, string]): Rotulo[] | null {
  const n = Math.min(ahora.length, previa.length);
  const medio = Math.max(a.length, b.length) * 4 + 6;
  const caben = Array.from({ length: n }, (_, i) => i).filter((i) => i > 0 && x(i) - medio >= desde && x(i) + medio <= hasta);
  if (caben.length === 0) return null;
  const centro = caben.reduce((m, i) => (Math.abs(ahora[i]! - previa[i]!) > Math.abs(ahora[m]! - previa[m]!) ? i : m));
  // La altura de cada línea en el ancho del nombre, también entre dos puntos: con pocos tramos, la línea lo cruza en medio.
  const paso = x(1) - x(0);
  const alturaEn = (vs: readonly number[], px: number) => {
    const f = Math.min(vs.length - 1, Math.max(0, (px - x(0)) / paso));
    const i = Math.floor(f);
    return y(vs[i]! + ((vs[i + 1] ?? vs[i]!) - vs[i]!) * (f - i));
  };
  const cerca = (vs: readonly number[]) => Array.from({ length: 9 }, (_, k) => alturaEn(vs, x(centro) + ((k - 4) / 4) * medio));
  const [arriba, abajo] = ahora[centro]! > previa[centro]! ? [ahora, previa] : [previa, ahora];
  const yArriba = Math.min(...cerca(arriba), ...cerca(abajo)) - 9;
  const yAbajo = Math.max(...cerca(arriba), ...cerca(abajo)) + 20;
  const [supAhora, infAhora] = [arriba === ahora, abajo === ahora];
  const out: Rotulo[] = [];
  if (yArriba > ARRIBA + 8) out.push({ texto: supAhora ? a : b, x: x(centro), y: yArriba, fuerte: supAhora });
  if (yAbajo < ALTO - ABAJO - 4) out.push({ texto: infAhora ? a : b, x: x(centro), y: yAbajo, fuerte: infAhora });
  return out.length === 2 ? out : null;
}
