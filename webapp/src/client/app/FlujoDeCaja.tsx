/**
 * Reportes › Flujo de caja (rediseño del 28-dic-2026, pieza 12): con cuánto cierra cada mes, real y estimado, con el plan
 * que la persona hizo en su iPhone. Solo consulta: el plan se crea y se cambia en el teléfono.
 *
 * Las cifras las arma el servidor (`worker/lecturas/flujo.ts`) con las reglas de la app. Aquí se elige el mes, que va en la
 * dirección (Atrás y recargar lo conservan), y se pinta: la frase de arriba, la gráfica de cierres, el mes paso a paso, sus
 * categorías y la tabla mes a mes.
 *
 * Lo real va lleno y lo que falta, a media tinta y con su texto: el color nunca lo dice solo. Ámbar: algo que se pasó o que
 * no alcanza.
 */
import { Fragment, useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import { locale, localeNumeros, texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tFlujo as tf } from "../i18n/areas/flujo";
import { tReportes as tr } from "../i18n/areas/reportes";
import type { Fila, FlujoDeCaja as Datos, MesDelFlujo } from "../../worker/lecturas/flujo";
import { round2 } from "../../../../shared-core/src/logic/types";
import { getJson } from "./api";
import { money, moneyParts } from "./format";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { escribirDireccion, nav, type Direccion, type Sec } from "./navegacion";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import { colorSeguro, iconoLucide } from "./simbolos";
import "./flujo.css";

const t = texts();
const tc = deArea(TEXTOS);

// ─── Lo que se lee de los datos ────────────────────────────────────────────────────────────────────────────────

const total = (f: Pick<Fila, "real" | "falta">) => round2(f.real + f.falta);
export const entra = (m: MesDelFlujo) => round2(m.entro + m.falta_entrar);
export const sale = (m: MesDelFlujo) => round2(m.salio + m.falta_salir);
/** Lo que queda del mes: lo que entra menos lo que sale. */
export const queda = (m: MesDelFlujo) => round2(entra(m) - sale(m));

/** El mes que se mira: el de la dirección si está en el plan; si no, el de hoy. */
export function mesElegido(meses: readonly MesDelFlujo[], pedido: string | undefined): MesDelFlujo | undefined {
  return meses.find((m) => m.mes.slice(0, 7) === pedido) ?? meses.find((m) => m.tipo === "hoy") ?? meses[0];
}

/** De hoy en adelante, el mes con menos aire. */
export function masAjustado(meses: readonly MesDelFlujo[]): MesDelFlujo | null {
  return meses.filter((m) => m.tipo !== "real").reduce<MesDelFlujo | null>((a, m) => (a === null || queda(m) < queda(a) ? m : a), null);
}

/** Las filas de gastos de un mes, con «Gastos no considerados» al final si la persona los ve en su plan. */
export function gastosDe(m: MesDelFlujo): Fila[] {
  return m.otros_gastos ? [...m.gastos, m.otros_gastos] : m.gastos;
}

/** Las filas de la tabla: una por categoría con algo en algún mes, en el orden de lo que suman. */
export function filasDeLaTabla(meses: readonly MesDelFlujo[]): Fila[] {
  const filas = new Map<string, { fila: Fila; suma: number; algo: boolean }>();
  for (const m of meses) {
    for (const fila of gastosDe(m)) {
      const f = filas.get(fila.id) ?? { fila, suma: 0, algo: false };
      filas.set(fila.id, { fila, suma: f.suma + total(fila), algo: f.algo || total(fila) !== 0 });
    }
  }
  return [...filas.values()]
    .filter((f) => f.algo)
    .sort((a, b) => Number(a.fila.id === "otros") - Number(b.fila.id === "otros") || b.suma - a.suma)
    .map((f) => f.fila);
}

export interface Paso {
  clave: "empieza" | "entro" | "falta_entrar" | "salio" | "falta_salir" | "movio" | "cierra";
  /** Con el signo con que se lee. */
  importe: number;
  /** Dónde va su barra: de aquí a aquí, en dinero. */
  de: number;
  a: number;
}

/** El mes paso a paso. Cada barra empieza donde terminó la anterior; lo que va en cero no ocupa renglón. */
export function cascada(m: MesDelFlujo): Paso[] {
  let va = m.empieza ?? 0;
  const mueve = (clave: Paso["clave"], importe: number): Paso => {
    const de = va;
    va = round2(va + importe);
    return { clave, importe, de, a: va };
  };
  const pasos = [
    mueve("entro", m.entro),
    mueve("falta_entrar", m.falta_entrar),
    mueve("salio", -m.salio),
    mueve("falta_salir", -m.falta_salir),
    mueve("movio", round2(m.movio.reduce((a, x) => a + x.importe, 0))),
  ].filter((p) => p.importe !== 0);
  if (m.empieza === null || m.cierra === null) return pasos;
  return [{ clave: "empieza", importe: m.empieza, de: 0, a: m.empieza }, ...pasos, { clave: "cierra", importe: m.cierra, de: 0, a: m.cierra }];
}

/** Cómo va una categoría este mes contra lo planeado. `null` si no está en el plan. */
export function comoVa(f: Fila): { como: "pasaste" | "faltan" | "justo" | "quedan"; importe: number } | null {
  if (f.plan === null) return null;
  const dif = round2(total(f) - f.plan);
  if (dif > 0.5) return { como: "pasaste", importe: dif };
  if (f.falta > 0) return { como: "faltan", importe: f.falta };
  return dif > -0.5 ? { como: "justo", importe: 0 } : { como: "quedan", importe: -dif };
}

// ─── Nombres ───────────────────────────────────────────────────────────────────────────────────────────────────

const fecha = (mes: string) => new Date(Number(mes.slice(0, 4)), Number(mes.slice(5, 7)) - 1, 1);
const conMayuscula = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);
const enEspanol = () => locale().startsWith("es");
/** «mayo», o «mayo de 2027» si se pide el año. En español, siempre en minúscula: `Intl` escribe «Mayo» en es-PE. */
function nombreMes(mes: string, conAnio = false): string {
  const s = new Intl.DateTimeFormat(locale(), { month: "long", ...(conAnio ? { year: "numeric" } : {}) }).format(fecha(mes));
  return enEspanol() ? s.toLocaleLowerCase(locale()) : s;
}
/** «soles» en español; en los demás idiomas el código, que no se declina dentro de la frase. */
function nombreDivisa(divisa: string): string {
  if (!enEspanol()) return divisa;
  return new Intl.NumberFormat(locale(), { style: "currency", currency: divisa, currencyDisplay: "name" }).formatToParts(2).find((p) => p.type === "currency")?.value ?? divisa;
}
const mesCorto = (mes: string) => new Intl.DateTimeFormat(locale(), { month: "short", year: "2-digit" }).format(fecha(mes));
const nombreFila = (f: Fila) => f.nombre ?? (f.id === "otros" ? tf.otros : tr.sinCategoria);

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

/** Una plantilla («%1$@», «%2$@» o «%@») con piezas dentro. */
function conHuecos(plantilla: string, ...piezas: ReactNode[]): ReactNode {
  return plantilla.split(/(%\d\$@|%@)/).map((x, i) => <Fragment key={i}>{/^%(\d\$)?@$/.test(x) ? piezas[x === "%@" ? 0 : Number(x[1]) - 1] : x}</Fragment>);
}

/** Un importe sin decimales. `sinDivisa`: solo la cifra, para la tabla y las cápsulas, que ya dicen la divisa. */
function redondo(importe: number, divisa: string, o: { signo?: boolean; sinDivisa?: boolean } = {}): string {
  const p = moneyParts(Math.round(importe), divisa, { sign: o.signo });
  if (!p) return "—";
  return o.sinDivisa ? p.signo + p.entero : p.antes + p.signo + p.entero;
}
const Redondo = ({ importe, divisa }: { importe: number; divisa: string }) => <span className="amt-s flu-red">{redondo(importe, divisa)}</span>;

function Disco({ fila }: { fila: Fila }) {
  const Icono = iconoLucide(fila.icono);
  return (
    <span className="circ flu-disco" style={{ background: colorSeguro(fila.color, "var(--ant)") }} aria-hidden="true">
      <Icono size={15} strokeWidth={2.2} aria-hidden={true} focusable={false} />
    </span>
  );
}

/** Lo que se desliza a lo ancho, con el mes elegido a la vista (`.sel`): con muchos meses, el de hoy quedaba fuera. */
function Deslizable({ mes, children }: { mes: string; children: ReactNode }) {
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

const ALTO = 190;
const ANCHO = 1000;

/**
 * La línea de cierres y, debajo, una cápsula por mes con lo que queda. El dibujo se estira con la tarjeta; los puntos y las
 * cifras van en HTML para que no se deformen. Lo que lee un lector de pantalla son las cápsulas.
 */
function Cierres({ meses, elegido, divisa, onElegir }: { meses: readonly MesDelFlujo[]; elegido: MesDelFlujo; divisa: string; onElegir: (m: MesDelFlujo) => void }) {
  const cierres = meses.map((m) => m.cierra ?? 0);
  const conSaldo = meses.some((m) => m.cierra !== null);
  const [lo, hi] = [Math.min(...cierres, 0), Math.max(...cierres, 0)];
  const rango = hi - lo || 1;
  const x = (i: number) => (ANCHO * (i + 0.5)) / meses.length;
  // Arriba queda sitio para la cifra; abajo, para el punto.
  const y = (v: number) => 34 + ((hi - v) / rango) * (ALTO - 34 - 12);
  const linea = (de: number, a: number) => cierres.slice(de, a + 1).map((v, j) => `${j ? "L" : "M"}${x(de + j).toFixed(1)} ${y(v).toFixed(1)}`).join("");
  const hoy = Math.max(0, meses.findIndex((m) => m.tipo === "hoy"));
  const ultimo = meses.length - 1;
  const columnas = { gridTemplateColumns: `repeat(${meses.length}, minmax(0, 1fr))` };
  return (
    <Deslizable mes={elegido.mes}>
      <div style={{ minWidth: Math.max(0, meses.length * 85) }}>
        {conSaldo ? (
          <div className="flu-graf" style={{ height: ALTO }} aria-hidden="true">
            <svg viewBox={`0 0 ${ANCHO} ${ALTO}`} preserveAspectRatio="none" focusable="false">
              <path className="flu-cero" d={`M0 ${y(0)}H${ANCHO}`} />
              <path className="flu-area" d={`${linea(0, ultimo)}L${x(ultimo)} ${y(0)}L${x(0)} ${y(0)}Z`} />
              <path className="flu-linea est" d={linea(hoy, ultimo)} />
              <path className="flu-linea" d={linea(0, hoy)} />
            </svg>
            <div className="flu-cols" style={columnas}>
              {meses.map((m, i) => (
                <button key={m.mes} type="button" tabIndex={-1} className={m === elegido ? "sel" : undefined} onClick={() => onElegir(m)}>
                  <i className={m.tipo === "estimado" ? "est" : undefined} style={{ top: y(cierres[i]!) }} />
                  <span className="amt-s" style={{ top: y(cierres[i]!) - 30 }}>
                    {redondo(cierres[i]!, divisa, { sinDivisa: true })}
                  </span>
                </button>
              ))}
            </div>
          </div>
        ) : null}
        <div className="flu-caps" style={columnas} role="group" aria-label={tf.mesAMes}>
          {meses.map((m) => (
            <button key={m.mes} type="button" aria-pressed={m === elegido} onClick={() => onElegir(m)}>
              <span>{mesCorto(m.mes)}</span>
              <b className="amt-s">{redondo(queda(m), divisa, { signo: true, sinDivisa: true })}</b>
              <span className="solo-lectores">
                {m.tipo === "estimado" ? `${tf.aprox}. ` : ""}
                {m.cierra === null ? "" : `${tf.termina[m.tipo]} ${money(m.cierra, divisa)}`}
              </span>
            </button>
          ))}
        </div>
      </div>
    </Deslizable>
  );
}

function PasoAPaso({ m, divisa }: { m: MesDelFlujo; divisa: string }) {
  const pasos = cascada(m);
  const lo = Math.min(0, ...pasos.flatMap((p) => [p.de, p.a]));
  const rango = Math.max(0, ...pasos.flatMap((p) => [p.de, p.a])) - lo || 1;
  const rotulo = (p: Paso): { texto: string; nota?: string } => {
    switch (p.clave) {
      case "empieza":
        return { texto: tf.empieza[m.tipo] };
      case "entro":
        return { texto: tf.entro[m.tipo] };
      case "falta_entrar":
        return m.tipo === "estimado" ? { texto: tf.entro.estimado } : { texto: tf.faltaEntrar, nota: tf.aprox };
      case "salio":
        return { texto: tf.salio[m.tipo] };
      case "falta_salir":
        return m.tipo === "estimado" ? { texto: tf.salio.estimado } : { texto: tf.faltaSalir, nota: tf.aprox };
      case "movio":
        return { texto: m.movio.length === 1 ? tf.motivos[m.movio[0]!.motivo] : tf.varios };
      case "cierra":
        return { texto: tf.termina[m.tipo] };
    }
  };
  return (
    <div className="flu-casc">
      {pasos.map((p) => {
        const { texto, nota } = rotulo(p);
        const base = p.clave === "empieza" || p.clave === "cierra";
        return (
          <div key={p.clave} className={`${p.clave}${p.clave.startsWith("falta") ? " est" : ""}`}>
            <span>
              {texto}
              {nota ? <small>{nota}</small> : null}
              {p.clave === "movio" && m.movio.length > 1
                ? m.movio.map((x) => (
                    <small key={x.motivo}>
                      {tf.motivos[x.motivo]}: <span className="amt-s flu-red">{money(x.importe, divisa, { sign: true })}</span>
                    </small>
                  ))
                : null}
            </span>
            <span className="flu-pista" aria-hidden="true">
              <i style={{ left: `${((Math.min(p.de, p.a) - lo) / rango) * 100}%`, width: `${Math.max(0.6, (Math.abs(p.a - p.de) / rango) * 100)}%` }} />
            </span>
            <Monto importe={p.importe} divisa={divisa} signo={!base} className="amt-s" />
          </div>
        );
      })}
    </div>
  );
}

function PorCategoria({ m, divisa }: { m: MesDelFlujo; divisa: string }) {
  const esHoy = m.tipo === "hoy";
  const filas = gastosDe(m)
    .filter((f) => total(f) !== 0 || (esHoy && (f.plan ?? 0) > 0))
    .sort((a, b) => total(b) - total(a));
  const max = Math.max(1, ...filas.map((f) => Math.max(total(f), esHoy ? (f.plan ?? 0) : 0)));
  const ancho = (v: number) => `${(Math.max(0, v) / max) * 100}%`;
  if (filas.length === 0) return <p className="flu-nada">{tr.sinDatos}</p>;
  return (
    <>
      <ul className="flu-rp">
        {filas.map((f) => {
          const va = esHoy ? comoVa(f) : null;
          const dinero = va ? <span className="amt-s flu-red">{money(va.importe, divisa)}</span> : null;
          return (
            <li key={f.id}>
              <Disco fila={f} />
              <b>{nombreFila(f)}</b>
              <small className={va?.como === "pasaste" ? "paso" : undefined}>
                {m.tipo === "estimado"
                  ? tf.estimado
                  : va === null
                    ? esHoy && f.falta > 0
                      ? conHuecos(tf.faltan, <span className="amt-s flu-red">{money(f.falta, divisa)}</span>)
                      : null
                    : va.como === "justo"
                      ? tf.justo
                      : conHuecos(va.como === "pasaste" ? tf.tePasaste : va.como === "faltan" ? tf.faltan : tf.teQuedan, dinero)}
              </small>
              <Monto importe={esHoy ? f.real : total(f)} divisa={divisa} className="amt-s" />
              <span className="flu-barra" aria-hidden="true">
                <i style={{ width: ancho(f.real) }} />
                {f.falta > 0 ? <i className="f" style={{ width: ancho(f.falta) }} /> : null}
                {esHoy && f.plan ? <s style={{ left: ancho(f.plan) }} /> : null}
              </span>
            </li>
          );
        })}
      </ul>
      {esHoy ? (
        <p className="flu-ley">
          <span>{tf.real}</span>
          <span className="f">{tf.faltaSalir}</span>
          <span className="p">{tf.planeaste}</span>
        </p>
      ) : null}
    </>
  );
}

function MesAMes({ meses, elegido, divisa, onElegir }: { meses: readonly MesDelFlujo[]; elegido: MesDelFlujo; divisa: string; onElegir: (m: MesDelFlujo) => void }) {
  const clase = (m: MesDelFlujo, v = 0) => [m.tipo === "estimado" ? "est" : "", m === elegido ? "sel" : "", v < -0.5 ? "neg" : ""].filter(Boolean).join(" ") || undefined;
  const fila = (clave: string, rotulo: ReactNode, de: (m: MesDelFlujo) => number | null, cls?: string) => (
    <tr key={clave} className={cls}>
      <th scope="row">{rotulo}</th>
      {meses.map((m) => {
        const v = de(m);
        return (
          <td key={m.mes} className={clase(m, v ?? 0)}>
            {v === null ? "—" : <span className="amt-s">{redondo(v, divisa, { sinDivisa: true })}</span>}
          </td>
        );
      })}
    </tr>
  );
  return (
    <table className="flu-tabla">
      <thead>
        <tr>
          <th scope="col">{tf.linea}</th>
          {meses.map((m) => (
            <th key={m.mes} scope="col" className={clase(m)}>
              <button type="button" aria-pressed={m === elegido} onClick={() => onElegir(m)}>
                {mesCorto(m.mes)}
                {m.tipo === "real" ? null : <small>{m.tipo === "hoy" ? tf.hoy : tf.est}</small>}
              </button>
            </th>
          ))}
        </tr>
      </thead>
      <tbody>
        {fila("ingresos", tr.ingresos, entra, "gru")}
        {fila("gastos", tr.gastos, sale, "gru")}
        {filasDeLaTabla(meses).map((f) =>
          fila(
            f.id,
            <span className="flu-nom">
              <Disco fila={f} />
              {nombreFila(f)}
            </span>,
            (m) => {
              const suya = gastosDe(m).find((x) => x.id === f.id);
              return suya ? total(suya) : 0;
            },
          ),
        )}
        {fila("disponible", tf.disponible, queda, "gru")}
        {meses.some((m) => m.cierra !== null) ? fila("acumulado", tf.acumulado, (m) => m.cierra, "gru") : null}
      </tbody>
    </table>
  );
}

function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "30%" }} />
      <div className="skel" style={{ width: "55%", height: 30 }} />
      <div className="skel" />
      <div className="skel" />
    </div>
  );
}

/** Lo que se dice cuando no hay meses que enseñar: sin permiso para leer el plan no es un error, y tampoco «no hay plan». */
export const sinMeses = (d: Pick<Datos, "disponible">) =>
  d.disponible ? { titulo: tf.sinPlan, texto: tf.sinPlanTexto } : { titulo: tf.noDisponible, texto: tf.noDisponibleTexto };

// ─── La pantalla ───────────────────────────────────────────────────────────────────────────────────────────────

export function FlujoDeCaja({ dir, home, refresco }: { dir: Direccion; home: Sec; refresco: number }) {
  const [data, setData] = useState<Datos | null>(null);
  const [error, setError] = useState(false);
  const [pedir] = useState(ultimoPedido);
  const load = useCallback(() => {
    setError(false);
    return pedir(getJson<Datos>("/api/flujo-de-caja"), setData, () => setError(true));
  }, [pedir]);
  useEffect(() => load(), [refresco, load]);

  if (!data) return error ? <NoCargo onRetry={load} /> : <Skeleton />;
  const elegido = data.hay_plan ? mesElegido(data.meses, dir.q.mes) : undefined;
  if (!elegido) {
    return (
      <>
        {error ? <Desactualizado onRetry={load} /> : null}
        <section className="cd">
          <Vacio estado="ayuda" {...sinMeses(data)} />
        </section>
      </>
    );
  }

  const { meses, divisa } = data;
  const elegir = (m: MesDelFlujo) => nav().ir(escribirDireccion({ sec: "reportes", q: { ...dir.q, mes: m.tipo === "hoy" ? undefined : m.mes.slice(0, 7) } }, home), { reemplazar: true });
  const ultimo = meses[meses.length - 1]!;
  const ajustado = masAjustado(meses);
  const alcanza = ajustado !== null && queda(ajustado) >= 0;
  return (
    <>
      {error ? <Desactualizado onRetry={load} /> : null}
      {ultimo.cierra === null ? (
        <p className="flu-sub">{tf.sinSaldo}</p>
      ) : (
        <div className="flu-frase">
          <span>{conHuecos(tf.enMes, nombreMes(ultimo.mes))}</span>
          <p className="flu-hero">
            <span className="flu-aprox">≈</span>
            <Monto importe={ultimo.cierra} divisa={divisa} tam="hero" className="amt-s" />
          </p>
          <p className="flu-sub">
            {tf.sub} {data.saldo_hoy === null ? null : conHuecos(tf.hoyTienes, <span className="amt-s flu-red">{money(data.saldo_hoy, divisa)}</span>)}
          </p>
        </div>
      )}
      <section className="cd flu-cd">
        <header>
          <h2>{tf.cierres}</h2>
          <p className="flu-ley lin" aria-hidden="true">
            <span>{tf.real}</span>
            <span className="e">{tf.estimado}</span>
          </p>
        </header>
        <Cierres meses={meses} elegido={elegido} divisa={divisa} onElegir={elegir} />
      </section>
      <div className="flu-dos">
        <section className="cd flu-cd" aria-live="polite">
          <header>
            <h2>{conMayuscula(nombreMes(elegido.mes, elegido.mes.slice(0, 4) !== data.hoy.slice(0, 4)))}</h2>
            {elegido.tipo === "real" ? null : <span className={`flu-pil${elegido.tipo === "hoy" ? "" : " e"}`}>{elegido.tipo === "hoy" ? tf.esteMes : tf.estimado}</span>}
          </header>
          <PasoAPaso m={elegido} divisa={divisa} />
          {elegido.tipo === "hoy" && data.llevas !== null ? <p className="flu-pie">{tf.llevas.replace("%d", new Intl.NumberFormat(localeNumeros()).format(data.llevas))}</p> : null}
        </section>
        <section className="cd flu-cd">
          <header>
            <h2>{elegido.tipo === "real" ? tf.enQueSalio : elegido.tipo === "hoy" ? tf.realYEstimado : tf.loQueSaldria}</h2>
          </header>
          <PorCategoria m={elegido} divisa={divisa} />
        </section>
      </div>
      {ajustado ? (
        <GotaDice>
          <b>{alcanza ? tf.siempreQueda : tf.aVecesFalta}</b>{" "}
          {conHuecos(alcanza ? tf.masAjustado : tf.masAjustadoFalta, nombreMes(ajustado.mes), <Redondo importe={Math.abs(queda(ajustado))} divisa={divisa} />)}
        </GotaDice>
      ) : null}
      <section className="cd flu-cd">
        <header>
          <h2>{tf.mesAMes}</h2>
          <small>{conHuecos(tf.toca, nombreDivisa(divisa))}</small>
        </header>
        <Deslizable mes={elegido.mes}>
          <MesAMes meses={meses} elegido={elegido} divisa={divisa} onElegir={elegir} />
        </Deslizable>
      </section>
      {ultimo.cierra === null ? null : <p className="flu-sub flu-prestamos">{tf.prestamos}</p>}
      {data.aproximado ? <p className="note-y">{t.est.aproximado}</p> : null}
      {data.sin_convertir > 0 ? <p className="note-y">{tc.movSinConvertir(data.sin_convertir)}</p> : null}
      {data.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
    </>
  );
}
