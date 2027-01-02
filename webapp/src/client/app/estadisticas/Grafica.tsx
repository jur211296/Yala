/**
 * Las gráficas de Tendencias, en SVG propio y sin dependencias: líneas (el acumulado del período, con el anterior en
 * punteado) y barras (entradas y salidas de cada tramo, el gasto de cada día de la semana).
 *
 * - Se dibujan al ancho real de su caja (`ResizeObserver`), así el texto no se estira.
 * - Al pasar el puntero o tocar, se marca el tramo y sale su cifra; con el teclado, las flechas mueven la marca.
 * - Lo que dice la gráfica está también en una tabla solo para lectores de pantalla (`solo-lectores`); el dibujo se les
 *   oculta.
 */
import { useEffect, useId, useRef, useState, type KeyboardEvent, type PointerEvent } from "react";
import { localeNumeros } from "../../i18n";
import { tApariencia } from "../../i18n/areas/apariencia";
import { cifraDeEje } from "../format";
import type { LineaDePromedio } from "./promedio";

export interface Serie {
  nombre: string;
  /** Un valor por etiqueta; `null` donde la serie no llega (el período anterior, si es más corto). */
  valores: readonly (number | null)[];
  /** La clase de color: `in`, `out`, `saldo`, `antes`. */
  clase: string;
  /** En las apiladas, el color propio de la serie (el de una necesidad). */
  color?: string;
}

interface Props {
  titulo: string;
  /** El encabezado de la primera columna de la tabla. */
  columna: string;
  /** La etiqueta completa de cada tramo (la cifra al tocar y la tabla). */
  etiquetas: readonly string[];
  /** La corta, para el eje. */
  ejes: readonly string[];
  series: readonly Serie[];
  formato: (v: number) => string;
  alto?: number;
  /** El tramo que se resalta (el día más caro). */
  destacado?: number | null;
  /** Barras: el tramo en curso, con su nombre en negrita. */
  fuerte?: number | null;
  /** Barras: sin el número del máximo; la cifra sale al tocar y, en la destacada, encima. */
  limpia?: boolean;
  /** Líneas: se ajusta a lo que suben y bajan los valores en vez de partir de cero. Para el saldo: si no, sale plana. */
  ajustada?: boolean;
  /** Barras: la línea de promedio, o las de cada tramo (`promedio.ts`). */
  promedios?: readonly LineaDePromedio[];
}

/**
 * Entre qué valores se dibuja. Desde cero o, si es `ajustada`, lo de la app para el saldo
 * (`TrendProcessingHelper.calculateYDomain`): del mínimo al máximo, con un margen del 10 % y de 100 como poco.
 */
export function dominio(valores: readonly number[], ajustada = false): { min: number; max: number } {
  if (!ajustada || valores.length === 0) return { min: Math.min(0, ...valores), max: Math.max(0, ...valores) };
  const [min, max] = [Math.min(...valores), Math.max(...valores)];
  const margen = Math.max((max - min) * 0.1, 100);
  return { min: min - margen, max: max + margen };
}

/** Con `limpia`, sitio para la cifra sobre la barra destacada. */
const ARRIBA_LIMPIA = 24;
const MARGEN = { arriba: 12, abajo: 22, izq: 6, der: 6 };

/** El ancho de la caja, medido. */
export function useAncho(): [React.RefObject<HTMLDivElement | null>, number] {
  const ref = useRef<HTMLDivElement | null>(null);
  const [ancho, setAncho] = useState(0);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    setAncho(el.clientWidth);
    if (typeof ResizeObserver === "undefined") return;
    const ro = new ResizeObserver(([e]) => setAncho(Math.round(e!.contentRect.width)));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  return [ref, ancho];
}

/** Qué etiquetas del eje se escriben: como mucho `max`, repartidas, siempre la primera y la última. */
export function visibles(n: number, max: number): Set<number> {
  if (n <= max) return new Set(Array.from({ length: n }, (_, i) => i));
  const out = new Set<number>([0, n - 1]);
  const paso = (n - 1) / (max - 1);
  for (let k = 1; k < max - 1; k++) out.add(Math.round(k * paso));
  return out;
}

/** La marca del tramo activo: puntero, toque y teclado. */
export function useActivo(n: number, x0: number, paso: number) {
  const [activo, setActivo] = useState<number | null>(null);
  const desde = (e: PointerEvent<HTMLDivElement>) => {
    const caja = e.currentTarget.getBoundingClientRect();
    const i = Math.round((e.clientX - caja.left - x0) / Math.max(paso, 1));
    setActivo(Math.max(0, Math.min(n - 1, i)));
  };
  return {
    activo,
    manejadores: {
      onPointerMove: desde,
      onPointerDown: desde,
      onPointerLeave: (e: PointerEvent<HTMLDivElement>) => {
        // En el táctil la cifra se queda hasta el siguiente toque.
        if (e.pointerType === "mouse") setActivo(null);
      },
      onBlur: () => setActivo(null),
      onKeyDown: (e: KeyboardEvent<HTMLDivElement>) => {
        if (e.key !== "ArrowLeft" && e.key !== "ArrowRight" && e.key !== "Home" && e.key !== "End") return;
        e.preventDefault();
        setActivo((a) => {
          if (e.key === "Home") return 0;
          if (e.key === "End") return n - 1;
          const i = a ?? (e.key === "ArrowLeft" ? n : -1);
          return Math.max(0, Math.min(n - 1, i + (e.key === "ArrowLeft" ? -1 : 1)));
        });
      },
    },
  };
}

export function Tabla({ titulo, columna, etiquetas, series, formato }: Props) {
  return (
    <div className="solo-lectores"><table>
      <caption>{titulo}</caption>
      <thead>
        <tr>
          <th scope="col">{columna}</th>
          {series.map((s) => (
            <th scope="col" key={s.nombre}>
              {s.nombre}
            </th>
          ))}
        </tr>
      </thead>
      <tbody>
        {etiquetas.map((e, i) => (
          <tr key={`${e}-${i}`}>
            <th scope="row">{e}</th>
            {series.map((s) => (
              <td key={s.nombre}>{s.valores[i] == null ? "—" : formato(s.valores[i]!)}</td>
            ))}
          </tr>
        ))}
      </tbody>
    </table></div>
  );
}

function Cifra({ props, activo, x, ancho }: { props: Props; activo: number; x: number; ancho: number }) {
  const izquierda = x > ancho / 2;
  return (
    <div className={`tg-cifra${izquierda ? " izq" : ""}`} style={izquierda ? { right: ancho - x + 8 } : { left: x + 8 }}>
      <b>{props.etiquetas[activo]}</b>
      {props.series.map((s) =>
        s.valores[activo] == null ? null : (
          <span key={s.nombre}>
            <i className={`tg-p ${s.clase}`} style={s.color ? { background: s.color } : undefined} aria-hidden={true} />
            {s.nombre} <b className="amt">{props.formato(s.valores[activo]!)}</b>
          </span>
        ),
      )}
    </div>
  );
}

/** Líneas: una serie por línea, con el cero marcado si los valores lo cruzan. */
export function Lineas(props: Props) {
  const { titulo, ejes, series, alto = 170, ajustada = false } = props;
  const [ref, ancho] = useAncho();
  const n = Math.max(1, ...series.map((s) => s.valores.length));
  const todos = series.flatMap((s) => s.valores.filter((v): v is number => v !== null));
  const { min, max } = dominio(todos, ajustada);
  const conCero = min <= 0 && max >= 0;
  // El mínimo se escribe abajo, en el lado donde la línea va más alta, para no pisarla.
  const deLaLinea = (series[0]?.valores ?? []).filter((v): v is number => v !== null);
  const minAIzquierda = ajustada && (deLaLinea[0] ?? 0) > (deLaLinea.at(-1) ?? 0);
  const rango = max - min || 1;
  const w = Math.max(0, ancho - MARGEN.izq - MARGEN.der);
  const h = alto - MARGEN.arriba - MARGEN.abajo;
  const paso = n > 1 ? w / (n - 1) : 0;
  const x = (i: number) => MARGEN.izq + (n > 1 ? i * paso : w / 2);
  const y = (v: number) => MARGEN.arriba + ((max - v) / rango) * h;
  const { activo, manejadores } = useActivo(n, MARGEN.izq, paso);
  const etiquetasEje = visibles(n, Math.max(2, Math.floor(w / 64)));
  const vivo = useId();
  return (
    <div className="tg">
      <div ref={ref} className="tg-plot" tabIndex={0} role="group" aria-label={titulo} aria-describedby={vivo} {...manejadores}>
        {ancho > 0 ? (
          <svg width={ancho} height={alto} aria-hidden={true} focusable={false}>
            <line className="tg-cero" x1={MARGEN.izq} x2={ancho - MARGEN.der} y1={y(conCero ? 0 : min)} y2={y(conCero ? 0 : min)} />
            <text className="tg-y" x={ancho - MARGEN.der} y={MARGEN.arriba - 2} textAnchor="end">
              {cifraDeEje(max)}
            </text>
            {min < 0 || ajustada ? (
              <text className="tg-y" x={minAIzquierda ? MARGEN.izq : ancho - MARGEN.der} y={alto - MARGEN.abajo - 3} textAnchor={minAIzquierda ? "start" : "end"}>
                {cifraDeEje(min)}
              </text>
            ) : null}
            {series.map((s) => {
              const puntos = s.valores.map((v, i) => (v === null ? null : `${x(i).toFixed(1)},${y(v).toFixed(1)}`)).filter(Boolean);
              return puntos.length === 1 ? (
                <circle key={s.nombre} className={`tg-punto ${s.clase}`} cx={puntos[0]!.split(",")[0]} cy={puntos[0]!.split(",")[1]} r={3.5} />
              ) : (
                <polyline key={s.nombre} className={`tg-linea ${s.clase}`} points={puntos.join(" ")} />
              );
            })}
            {activo !== null ? (
              <>
                <line className="tg-guia" x1={x(activo)} x2={x(activo)} y1={MARGEN.arriba} y2={alto - MARGEN.abajo} />
                {series.map((s) =>
                  s.valores[activo] == null ? null : <circle key={s.nombre} className={`tg-punto ${s.clase}`} cx={x(activo)} cy={y(s.valores[activo]!)} r={4} />,
                )}
              </>
            ) : null}
            {ejes.map((e, i) =>
              etiquetasEje.has(i) ? (
                <text key={i} className="tg-x" x={x(i)} y={alto - 6} textAnchor={i === 0 && n > 1 ? "start" : i === n - 1 && n > 1 ? "end" : "middle"}>
                  {e}
                </text>
              ) : null,
            )}
          </svg>
        ) : (
          <div style={{ height: alto }} />
        )}
        {activo !== null && ancho > 0 ? <Cifra props={props} activo={activo} x={x(activo)} ancho={ancho} /> : null}
        <span id={vivo} className="solo-lectores" aria-live="polite">
          {activo !== null ? [props.etiquetas[activo], ...series.map((s) => (s.valores[activo] == null ? null : `${s.nombre}: ${props.formato(s.valores[activo]!)}`))].filter(Boolean).join(", ") : ""}
        </span>
      </div>
      <Tabla {...props} />
    </div>
  );
}

/** Las líneas de promedio: una sola, punteada y con su nombre; por tramos, seguidas y con su cifra encima. */
function Promedios({ de, x, y, medio }: { de: readonly LineaDePromedio[]; /** El centro de un tramo. */ x: (i: number) => number; y: (v: number) => number; /** Medio tramo de ancho. */ medio: number }) {
  const una = de.length === 1;
  return de.map((p) => {
    const [x1, x2, alto] = [x(p.desde) - medio, x(p.hasta) + medio, y(p.valor)];
    return (
      <g key={p.desde}>
        <line className={`tg-prom${una ? "" : " tramo"}`} x1={x1} x2={x2} y1={alto} y2={alto} />
        <text className="tg-y tg-prom-t" x={una ? x1 + 2 : (x1 + x2) / 2} y={alto - 5} textAnchor={una ? "start" : "middle"}>
          {una ? tApariencia.promedioDe(cifraDeEje(p.valor)) : cifraDeEje(p.valor)}
        </text>
      </g>
    );
  });
}

/** Lo mismo para quien no ve la gráfica. */
const conPromedio = (titulo: string, de: readonly LineaDePromedio[], formato: (v: number) => string) =>
  de.length === 0 ? titulo : `${titulo}. ${tApariencia.promedioDe(de.map((p) => formato(p.valor)).join(", "))}`;

/** Barras: las series de un tramo, una al lado de la otra. Lo negativo (una devolución mayor que el gasto) no se dibuja. */
export function Barras(props: Props) {
  const { titulo, ejes, series, alto = 160, destacado = null, fuerte = destacado, limpia = false, promedios = [] } = props;
  const [ref, ancho] = useAncho();
  const arriba = limpia && destacado !== null ? ARRIBA_LIMPIA : MARGEN.arriba;
  const n = Math.max(1, ...series.map((s) => s.valores.length));
  const max = Math.max(1, ...series.flatMap((s) => s.valores.map((v) => v ?? 0)));
  const w = Math.max(0, ancho - MARGEN.izq - MARGEN.der);
  const h = alto - arriba - MARGEN.abajo;
  const paso = w / n;
  const hueco = Math.min(paso * 0.28, 14);
  const barra = Math.max(1, Math.min(22, (paso - hueco) / series.length));
  const x = (i: number) => MARGEN.izq + paso * i + paso / 2;
  const { activo, manejadores } = useActivo(n, MARGEN.izq + paso / 2, paso);
  const etiquetasEje = visibles(n, Math.max(2, Math.floor(w / 44)));
  const vivo = useId();
  return (
    <div className="tg">
      <div ref={ref} className="tg-plot" tabIndex={0} role="group" aria-label={conPromedio(titulo, promedios, props.formato)} aria-describedby={vivo} {...manejadores}>
        {ancho > 0 ? (
          <svg width={ancho} height={alto} aria-hidden={true} focusable={false}>
            {activo !== null ? <rect className="tg-zona" x={x(activo) - paso / 2} y={arriba - 4} width={paso} height={h + 4} rx={6} /> : null}
            <line className="tg-cero" x1={MARGEN.izq} x2={ancho - MARGEN.der} y1={arriba + h} y2={arriba + h} />
            {limpia ? null : (
              <text className="tg-y" x={ancho - MARGEN.der} y={arriba - 2} textAnchor="end">
                {cifraDeEje(max)}
              </text>
            )}
            {limpia && destacado !== null && activo === null ? (
              <text className="tg-y fuerte" x={x(destacado)} y={arriba + h - (Math.max(0, series[0]!.valores[destacado] ?? 0) / max) * h - 5} textAnchor="middle">
                {new Intl.NumberFormat(localeNumeros(), { maximumFractionDigits: 0 }).format(series[0]!.valores[destacado] ?? 0)}
              </text>
            ) : null}
            {Array.from({ length: n }, (_, i) =>
              series.map((s, k) => {
                const v = Math.max(0, s.valores[i] ?? 0);
                const alto_ = Math.max(v > 0 ? 2 : 0, (v / max) * h);
                const bx = x(i) - (barra * series.length) / 2 + k * barra;
                return (
                  <rect
                    key={`${i}-${s.nombre}`}
                    className={`tg-barra ${s.clase}${destacado === i ? " destacada" : ""}${destacado !== null && destacado !== i ? " apagada" : ""}`}
                    x={bx + 0.5}
                    y={arriba + h - alto_}
                    width={Math.max(1, barra - 1)}
                    height={alto_}
                    rx={Math.min(4, barra / 3)}
                  />
                );
              }),
            )}
            <Promedios de={promedios} x={x} y={(v) => arriba + h - (v / max) * h} medio={paso / 2} />
            {ejes.map((e, i) =>
              etiquetasEje.has(i) ? (
                <text key={i} className={`tg-x${fuerte === i ? " fuerte" : ""}`} x={x(i)} y={alto - 6} textAnchor="middle">
                  {e}
                </text>
              ) : null,
            )}
          </svg>
        ) : (
          <div style={{ height: alto }} />
        )}
        {activo !== null && ancho > 0 ? <Cifra props={props} activo={activo} x={x(activo)} ancho={ancho} /> : null}
        <span id={vivo} className="solo-lectores" aria-live="polite">
          {activo !== null ? [props.etiquetas[activo], ...series.map((s) => (s.valores[activo] == null ? null : `${s.nombre}: ${props.formato(s.valores[activo]!)}`))].filter(Boolean).join(", ") : ""}
        </span>
      </div>
      <Tabla {...props} />
    </div>
  );
}

/** Barras apiladas: las series de un tramo, una encima de otra, con dos píxeles entre ellas. */
export function Apiladas(props: Props) {
  const { titulo, ejes, series, alto = 210, fuerte = null, promedios = [] } = props;
  const [ref, ancho] = useAncho();
  const n = Math.max(1, ejes.length);
  const de = (s: Serie, i: number) => Math.max(0, s.valores[i] ?? 0);
  const max = Math.max(1, ...Array.from({ length: n }, (_, i) => series.reduce((suma, s) => suma + de(s, i), 0)));
  const w = Math.max(0, ancho - MARGEN.izq - MARGEN.der);
  const h = alto - MARGEN.arriba - MARGEN.abajo;
  const paso = w / n;
  const barra = Math.min(24, paso * 0.5);
  const x = (i: number) => MARGEN.izq + paso * i + paso / 2;
  const { activo, manejadores } = useActivo(n, MARGEN.izq + paso / 2, paso);
  const etiquetasEje = visibles(n, Math.max(2, Math.floor(w / 44)));
  const vivo = useId();
  return (
    <div className="tg">
      <div ref={ref} className="tg-plot" tabIndex={0} role="group" aria-label={conPromedio(titulo, promedios, props.formato)} aria-describedby={vivo} {...manejadores}>
        {ancho > 0 ? (
          <svg width={ancho} height={alto} aria-hidden={true} focusable={false}>
            {activo !== null ? <rect className="tg-zona" x={x(activo) - paso / 2} y={MARGEN.arriba - 4} width={paso} height={h + 4} rx={6} /> : null}
            <line className="tg-cero" x1={MARGEN.izq} x2={ancho - MARGEN.der} y1={MARGEN.arriba + h} y2={MARGEN.arriba + h} />
            {Array.from({ length: n }, (_, i) => {
              let base = MARGEN.arriba + h;
              return series.map((s) => {
                const v = de(s, i);
                if (v === 0) return null;
                const mide = Math.max(2, (v / max) * h);
                base -= mide;
                return <rect key={`${i}-${s.clase}`} className="tg-barra" style={{ fill: s.color }} x={x(i) - barra / 2} y={base} width={barra} height={Math.max(1, mide - 2)} rx={2} />;
              });
            })}
            <Promedios de={promedios} x={x} y={(v) => MARGEN.arriba + h - (v / max) * h} medio={paso / 2} />
            {ejes.map((e, i) =>
              etiquetasEje.has(i) ? (
                <text key={i} className={`tg-x${fuerte === i ? " fuerte" : ""}`} x={x(i)} y={alto - 6} textAnchor="middle">
                  {e}
                </text>
              ) : null,
            )}
          </svg>
        ) : (
          <div style={{ height: alto }} />
        )}
        {activo !== null && ancho > 0 ? <Cifra props={props} activo={activo} x={x(activo)} ancho={ancho} /> : null}
        <span id={vivo} className="solo-lectores" aria-live="polite">
          {activo !== null ? [props.etiquetas[activo], ...series.map((s) => (s.valores[activo] == null ? null : `${s.nombre}: ${props.formato(s.valores[activo]!)}`))].filter(Boolean).join(", ") : ""}
        </span>
      </div>
      <Tabla {...props} />
    </div>
  );
}
