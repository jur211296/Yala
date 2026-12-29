/**
 * «A dónde va tu dinero»: lo que entró en el período, repartido entre tus categorías y lo que te queda. Qué puntas hay y dónde
 * va cada una sale de `calculos.ts`, con las cifras que ya trae Distribución; aquí solo se pinta.
 *
 * - Donde no caben tres columnas (el celular) se ve del centro a la derecha, solo con los nombres; los montos, en la lista.
 * - Si salió más de lo que entró, lo que falta viene de «Otros fondos». Con «Solo gastos» no hay entradas que dibujar.
 * - Tocar un nombre o su cinta abre su categoría. El dibujo no se lee: lo dice una tabla para lectores de pantalla.
 */
import { useState } from "react";
import { localeNumeros, texts } from "../../i18n";
import { tEstadisticas as te } from "../../i18n/areas/estadisticas";
import { tEstVistas as tv } from "../../i18n/areas/estadisticas-vistas";
import { tSankey as ts } from "../../i18n/areas/sankey";
import { money, moneyParts } from "../format";
import { colocar, recorrido, type Punta } from "./calculos";
import { colorTrozo, nombreTrozo } from "./Distribucion";
import { useAncho } from "./Grafica";
import { Tarjeta } from "./Piezas";
import type { Estadisticas } from "./tipos";
import "./sankey.css";

const t = texts();

const NODO = 8;
/** Por debajo de este ancho no caben las entradas a la izquierda. */
const ANGOSTO = 620;

/** Sin decimales: en el dibujo importa el tamaño, y el importe exacto está en la lista. */
function redondo(importe: number, divisa: string): string {
  const p = moneyParts(Math.round(importe), divisa);
  return p ? `${p.antes}${p.signo}${p.entero}` : "";
}

/** El nombre hasta donde quepa. Una letra mide unos 7,2 px a 13 px de tamaño; una ideográfica, 13. */
function cortar(nombre: string, ancho: number): string {
  let mide = 0;
  const letras = [...nombre];
  for (let i = 0; i < letras.length; i++) {
    mide += /[\u3000-\u9fff\uff00-\uffef]/.test(letras[i]!) ? 13 : 7.2;
    if (mide > ancho) return `${letras.slice(0, Math.max(1, i - 1)).join("").trimEnd()}…`;
  }
  return nombre;
}

export function Recorrido({ d, enCurso, soloGastos, onAbrir }: { d: Estadisticas; enCurso: boolean; soloGastos: boolean; onAbrir: (categoria: string) => void }) {
  const [subcategorias, setSubcategorias] = useState(false);
  const r = recorrido(d, { soloGastos, subcategorias });
  const c = colocar(r);
  const [ref, ancho] = useAncho();
  const divisa = d.distribucion.divisa;
  const haySubcategorias = d.distribucion.subcategorias.some((x) => x.id !== null && x.importe > 0);

  const nombreDe = (p: Punta): string => {
    switch (p.tipo) {
      case "trozo":
        return nombreTrozo(p.trozo!);
      case "otros":
        return ts.otros;
      case "queda":
        return enCurso ? t.app.teQueda : t.app.teQuedo;
      case "fondos":
        return ts.otrosFondos;
    }
  };
  const colorDe = (p: Punta): string => (p.tipo === "trozo" ? colorTrozo(p.trozo!) : p.tipo === "queda" ? "var(--inb)" : "var(--ant)");

  const angosto = ancho < ANGOSTO;
  const conOrigen = r.origen.length > 0 && !angosto;
  const deIzquierda = Math.min(150, Math.max(92, ancho * 0.13));
  const deDerecha = angosto ? 132 : Math.min(260, Math.max(200, ancho * 0.21));
  const xCentro = conOrigen ? Math.round(ancho * 0.34) : 0;
  const xFin = ancho - deDerecha;
  const cinta = (x1: number, y1: number, x2: number, y2: number, a: number) => {
    const m = (x1 + x2) / 2;
    return `M${x1} ${y1}C${m} ${y1} ${m} ${y2} ${x2} ${y2}V${y2 + a}C${m} ${y2 + a} ${m} ${y1 + a} ${x1} ${y1 + a}Z`;
  };
  const parte = (v: number) => `${new Intl.NumberFormat(localeNumeros(), { maximumFractionDigits: 0 }).format((v / r.total) * 100)} %`;
  let [entra, sale] = [c.centro.y, c.centro.y];

  return (
    <Tarjeta
      titulo={tv.aDonde}
      lado={
        haySubcategorias && r.total > 0 ? (
          <div className="est-chips">
            <button type="button" aria-pressed={subcategorias} onClick={() => setSubcategorias(!subcategorias)}>
              {ts.ver}
            </button>
          </div>
        ) : null
      }
    >
      {r.total <= 0 ? <p className="empty">{te.vacio}</p> : null}
      <div ref={ref} className="snk">
        {r.total > 0 && ancho > 0 ? (
          <svg width={ancho} height={c.alto} aria-hidden={true} focusable={false}>
            {conOrigen
              ? r.origen.map((p, i) => {
                  const { y, alto } = c.origen[i]!;
                  const de = entra;
                  // La cinta mide lo suyo aunque su nodo tenga un mínimo.
                  const mide = (p.importe / r.total) * c.centro.alto;
                  entra += mide;
                  return (
                    <g key={p.id}>
                      <path className="snk-cinta" fill={colorDe(p)} d={cinta(deIzquierda + NODO, y, xCentro, de, Math.max(mide, 1.5))}>
                        <title>{`${nombreDe(p)}: ${parte(p.importe)}`}</title>
                      </path>
                      <rect x={deIzquierda} y={y} width={NODO} height={alto} rx={Math.min(3, alto / 2)} fill={colorDe(p)} />
                      <text className="snk-n" x={deIzquierda - 12} y={y + alto / 2 - 3} textAnchor="end">
                        {cortar(nombreDe(p), deIzquierda - 12)}
                      </text>
                      <text className="snk-m" x={deIzquierda - 12} y={y + alto / 2 + 14} textAnchor="end">
                        {redondo(p.importe, divisa)}
                      </text>
                    </g>
                  );
                })
              : null}
            {r.destino.map((p, i) => {
              const { y, alto } = c.destino[i]!;
              const de = sale;
              const mide = (p.importe / r.total) * c.centro.alto;
              sale += mide;
              const cat = p.trozo?.categoria_id;
              const monto = redondo(p.importe, divisa);
              const cabe = deDerecha - NODO - 12 - (angosto ? 0 : monto.length * 7.5 + 10);
              return (
                <g key={p.id} className={cat ? "snk-toca" : undefined} onClick={cat ? () => onAbrir(cat) : undefined}>
                  <title>{`${nombreDe(p)}: ${parte(p.importe)}`}</title>
                  <path className="snk-cinta" fill={colorDe(p)} d={cinta(xCentro + 10, de, xFin, y, Math.max(mide, 1.5))} />
                  <rect x={xFin} y={y} width={NODO} height={alto} rx={Math.min(3, alto / 2)} fill={colorDe(p)} />
                  {/* El renglón entero se toca, no solo las letras. */}
                  <rect x={xFin} y={y + alto / 2 - 12} width={deDerecha} height={24} fill="transparent" />
                  <text className="snk-n" x={xFin + NODO + 10} y={y + alto / 2 + 4.5}>
                    {cortar(nombreDe(p), cabe)}
                  </text>
                  {angosto ? null : (
                    <text className="snk-m" x={ancho} y={y + alto / 2 + 4.5} textAnchor="end">
                      {monto}
                    </text>
                  )}
                </g>
              );
            })}
            <rect className="snk-centro" x={xCentro} y={c.centro.y} width={10} height={c.centro.alto} rx={3} />
            {conOrigen ? (
              <>
                <text className="snk-n" x={xCentro + 5} y={c.centro.y - 25} textAnchor="middle">
                  {r.entro >= r.total ? tv.entro : te.total}
                </text>
                <text className="snk-m" x={xCentro + 5} y={c.centro.y - 8} textAnchor="middle">
                  {redondo(r.total, divisa)}
                </text>
              </>
            ) : null}
          </svg>
        ) : r.total > 0 ? (
          <div style={{ height: c.alto }} />
        ) : null}
      </div>
      {r.total > 0 ? (
        <div className="solo-lectores"><table>
          <caption>{tv.aDonde}</caption>
          <thead>
            <tr>
              <th scope="col">{ts.origen}</th>
              <th scope="col">{ts.destino}</th>
              <th scope="col">{ts.monto}</th>
            </tr>
          </thead>
          <tbody>
            {r.origen.map((p) => (
              <tr key={p.id}>
                <td>{nombreDe(p)}</td>
                <td>{tv.entro}</td>
                <td>{money(p.importe, divisa)}</td>
              </tr>
            ))}
            {r.destino.map((p) => (
              <tr key={p.id}>
                <td>{r.origen.length > 0 ? tv.entro : ts.gastos}</td>
                <td>{nombreDe(p)}</td>
                <td>{money(p.importe, divisa)}</td>
              </tr>
            ))}
          </tbody>
        </table></div>
      ) : null}
    </Tarjeta>
  );
}
