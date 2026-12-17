/**
 * La pestaña Distribución: el total de los gastos, de los ingresos o de los dos, y su reparto por categoría, subcategoría,
 * etiqueta o necesidad, con un donut y la lista. La lista dice lo mismo que el donut, así que este no se lee.
 *
 * Debajo, el «Flujo de dinero» (`Sankey.tsx`): de dónde viene y a dónde va el dinero del período, como en la app.
 *
 * `Trozos` y `CirculoTrozo` son también las categorías del Resumen, las subcategorías del detalle y las filas del Panel.
 */
import type { CSSProperties } from "react";
import { locale, texts } from "../../i18n";
import { tEstadisticas as te } from "../../i18n/areas/estadisticas";
import { tRegistros as tr } from "../../i18n/areas/registros";
import { CifraPrincipal } from "../Cifra";
import { COLOR_NECESIDAD } from "../FilaRegistro";
import { Monto } from "../Monto";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "../simbolos";
import { FlujoDeDinero } from "./Sankey";
import { DIMENSIONES, dimensionDe, LADOS, repartoDe, type Dimension, type Estadisticas, type Lado, type Trozo } from "./tipos";

const t = texts();

/** El gris con que la app pinta «Sin categoría» (`AppConstants.uncategorizedColorHex`). */
const GRIS_SIN_CATEGORIA = "#9CA3AF";
/** La nube no dice el color de una etiqueta: se reparten estos, por orden. */
const DE_ETIQUETAS = ["#6366F1", "#F59E0B", "#14B8A6", "#EC4899", "#0EA5E9", "#8B5CF6", "#F97316", "#22C55E"];

const NOMBRE_DIMENSION: Record<Dimension, string> = { categorias: tr.categorias, subcategorias: tr.subcategorias, etiquetas: tr.etiquetas, necesidades: tr.necesidad };
const NOMBRE_LADO: Record<Lado, string> = { gasto: tr.gastos, ingreso: tr.ingresos, ambos: te.todo };
const ROTULO: Record<Lado, string> = { gasto: te.gastado, ingreso: tr.ingresos, ambos: te.total };

export function pct(v: number): string {
  return `${new Intl.NumberFormat(locale(), { maximumFractionDigits: 1 }).format(v)} %`;
}

/** Qué quiere decir que una cifra suba: en un gasto es peor; en un ingreso, mejor; con los dos juntos, ni una cosa ni la otra. */
export type Subir = "peor" | "mejor" | "igual";
export const SUBIR: Record<Lado, Subir> = { gasto: "peor", ingreso: "mejor", ambos: "igual" };

export function nombreTrozo(s: Trozo, dim: Dimension = "categorias"): string {
  if (dim === "necesidades") return t.app.necesidades[s.id ?? ""] ?? t.app.sinCategoria;
  return s.nombre ?? (s.categoria_id ? te.sinSubcategoria : t.app.sinCategoria);
}

export function colorTrozo(s: Trozo, dim: Dimension = "categorias", i = 0): string {
  if (dim === "necesidades") return COLOR_NECESIDAD[s.id ?? ""] ?? COLOR_NECESIDAD.sin_clasificacion!;
  if (dim === "etiquetas") return DE_ETIQUETAS[i % DE_ETIQUETAS.length]!;
  return s.id === null && s.categoria_id === null ? GRIS_SIN_CATEGORIA : colorSeguro(s.color, COLOR_POR_DEFECTO);
}

/** El círculo de un trozo: el ícono y el color que manda la nube; «?» en lo que no tiene categoría. */
export function CirculoTrozo({ s, color, className, tam = 16 }: { s: Trozo; color?: string; className: string; tam?: number }) {
  const Icono = s.icono || s.categoria_id ? iconoLucide(s.icono) : null;
  return (
    <span className={className} style={{ background: color ?? colorTrozo(s) }} aria-hidden="true">
      {Icono ? <Icono size={tam} strokeWidth={2.4} aria-hidden={true} focusable={false} /> : "?"}
    </span>
  );
}

export function Variacion({ valor, subir }: { valor: number | null; subir: Subir }) {
  if (valor === null) return null;
  // Lo que se va a leer como «0 %» no sube ni baja.
  const v = Math.abs(valor) < 0.05 ? 0 : valor;
  const tono = v === 0 || subir === "igual" ? "" : v > 0 === (subir === "peor") ? " bad" : " good";
  return (
    <span className={`var${tono}`}>
      {v > 0 ? "▲" : v < 0 ? "▼" : "="} {pct(Math.abs(v))}
    </span>
  );
}

/** La lista de un reparto. Con `onAbrir`, lo que pertenece a una categoría abre su detalle. */
export function Trozos({
  lista,
  divisa,
  subir,
  dim = "categorias",
  onAbrir,
}: {
  lista: readonly Trozo[];
  divisa: string;
  subir: Subir;
  dim?: Dimension;
  onAbrir?: (categoria: string) => void;
}) {
  const max = Math.max(1, ...lista.map((x) => Math.abs(x.importe)));
  return (
    <>
      {lista.map((s, i) => {
        const color = colorTrozo(s, dim, i);
        const abrir = onAbrir && s.categoria_id;
        const dentro = (
          <>
            {dim === "necesidades" ? null : <CirculoTrozo s={s} color={color} className="circ chico" />}
            <span className="t">
              <span className="slice-h">
                <b>{nombreTrozo(s, dim)}</b>
                <span className="amt">
                  {s.aproximado ? "≈ " : ""}
                  <Monto importe={s.importe} divisa={divisa} />
                </span>
              </span>
              <span className="bar" aria-hidden="true">
                <i style={{ width: s.importe > 0 ? `${Math.max(2, (s.importe / max) * 100)}%` : 0, background: color }} />
              </span>
              <span className="sub">
                {[...(onAbrir && dim === "subcategorias" && s.categoria && s.categoria !== s.nombre ? [s.categoria] : []), s.importe < 0 ? te.devoluciones : pct(s.porcentaje), t.est.movimientos(s.movimientos)].join(" · ")}{" "}
                <Variacion valor={s.variacion} subir={subir} />
              </span>
            </span>
          </>
        );
        const key = `${s.categoria_id}-${s.id}`;
        return abrir ? (
          <button type="button" className="slice est-abre" key={key} onClick={() => onAbrir(abrir)}>
            {dentro}
          </button>
        ) : (
          <div className="slice" key={key}>
            {dentro}
          </div>
        );
      })}
    </>
  );
}

function Donut({ lista, dim }: { lista: readonly Trozo[]; dim: Dimension }) {
  // Los que suman: lo devuelto no es parte de nada. Se reparte lo que se ve, aunque falte una etiqueta borrada.
  const partes = lista.map((s, i) => ({ p: s.porcentaje, color: colorTrozo(s, dim, i) })).filter((x) => x.p > 0);
  const suma = partes.reduce((n, x) => n + x.p, 0);
  // Una raya entre trozo y trozo: dos subcategorías de la misma categoría comparten color.
  const raya = partes.length > 1 ? 0.5 : 0;
  let acc = 0;
  const stops = partes.flatMap(({ p, color }) => {
    const [de, a] = [acc, (acc += (p / suma) * 100)];
    return [`${color} ${de}% ${Math.max(de, a - raya)}%`, `var(--card) ${Math.max(de, a - raya)}% ${a}%`];
  });
  const fondo: CSSProperties = { background: stops.length ? `conic-gradient(${stops.join(", ")})` : "color-mix(in srgb, var(--ink2) 18%, transparent)" };
  return <div className="donut" style={fondo} aria-hidden="true" />;
}

export function Distribucion({
  d,
  lado,
  dim,
  contra,
  onLado,
  onDim,
  onAbrir,
}: {
  d: Estadisticas;
  lado: Lado;
  dim: Dimension;
  /** «frente a 1–16 nov», o `null` sin comparación. */
  contra: string | null;
  onLado: (l: Lado) => void;
  onDim: (d: Dimension) => void;
  onAbrir: (categoria: string) => void;
}) {
  const r = repartoDe(d, lado);
  const divisa = d.distribucion.divisa;
  const lista = r[dim];
  return (
    <>
      <div className="est-lados">
        <div className="seg seg3" role="group" aria-label={tr.tipo}>
          {LADOS.map((l) => (
            <button key={l} type="button" aria-pressed={lado === l} onClick={() => onLado(l)}>
              {NOMBRE_LADO[l]}
            </button>
          ))}
        </div>
      </div>
      <CifraPrincipal
        rotulo={ROTULO[lado]}
        debajo={
          <p className="fade small">
            <Variacion valor={r.variacion} subir={SUBIR[lado]} /> {r.variacion !== null && contra ? `${contra} · ` : null}
            {t.est.nCategorias(r.categorias.length)}
          </p>
        }
      >
        {r.aproximado ? "≈ " : ""}
        <Monto importe={r.total} divisa={divisa} tam="hero" />
      </CifraPrincipal>
      <section className="cd" aria-label={NOMBRE_DIMENSION[dim]}>
        <div className="est-dims" role="group" aria-label={te.agrupar}>
          {DIMENSIONES.filter((x) => dimensionDe(lado, x) === x).map((x) => (
            <button key={x} type="button" className="fil-op" aria-pressed={dim === x} onClick={() => onDim(x)}>
              {NOMBRE_DIMENSION[x]}
            </button>
          ))}
        </div>
        {lista.length === 0 ? (
          <p className="empty">{dim === "etiquetas" && r.categorias.length > 0 ? te.vacioEtiquetas : te.vacio}</p>
        ) : (
          <div className="dist">
            <Donut lista={lista} dim={dim} />
            <div className="dist-list">
              <Trozos lista={lista} divisa={divisa} dim={dim} subir={SUBIR[lado]} onAbrir={dim === "categorias" || dim === "subcategorias" ? onAbrir : undefined} />
            </div>
          </div>
        )}
        {dim === "etiquetas" && lista.length > 0 ? <p className="fade small">{te.variasEtiquetas}</p> : null}
      </section>
      <FlujoDeDinero d={d} onAbrir={onAbrir} />
    </>
  );
}
