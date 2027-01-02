/**
 * Una línea contra la del período anterior: la de ahora, rellena, hasta hoy; la otra, en gris y entera. Es «Gastos de
 * diciembre» del Panel y la tarjeta grande de Estadísticas › Tendencias.
 *
 * Al pasar, tocar o con las flechas sale la cifra de cada una, y los lectores de pantalla tienen la tabla, como en las otras
 * gráficas (`Grafica.tsx`). Con los montos ocultos se van también los números del eje.
 */
import { useId } from "react";
import { tApariencia } from "../../i18n/areas/apariencia";
import { cifraDeEje } from "../format";
import { escalaEntre } from "./calculos";
import { Tabla, useActivo, useAncho, visibles } from "./Grafica";
import "./linea-contra.css";

type Valores = readonly (number | null)[];

interface Props {
  titulo: string;
  /** El encabezado de la primera columna de la tabla. */
  columna: string;
  /** El nombre completo de cada tramo: la cifra al tocar y la tabla. */
  etiquetas: readonly string[];
  /** Lo que se escribe en el eje, por tramo. */
  ejes: readonly string[];
  /** Qué tramos se escriben en el eje. Sin ellas, los que quepan repartidos. */
  marcas?: readonly number[];
  /** `null` donde no hay dato (el saldo antes del primer movimiento). */
  ahora: Valores;
  previa: Valores | null;
  /** Lo que se espera desde hoy, punteado; el primer punto es el de hoy. */
  proyectada?: { nombre: string; valores: Valores } | null;
  /** «Línea de promedio en las gráficas»: solo el saldo la lleva, como en la app. */
  promedio?: number | null;
  /** Cómo se llama cada línea. */
  nombres: readonly [string, string];
  formato: (v: number) => string;
  alto?: number;
  /** El color de la línea de ahora: turquesa si es dinero que entra. */
  clase?: "out" | "in" | "saldo";
  /** Si los nombres no caben sobre el dibujo, van debajo. */
  leyenda?: boolean;
}

const [ARRIBA, ABAJO, IZQ] = [14, 24, 4];
const numeros = (vs: Valores): number[] => vs.filter((v): v is number => v !== null);

export function LineaContra({ titulo, columna, etiquetas, ejes, marcas, ahora, previa, proyectada = null, promedio = null, nombres: [nombreAhora, nombreAntes], formato, alto = 200, clase = "out", leyenda = false }: Props) {
  const [ref, ancho] = useAncho();
  const vivo = useId();
  const n = Math.max(ahora.length, previa?.length ?? 0, proyectada?.valores.length ?? 0, 1);
  const todos = [...numeros(ahora), ...numeros(previa ?? []), ...numeros(proyectada?.valores ?? [])];
  // Lo que se acumula parte de cero aunque una devolución lo baje; el saldo sí puede ser negativo.
  const minimo = clase === "saldo" ? Math.min(...todos) : 0;
  const pasos = escalaEntre(todos.length ? minimo : 0, Math.max(...todos, clase === "saldo" && minimo < 0 ? minimo : 0));
  const [suelo, tope] = [pasos[0]!, pasos.at(-1)!];
  const numero = (v: number) => cifraDeEje(v, pasos[1]! - suelo);
  const der = Math.max(...pasos.map((v) => numero(v).length)) * 8 + 10;
  const w = Math.max(0, ancho - IZQ - der);
  const h = alto - ARRIBA - ABAJO;
  const paso = n > 1 ? w / (n - 1) : 0;
  const x = (i: number) => IZQ + (n > 1 ? i * paso : w / 2);
  const y = (v: number) => ARRIBA + h - ((Math.max(suelo, v) - suelo) / (tope - suelo)) * h;
  const linea = (vs: Valores) => vs.map((v, i) => (v === null ? "" : `${i && vs[i - 1] !== null ? "L" : "M"}${x(i).toFixed(1)} ${y(v).toFixed(1)}`)).join("");
  const { activo, manejadores } = useActivo(n, IZQ, paso);

  const series = [
    { nombre: nombreAhora, valores: Array.from({ length: n }, (_, i) => ahora[i] ?? null), clase },
    ...(previa ? [{ nombre: nombreAntes, valores: Array.from({ length: n }, (_, i) => previa[i] ?? null), clase: "antes" }] : []),
    // El punto de hoy ya lo dice la línea de ahora.
    ...(proyectada ? [{ nombre: proyectada.nombre, valores: Array.from({ length: n }, (_, i) => (ahora[i] == null ? (proyectada.valores[i] ?? null) : null)), clase: "proyectada" }] : []),
  ];
  const primero = ahora.findIndex((v) => v !== null);
  const hoy = ahora.reduce<number>((ult, v, i) => (v === null ? ult : i), -1);
  const rotulos = previa && w > 0 ? colocarRotulos({ ahora, previa, x, y, desde: IZQ, hasta: IZQ + w, piso: alto - ABAJO, nombres: [nombreAhora, nombreAntes] }) : null;

  return (
    <div className={`tg gg ${clase}`}>
      <div ref={ref} className="tg-plot" tabIndex={0} role="group" aria-label={promedio === null ? titulo : `${titulo}. ${tApariencia.promedioDe(formato(promedio))}`} aria-describedby={vivo} {...manejadores}>
        {ancho > 0 ? (
          <svg width={ancho} height={alto} aria-hidden={true} focusable={false}>
            {pasos.map((v) => (
              <g key={v}>
                <line className="gg-rejilla" x1={IZQ} x2={IZQ + w} y1={y(v)} y2={y(v)} />
                <text className="gg-eje gg-n" x={ancho} y={y(v) + 4} textAnchor="end">
                  {numero(v)}
                </text>
              </g>
            ))}
            {(marcas ?? [...visibles(n, Math.max(2, Math.floor(w / 60)))]).map((i) =>
              ejes[i] ? (
                <text key={i} className="gg-eje" x={x(i)} y={alto - 6} textAnchor={i === 0 && n > 1 ? "start" : i === n - 1 && n > 1 ? "end" : "middle"}>
                  {ejes[i]}
                </text>
              ) : null,
            )}
            {hoy > primero ? <path className="gg-area" d={`${linea(ahora.slice(0, hoy + 1))}L${x(hoy).toFixed(1)} ${y(suelo)}L${x(primero)} ${y(suelo)}Z`} /> : null}
            {previa ? <path className="gg-antes" d={linea(previa)} /> : null}
            <path className="gg-ahora" d={linea(ahora)} />
            {proyectada ? <path className="gg-proyectada" d={linea(proyectada.valores)} /> : null}
            {promedio === null ? null : (
              <>
                <line className="tg-prom" x1={IZQ} x2={IZQ + w} y1={y(promedio)} y2={y(promedio)} />
                <text className="gg-eje gg-n gg-rotulo" x={IZQ + w - 2} y={y(promedio) - 6} textAnchor="end">
                  {tApariencia.promedioDe(numero(promedio))}
                </text>
              </>
            )}
            {activo !== null ? <line className="tg-guia" x1={x(activo)} x2={x(activo)} y1={ARRIBA} y2={alto - ABAJO} /> : null}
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
          <div style={{ height: alto }} />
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
      {leyenda && ((previa && !rotulos) || proyectada) && ancho > 0 ? (
        <div className="tg-leyenda" aria-hidden={true}>
          {series.map((s) => (
            <span key={s.clase}>
              <i className={`tg-p ${s.clase}`} /> {s.nombre}
            </span>
          ))}
        </div>
      ) : null}
      <Tabla titulo={titulo} columna={columna} etiquetas={etiquetas} ejes={[]} series={series} formato={formato} />
    </div>
  );
}

interface Rotulo {
  texto: string;
  x: number;
  y: number;
  fuerte: boolean;
}

interface Dibujo {
  ahora: Valores;
  previa: Valores;
  x: (i: number) => number;
  y: (v: number) => number;
  desde: number;
  hasta: number;
  /** Hasta dónde baja el dibujo. */
  piso: number;
  nombres: [string, string];
}

/**
 * El nombre de cada línea sobre el dibujo, donde las dos van más separadas y por fuera de la suya: la de arriba lleva el
 * suyo encima y la de abajo, debajo. `null` si no caben sin salirse; los nombres siguen en la cifra al tocar y en la tabla.
 */
function colocarRotulos({ ahora, previa, x, y, desde, hasta, piso, nombres: [a, b] }: Dibujo): Rotulo[] | null {
  const n = Math.min(ahora.length, previa.length);
  const medio = Math.max(a.length, b.length) * 4 + 6;
  const caben = Array.from({ length: n }, (_, i) => i).filter((i) => i > 0 && ahora[i] !== null && previa[i] !== null && x(i) - medio >= desde && x(i) + medio <= hasta);
  if (caben.length === 0) return null;
  const centro = caben.reduce((m, i) => (Math.abs(ahora[i]! - previa[i]!) > Math.abs(ahora[m]! - previa[m]!) ? i : m));
  // La altura de cada línea en el ancho del nombre, también entre dos puntos: con pocos tramos, la línea lo cruza en medio.
  const paso = x(1) - x(0);
  const alturaEn = (vs: Valores, px: number) => {
    const f = Math.min(vs.length - 1, Math.max(0, (px - x(0)) / paso));
    const i = Math.floor(f);
    const de = vs[i] ?? vs[centro]!;
    return y(de + ((vs[i + 1] ?? de) - de) * (f - i));
  };
  const cerca = (vs: Valores) => Array.from({ length: 9 }, (_, k) => alturaEn(vs, x(centro) + ((k - 4) / 4) * medio));
  const [arriba, abajo] = ahora[centro]! > previa[centro]! ? [ahora, previa] : [previa, ahora];
  const yArriba = Math.min(...cerca(arriba), ...cerca(abajo)) - 9;
  const yAbajo = Math.max(...cerca(arriba), ...cerca(abajo)) + 20;
  const [supAhora, infAhora] = [arriba === ahora, abajo === ahora];
  const out: Rotulo[] = [];
  if (yArriba > ARRIBA + 8) out.push({ texto: supAhora ? a : b, x: x(centro), y: yArriba, fuerte: supAhora });
  if (yAbajo < piso - 4) out.push({ texto: infAhora ? a : b, x: x(centro), y: yAbajo, fuerte: infAhora });
  return out.length === 2 ? out : null;
}
