/**
 * Reportes › Flujo de caja (rediseño del 28-dic-2026, pieza 12): con cuánto cierra cada mes, real y estimado, con el plan de la
 * persona. Sin plan, se crea aquí (`flujo/CrearPlan.tsx`); con él, se agregan, cambian y quitan sus líneas.
 *
 * Las cifras las arma el servidor (`worker/lecturas/flujo.ts`) con las reglas de la app. Aquí se elige el mes, que va en la
 * dirección (Atrás y recargar lo conservan), y se pinta: con cuánto termina ese mes, la gráfica de cierres, el mes paso a
 * paso, sus ingresos y sus gastos por líneas, las gráficas y la tabla mes a mes. Las piezas de las líneas, su detalle y las
 * gráficas de ahorro y de gastos por revisar viven en `flujo/`, igual que las hojas que cambian el plan.
 *
 * Lo real va lleno y lo que falta, a media tinta y con su texto: el color nunca lo dice solo. Ámbar: algo que se pasó o que
 * no alcanza.
 */
import { useCallback, useEffect, useState, type ReactNode } from "react";
import { CalendarRange, ChevronLeft, ChevronRight, Plus, RotateCcw } from "lucide-react";
import { locale, localeNumeros, texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tFlujo as tf } from "../i18n/areas/flujo";
import { conTexto, tLinea as tl } from "../i18n/areas/flujo-linea";
import { tPlan as tp } from "../i18n/areas/flujo-plan";
import { tReportes as tr } from "../i18n/areas/reportes";
import type { Fila, FilaLinea, FlujoDeCaja as Datos, MesDelFlujo } from "../../worker/lecturas/flujo";
import { round2 } from "../../../../shared-core/src/logic/types";
import { getJson } from "./api";
import { CifraPrincipal } from "./Cifra";
import { HojaAgregarLinea } from "./flujo/AgregarLinea";
import { HojaConfirmar, HojaMeses } from "./flujo/AjustesDelPlan";
import { HojaDeCalculo } from "./flujo/CalculoLinea";
import { CrearPlan } from "./flujo/CrearPlan";
import { DetalleLinea } from "./flujo/DetalleLinea";
import { MetasYTarjetas, PrestamosDelMes } from "./flujo/ExtrasDelMes";
import { AhorroMensual, GastosPorRevisar } from "./flujo/Graficas";
import { comoVa, filasDe, Lineas, nombreFila, NotaDeMonedas, SinHistoria, total } from "./flujo/Lineas";
import { HojaOtros } from "./flujo/OtrosDelMes";
import { conHuecos, conMayuscula, Deslizable, Dinero, Disco, enEspanol, mesCorto, nombreDelMes, nombreMes, redondo, Redondo } from "./flujo/piezas";
import { money, named } from "./format";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { capaDe, escribirDireccion, nav, usePaso, type Direccion, type Sec } from "./navegacion";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import "./flujo.css";

export { comoVa };

const t = texts();
const tc = deArea(TEXTOS);

// ─── Lo que se lee de los datos ────────────────────────────────────────────────────────────────────────────────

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

/** Las filas de la tabla: una por categoría con algo en algún mes, en el orden de lo que suman. */
export function filasDeLaTabla(meses: readonly MesDelFlujo[], lado: "ingresos" | "gastos" = "gastos"): Fila[] {
  const filas = new Map<string, { fila: Fila; suma: number; algo: boolean }>();
  for (const m of meses) {
    for (const fila of filasDe(m, lado)) {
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

// ─── Nombres ───────────────────────────────────────────────────────────────────────────────────────────────────

/** «soles» en español; en los demás idiomas el código, que no se declina dentro de la frase. */
function nombreDivisa(divisa: string): string {
  if (!enEspanol()) return divisa;
  return new Intl.NumberFormat(locale(), { style: "currency", currency: divisa, currencyDisplay: "name" }).formatToParts(2).find((p) => p.type === "currency")?.value ?? divisa;
}

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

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
  const porFila = (lado: "ingresos" | "gastos") =>
    filasDeLaTabla(meses, lado).map((f) =>
      fila(
        `${lado}:${f.id}`,
        <span className="flu-nom">
          <Disco de={f} />
          {nombreFila(f, lado)}
        </span>,
        (m) => {
          const suya = filasDe(m, lado).find((x) => x.id === f.id);
          return suya ? total(suya) : 0;
        },
      ),
    );
  /** Una fila por préstamo con fecha: sin ella, sus filas no sumarían el total. */
  const dePrestamos = (sentido: "lePreste" | "mePresto") =>
    [...new Map(meses.flatMap((m) => m.prestamos.filter((p) => p.sentido === sentido && p.fecha !== null)).map((p) => [p.id, p])).values()].map((p) =>
      fila(`prestamo:${p.id}`, conTexto(sentido === "lePreste" ? tp.prestamo.teDevuelve : tp.prestamo.aPersona, named(p.persona)), (m) => m.prestamos.find((x) => x.id === p.id && x.fecha !== null)?.importe ?? 0),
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
        {porFila("ingresos")}
        {dePrestamos("lePreste")}
        {fila("gastos", tr.gastos, sale, "gru")}
        {porFila("gastos")}
        {dePrestamos("mePresto")}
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

/** Lo que se dice cuando la nube no deja leer el plan: no es un error, y tampoco «no hay plan», que se crea aquí mismo. */
export const SIN_PERMISO = { titulo: tf.noDisponible, texto: tf.noDisponibleTexto };

/** El rótulo de la cifra de arriba: con cuánto termina el mes; sin cuentas en el saldo, lo que queda o falta (`netLabel`). */
export function rotuloDelMes(m: MesDelFlujo, hoy: string): string {
  if (m.cierra !== null) return tf.termina[m.tipo];
  const n = tl.neto;
  const falta = queda(m) < 0;
  if (m.tipo === "hoy") return falta ? n.hoyFalta : n.hoyQueda;
  return conTexto(m.tipo === "real" ? (falta ? n.falto : n.quedo) : falta ? n.falta : n.queda, nombreDelMes(m.mes, hoy));
}

/** El mes elegido y con cuánto termina, como abre el iPhone. El «?» explica la cifra que se ve. */
function CifraDelMes({ data, elegido, onElegir }: { data: Datos; elegido: MesDelFlujo; onElegir: (m: MesDelFlujo) => void }) {
  const { meses, divisa, hoy } = data;
  const i = meses.indexOf(elegido);
  const [antes, despues] = [meses[i - 1], meses[i + 1]];
  const ayuda = elegido.cierra === null ? tl.ayudaNeto : elegido.tipo === "hoy" ? tl.ayudaHoy : tl.ayudaMes;
  return (
    <div className="flu-frase">
      <div className="flu-paso">
        <button type="button" className="ib" disabled={!antes} aria-label={tl.mesAnterior} onClick={() => antes && onElegir(antes)}>
          <ChevronLeft aria-hidden={true} focusable={false} />
        </button>
        <b aria-live="polite">{conMayuscula(nombreMes(elegido.mes, true))}</b>
        <button type="button" className="ib" disabled={!despues} aria-label={tl.mesSiguiente} onClick={() => despues && onElegir(despues)}>
          <ChevronRight aria-hidden={true} focusable={false} />
        </button>
        {elegido.tipo === "real" ? null : <span className={`flu-pil${elegido.tipo === "hoy" ? "" : " e"}`}>{elegido.tipo === "hoy" ? tf.esteMes : tf.estimado}</span>}
      </div>
      <CifraPrincipal
        rotulo={rotuloDelMes(elegido, hoy)}
        explica={[ayuda]}
        debajo={
          <p className="flu-sub">
            {tf.sub} {data.saldo_hoy === null ? null : conHuecos(tf.hoyTienes, <Dinero importe={data.saldo_hoy} divisa={divisa} />)}
          </p>
        }
      >
        {elegido.tipo === "real" ? null : <span className="flu-aprox">≈</span>}
        <Monto importe={elegido.cierra ?? Math.abs(queda(elegido))} divisa={divisa} tam="hero" className="amt-s" />
      </CifraPrincipal>
    </div>
  );
}

// ─── La pantalla ───────────────────────────────────────────────────────────────────────────────────────────────

export function FlujoDeCaja({ dir, home, refresco }: { dir: Direccion; home: Sec; refresco: number }) {
  const [data, setData] = useState<Datos | null>(null);
  const [error, setError] = useState(false);
  const [pedir] = useState(ultimoPedido);
  const paso = usePaso();
  const [abierta, calculo, quitando, agregando, otros, viendoMeses, reiniciando] = ["flujo-linea", "flujo-calculo", "flujo-quitar", "flujo-agregar", "flujo-otros", "flujo-meses", "flujo-reiniciar"].map((x) => capaDe(paso, x));
  /** Sube con cada cambio del plan: el detalle abierto vuelve a pedir lo suyo. */
  const [version, setVersion] = useState(0);
  const load = useCallback(() => {
    setError(false);
    return pedir(getJson<Datos>("/api/flujo-de-caja"), setData, () => setError(true));
  }, [pedir]);
  useEffect(() => load(), [refresco, version, load]);
  const cambio = () => setVersion((n) => n + 1);
  const listo = () => {
    cambio();
    nav().cerrar();
  };

  if (!data) return error ? <NoCargo onRetry={load} /> : <Skeleton />;
  const elegido = data.hay_plan ? mesElegido(data.meses, dir.q.mes) : undefined;
  if (!elegido) {
    return (
      <>
        {error ? <Desactualizado onRetry={load} /> : null}
        {data.disponible ? (
          <CrearPlan refresco={refresco} onCreado={cambio} />
        ) : (
          <section className="cd">
            <Vacio estado="ayuda" {...SIN_PERMISO} />
          </section>
        )}
      </>
    );
  }

  const { meses, divisa } = data;
  const elegir = (m: MesDelFlujo) => nav().ir(escribirDireccion({ sec: "reportes", q: { ...dir.q, mes: m.tipo === "hoy" ? undefined : m.mes.slice(0, 7) } }, home), { reemplazar: true, texto: nav().paso().texto });
  const abrir = (l: FilaLinea) => nav().abrir({ tipo: "flujo-linea", id: l.id, mes: elegido.mes });
  const agregar = (lado: "ingresos" | "gastos") => (
    <button type="button" className="flu-mas" onClick={() => nav().abrir({ tipo: "flujo-agregar", lado })}>
      <Plus size={18} aria-hidden={true} focusable={false} />
      {tp.agregar.titulo}
    </button>
  );
  // Atrás puede traer el detalle de una línea que se quitó.
  const enElPlan = new Set(meses.flatMap((m) => [...m.ingresos, ...m.gastos]).flatMap((f) => (f.lineas ?? []).map((l) => l.id)));
  const verOtros = (lado: "ingresos" | "gastos") => () => nav().abrir({ tipo: "flujo-otros", lado });
  const ultimo = meses[meses.length - 1]!;
  const ajustado = masAjustado(meses);
  const alcanza = ajustado !== null && queda(ajustado) >= 0;
  return (
    <>
      {error ? <Desactualizado onRetry={load} /> : null}
      <CifraDelMes data={data} elegido={elegido} onElegir={elegir} />
      {ultimo.cierra === null ? <p className="flu-sub">{tf.sinSaldo}</p> : null}
      <section className="cd flu-cd">
        <header>
          <h2>{tf.cierres}</h2>
          <p className="flu-ley lin" aria-hidden="true">
            <span>{tf.real}</span>
            <span className="e">{tf.estimado}</span>
          </p>
        </header>
        {ultimo.cierra === null ? null : (
          <p className="flu-kpi">
            <small>{conTexto(tl.saldoAFin, nombreDelMes(ultimo.mes, data.hoy))}</small>
            <span>
              {ultimo.tipo === "real" ? "" : "≈ "}
              <Monto importe={ultimo.cierra} divisa={divisa} tam="media" className="amt-s" />
            </span>
          </p>
        )}
        <Cierres meses={meses} elegido={elegido} divisa={divisa} onElegir={elegir} />
      </section>
      <div className="flu-dos">
        <div className="flu-col">
          <section className="cd flu-cd" aria-live="polite">
            <header>
              <h2>{conMayuscula(nombreDelMes(elegido.mes, data.hoy))}</h2>
              {elegido.tipo === "real" ? null : <span className={`flu-pil${elegido.tipo === "hoy" ? "" : " e"}`}>{elegido.tipo === "hoy" ? tf.esteMes : tf.estimado}</span>}
            </header>
            <PasoAPaso m={elegido} divisa={divisa} />
            {elegido.tipo === "hoy" && data.llevas !== null ? <p className="flu-pie">{tf.llevas.replace("%d", new Intl.NumberFormat(localeNumeros()).format(data.llevas))}</p> : null}
          </section>
          <section className="cd flu-cd">
            <header>
              <h2>{tl.ingresos}</h2>
              <Monto importe={entra(elegido)} divisa={divisa} className="amt-s" />
            </header>
            <Lineas m={elegido} lado="ingresos" divisa={divisa} onAbrir={abrir} onOtros={verOtros("ingresos")} />
            <PrestamosDelMes m={elegido} lado="ingresos" divisa={divisa} />
            {agregar("ingresos")}
          </section>
          <AhorroMensual meses={meses} elegido={elegido} divisa={divisa} hoy={data.hoy} onElegir={elegir} />
          <GastosPorRevisar meses={meses} divisa={divisa} hoy={data.hoy} onAbrir={abrir} />
        </div>
        <section className="cd flu-cd">
          <header>
            <h2>{tl.gastos}</h2>
            <small>{elegido.tipo === "real" ? tf.enQueSalio : elegido.tipo === "hoy" ? tf.realYEstimado : tf.loQueSaldria}</small>
            <Monto importe={sale(elegido)} divisa={divisa} className="amt-s" />
          </header>
          {elegido.tipo === "hoy" && data.prediccion_desde ? <SinHistoria desde={data.prediccion_desde} /> : null}
          <p className="flu-sub flu-pista-t">{tl.pista}</p>
          <Lineas m={elegido} lado="gastos" divisa={divisa} onAbrir={abrir} onOtros={verOtros("gastos")} />
          <PrestamosDelMes m={elegido} lado="gastos" divisa={divisa} />
          {agregar("gastos")}
          {elegido.tipo === "hoy" ? (
            <p className="flu-ley">
              <span>{tf.real}</span>
              <span className="f">{tf.faltaSalir}</span>
              <span className="p">{tf.planeaste}</span>
            </p>
          ) : null}
          {elegido.convertidos ? <NotaDeMonedas c={elegido.convertidos} m={elegido} /> : null}
          <MetasYTarjetas m={elegido} divisa={divisa} />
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
      <div className="flu-ajustes">
        <button type="button" className="btn-s" onClick={() => nav().abrir({ tipo: "flujo-meses" })}>
          <CalendarRange aria-hidden={true} focusable={false} />
          {tp.meses.titulo}
        </button>
        <button type="button" className="btn-s" onClick={() => nav().abrir({ tipo: "flujo-reiniciar" })}>
          <RotateCcw aria-hidden={true} focusable={false} />
          {tp.reiniciar.boton}
        </button>
      </div>
      {ultimo.cierra === null || data.prestamos_leidos ? null : <p className="flu-sub flu-prestamos">{tf.prestamos}</p>}
      {data.aproximado ? <p className="note-y">{t.est.aproximado}</p> : null}
      {data.sin_convertir > 0 ? <p className="note-y">{tc.movSinConvertir(data.sin_convertir)}</p> : null}
      {data.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      {abierta?.id && abierta.mes && enElPlan.has(abierta.id) ? <DetalleLinea key={abierta.clave} linea={abierta.id} mes={abierta.mes} meses={meses.map((m) => m.mes)} refresco={`${refresco}-${version}`} onClose={() => nav().cerrar()} /> : null}
      {calculo?.id && calculo.mes ? <HojaDeCalculo key={calculo.clave} linea={calculo.id} mes={calculo.mes} onListo={listo} onCerrar={() => nav().cerrar()} /> : null}
      {quitando?.id ? (
        <HojaConfirmar
          titulo={tp.quitar.boton}
          pregunta={tp.quitar.pregunta}
          si={tp.quitar.si}
          ruta="/api/flujo-de-caja/linea/borrar"
          cuerpo={{ linea: quitando.id.replace(/^l:/, "") }}
          onCerrar={() => nav().cerrar()}
          onListo={() => {
            // Se cierran las dos: la pregunta y el detalle de la línea que ya no está.
            cambio();
            nav().ir(paso.url, { reemplazar: true });
          }}
        />
      ) : null}
      {agregando ? <HojaAgregarLinea key={agregando.clave} ingreso={agregando.lado === "ingresos"} onListo={listo} onCerrar={() => nav().cerrar()} /> : null}
      {otros ? <HojaOtros m={elegido} lado={otros.lado === "ingresos" ? "ingresos" : "gastos"} divisa={divisa} hoy={data.hoy} onCambio={cambio} onCerrar={() => nav().cerrar()} /> : null}
      {viendoMeses ? <HojaMeses {...data.horizonte} onListo={listo} onCerrar={() => nav().cerrar()} /> : null}
      {reiniciando ? <HojaConfirmar titulo={tp.reiniciar.boton} pregunta={tp.reiniciar.pregunta} si={tp.reiniciar.boton} ruta="/api/flujo-de-caja/reiniciar" cuerpo={{}} onListo={listo} onCerrar={() => nav().cerrar()} /> : null}
    </>
  );
}
