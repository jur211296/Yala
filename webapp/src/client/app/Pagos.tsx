/**
 * Pagos planificados, mes a mes (lote 8 de la auditoría del 16-dic-2026; antes, lotes 2, 2b y 5).
 *
 * Como la app: un selector de mes, los filtros Todos, Recurrentes, Suscripciones e Ingresos, el calendario con sus marcas y su
 * leyenda, y la lista del mes con el estado de cada fecha (pagado, saltado, vencido, vence hoy, pendiente). Arriba, lo que
 * queda por pagar este mes y, debajo, lo pagado, lo vencido y lo que falta por cobrar. Los vencidos sin pagar van primero;
 * los pausados y los terminados, aparte. Cada pago se abre en su detalle (`/pagos/<id>`, `PagoDetalle.tsx`).
 *
 * Las fechas, los estados y los totales los calcula el servidor (`worker/lecturas/pagos.ts`) con las reglas de la app. El mes
 * y el filtro no van en la dirección: se recuerdan mientras la página siga abierta.
 *
 * Escritura directa, parte 5: «Nuevo pago», arriba, abre la hoja del pago (`HojaFormPago`); al crearlo se vuelve a pedir
 * el mes y se abre su detalle. Editar, pausar y borrar viven en el detalle. Marcar como pagado o saltar sigue en el iPhone.
 */
import "./pagos.css";
import { useEffect, useState, useSyncExternalStore } from "react";
import { ChevronLeft, ChevronRight, Plus } from "lucide-react";
import { locale, texts } from "../i18n";
import { tPagos as tp } from "../i18n/areas/pagos";
import type { FechaDePago, Filtro, MesDePagos, PagoFuera, Suscripcion } from "../../worker/lecturas/pagos";
import { getJson } from "./api";
import { simboloPorNombre, useCategorias, type Simbolo } from "./categorias";
import { CifraPrincipal } from "./Cifra";
import { alNavegar } from "./CuentaDetalle";
import { money, named } from "./format";
import { Monto } from "./Monto";
import { leerDireccion, nav, usePaso } from "./navegacion";
import { HojaFormPago, PagoDetalle } from "./PagoDetalle";
import "./formulario.css";
import { fechaLarga, PagosCalendario, textoEstado } from "./PagosCalendario";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";

const t = texts();
type Cats = ReturnType<typeof useCategorias>;

/** El mes y el filtro elegidos: sobreviven a que la pantalla se vuelva a montar (al volver a la pestaña). */
const recordado: { mes: string | null; filtro: Filtro } = { mes: null, filtro: "todos" };

const FILTROS: { id: Filtro; texto: () => string }[] = [
  { id: "todos", texto: () => tp.todos },
  { id: "recurrentes", texto: () => tp.recurrentes },
  { id: "suscripciones", texto: () => tp.suscripciones },
  { id: "ingresos", texto: () => tp.ingresos },
];

function rotuloMes(mes: string): string {
  const [y, m] = mes.split("-").map(Number) as [number, number];
  const s = new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, 1)));
  return s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);
}

function otroMes(mes: string, n: number): string {
  const [y, m] = mes.split("-").map(Number) as [number, number];
  const d = new Date(Date.UTC(y, m - 1 + n, 1));
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

function cuando(dias: number): string | null {
  if (dias === 0) return t.pag.hoy;
  if (dias === 1) return t.pag.manana;
  if (dias > 1) return t.pag.enDias(dias);
  return null;
}

export function freq(f: string, cada: number): string {
  if (cada > 1 && t.pag.unidades[f]) return t.pag.cada(cada, t.pag.unidades[f]!);
  return t.pag.frecuencia[f] ?? f;
}

const urlPago = (id: string) => `/pagos/${encodeURIComponent(id)}`;

function Circulo({ sim }: { sim: Simbolo }) {
  return (
    <span className="circ" style={{ background: sim.color }} aria-hidden="true">
      <sim.Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
    </span>
  );
}

function FilaFecha({ f, cats, conDia }: { f: FechaDePago; cats: Cats; conDia?: boolean }) {
  const ingreso = f.movimiento === "ingreso";
  const url = urlPago(f.id);
  const atenuada = f.estado === "pagado" || f.estado === "saltado" || f.estado === "pausado";
  const [importe, divisa] = f.pagado_con ? [f.pagado_con.importe, f.pagado_con.divisa] : [f.importe, f.divisa];
  return (
    <a className={`fila fila-btn pfila${atenuada ? " paid" : ""}${f.estado === "saltado" ? " saltada" : ""}`} href={url} onClick={alNavegar(url)}>
      <Circulo sim={simboloPorNombre(cats, f.categoria, { primero: "subcategoria" })} />
      <span className="fila-t">
        <b>{named(f.nombre)}</b>
        <span>{[conDia ? fechaLarga(f.dia) : null, freq(f.frecuencia, f.cada), f.categoria].filter(Boolean).join(" · ")}</span>
      </span>
      <span className="fila-a">
        <Monto importe={ingreso ? importe : -importe} divisa={divisa} signo={ingreso} className={`amt${ingreso ? " in" : ""}`} />
        <span className={`pest e-${f.estado}`}>{f.estado === "proximo" ? (cuando(f.en_dias) ?? textoEstado(f)) : textoEstado(f)}</span>
      </span>
    </a>
  );
}

function FilaFuera({ p, cats }: { p: PagoFuera; cats: Cats }) {
  const ingreso = p.movimiento === "ingreso";
  const url = urlPago(p.id);
  return (
    <a className="fila fila-btn paid pfila" href={url} onClick={alNavegar(url)}>
      <Circulo sim={simboloPorNombre(cats, p.categoria, { primero: "subcategoria" })} />
      <span className="fila-t">
        <b>{named(p.nombre)}</b>
        <span>{[freq(p.frecuencia, p.cada), p.categoria].filter(Boolean).join(" · ")}</span>
      </span>
      <span className="fila-a">
        <Monto importe={ingreso ? p.importe : -p.importe} divisa={p.divisa} signo={ingreso} className="amt" />
        <span className="pest e-saltado">{p.estado === "pausado" ? tp.pausado : tp.terminado}</span>
      </span>
    </a>
  );
}

function FilaSuscripcion({ s, divisa, cats, hoy }: { s: Suscripcion; divisa: string; cats: Cats; hoy: string }) {
  const url = urlPago(s.id);
  const proximo = s.proximo_cobro && s.proximo_cobro >= hoy ? s.proximo_cobro : null;
  return (
    <a className="fila fila-btn pfila" href={url} onClick={alNavegar(url)}>
      <Circulo sim={simboloPorNombre(cats, s.categoria, { primero: "subcategoria" })} />
      <span className="fila-t">
        <b>{named(s.nombre)}</b>
        <span>{[freq(s.frecuencia, s.cada), proximo ? t.pag.proximo(fechaLarga(proximo)) : null].filter(Boolean).join(" · ")}</span>
      </span>
      <span className="fila-a">
        <Monto importe={-s.importe} divisa={s.divisa} className="amt" />
        {s.divisa !== divisa && s.equivalente_mensual_en_divisa_preferida !== null ? (
          <small className="sub">≈ {money(s.equivalente_mensual_en_divisa_preferida, divisa)}</small>
        ) : null}
      </span>
    </a>
  );
}

/** Las fechas agrupadas por día, como la lista del iPhone. */
function PorDia({ fechas, cats }: { fechas: FechaDePago[]; cats: Cats }) {
  const grupos: { dia: string; en: number; items: FechaDePago[] }[] = [];
  for (const f of fechas) {
    const g = grupos[grupos.length - 1];
    if (g && g.dia === f.dia) g.items.push(f);
    else grupos.push({ dia: f.dia, en: f.en_dias, items: [f] });
  }
  return (
    <>
      {grupos.map((g) => (
        <div className="reg-dia" key={g.dia}>
          <div className="dia">
            <span>{[cuando(g.en), fechaLarga(g.dia)].filter(Boolean).join(" · ")}</span>
          </div>
          <div className="filas">
            {g.items.map((f) => (
              <FilaFecha key={`${f.id}-${f.dia}`} f={f} cats={cats} />
            ))}
          </div>
        </div>
      ))}
    </>
  );
}

const mqAncho = () => window.matchMedia("(min-width: 1100px)");
const seguirAncho = (f: () => void) => {
  const m = mqAncho();
  m.addEventListener("change", f);
  return () => m.removeEventListener("change", f);
};

export function Pagos() {
  const paso = usePaso();
  const { sec, id } = leerDireccion(paso.url, "pagos");
  const abierto = sec === "pagos" ? id : null;
  const ancho = useSyncExternalStore(seguirAncho, () => mqAncho().matches);
  const [mes, setMes] = useState<string | null>(recordado.mes);
  const [filtro, setFiltro] = useState<Filtro>(recordado.filtro);
  const [dia, setDia] = useState<string | null>(null);
  const [data, setData] = useState<MesDePagos | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const cats = useCategorias();

  useEffect(() => {
    recordado.mes = mes;
    recordado.filtro = filtro;
  }, [mes, filtro]);
  useEffect(() => {
    setError(false);
    return pedir(
      getJson<MesDePagos>(`/api/pagos/mes${mes ? `?mes=${mes}` : ""}`),
      (r) => setData(r),
      () => setError(true),
    );
  }, [mes, intento, pedir]);
  const reintentar = () => setIntento((n) => n + 1);
  const cerrar = () => nav().cerrar("/pagos");
  const [creando, setCreando] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);
  const alCambiar = (mensaje: string, borrado?: boolean) => {
    if (borrado) setAviso(mensaje);
    reintentar();
  };
  const detalle = (
    <>
      {abierto ? <PagoDetalle key={abierto} id={abierto} onClose={cerrar} alCambiar={alCambiar} /> : null}
      {creando ? (
        <HojaFormPago
          id={null}
          divisa={data?.divisa ?? "PEN"}
          onCerrar={() => setCreando(false)}
          onGuardado={(nuevo) => {
            setCreando(false);
            reintentar();
            nav().ir(`/pagos/${encodeURIComponent(nuevo)}`, { reemplazar: abierto !== null });
          }}
        />
      ) : null}
    </>
  );
  const nuevo = (
    <div className="pl-nuevo">
      <button className="btn-p" type="button" onClick={() => setCreando(true)}>
        <Plus aria-hidden={true} focusable={false} />
        {tp.form.nuevo}
      </button>
    </div>
  );
  const avisoBorrado = aviso ? (
    <p className="pl-aviso" role="status">
      {aviso}
    </p>
  ) : null;

  if (!data) {
    if (error) return <NoCargo onRetry={reintentar} />;
    return (
      <div className="cd" aria-busy="true">
        <div className="skel" style={{ width: "30%" }} />
        <div className="skel" style={{ width: "55%", height: 30 }} />
        <div className="skel" />
      </div>
    );
  }

  if (!data.hay_pagos) {
    return (
      <>
        {nuevo}
        {avisoBorrado}
        <div className="cd pag-vacio">
          <p className="empty">{tp.sinPagos}</p>
          <p className="fade small">{tp.form.nota}</p>
        </div>
        {detalle}
      </>
    );
  }

  const mesVisto = data.mes;
  const cargando = (mes ?? mesVisto) !== mesVisto;
  const esDeHoy = mesVisto === data.hoy.slice(0, 7);
  const cambiarMes = (n: number) => {
    setDia(null);
    setMes(otroMes(mesVisto, n));
  };
  const deFiltro = (x: { filtros: Filtro[] }) => x.filtros.includes(filtro);
  const fechas = data.fechas.filter(deFiltro);
  const vencidas = fechas.filter((f) => f.estado === "vencido");
  const enLista = dia ? fechas.filter((f) => f.dia === dia) : fechas.filter((f) => f.estado !== "vencido");
  const tot = data.totales[filtro];
  const soloIngresos = filtro === "ingresos";
  const pausados = data.pausados.filter(deFiltro);
  const terminados = data.terminados.filter(deFiltro);
  const verSuscripciones = filtro === "todos" || filtro === "suscripciones";
  const r = rotuloMes(mesVisto);

  const cifra = (
    <CifraPrincipal
      rotulo={`${soloIngresos ? tp.porCobrar : tp.porPagar} · ${r}`}
      explica={[tp.totalesExplica, ...(data.aproximado ? [t.pag.aproximado] : [])]}
      debajo={
        <span className="inout ptot">
          {!soloIngresos ? (
            <span>
              {tp.pagado} <b>{money(tot.pagado, data.divisa)}</b>
            </span>
          ) : null}
          {!soloIngresos && tot.vencido > 0 ? (
            <span className="ptot-v">
              {tp.vencido} <b>{money(tot.vencido, data.divisa)}</b>
            </span>
          ) : null}
          {!soloIngresos && tot.por_cobrar > 0 ? (
            <span>
              {tp.porCobrar} <b>{money(tot.por_cobrar, data.divisa)}</b>
            </span>
          ) : null}
        </span>
      }
    >
      {data.aproximado ? "≈ " : ""}
      <Monto importe={soloIngresos ? tot.por_cobrar : tot.por_pagar} divisa={data.divisa} tam="hero" />
    </CifraPrincipal>
  );

  const calendario = (
    <section className="pcal-sec" aria-label={tp.calendario}>
      <PagosCalendario mes={mesVisto} rotuloMes={r} hoy={data.hoy} fw={data.primer_dia_semana} fechas={fechas} elegido={dia} onDia={(d) => setDia((x) => (x === d ? null : d))} />
    </section>
  );

  const lista = (
    <div className="plista">
      {vencidas.length > 0 && !dia ? (
        <section aria-label={tp.vencidosSinPagar}>
          <h2 className="sec pvenc-h">{tp.vencidosSinPagar}</h2>
          <div className="filas">
            {vencidas.map((f) => (
              <FilaFecha key={`${f.id}-${f.dia}`} f={f} cats={cats} conDia />
            ))}
          </div>
        </section>
      ) : null}
      <section aria-label={tp.lista}>
        <h2 className="sec">
          {dia ? fechaLarga(dia) : r}
          {dia ? (
            <button type="button" className="btn-s btn-xs" onClick={() => setDia(null)}>
              {r}
            </button>
          ) : null}
        </h2>
        {fechas.length === 0 ? <p className="empty">{tp.mesVacio}</p> : null}
        {fechas.length > 0 && enLista.length === 0 ? <p className="empty">{dia ? tp.diaVacio : tp.mesVacio}</p> : null}
        <PorDia fechas={enLista} cats={cats} />
      </section>
      {verSuscripciones && data.suscripciones.length > 0 ? (
        <section aria-label={tp.suscripciones}>
          <h2 className="sec">{tp.suscripciones}</h2>
          <p className="pag-sub">{t.pag.alMes(money(data.suscripciones_mensual, data.divisa))}</p>
          <div className="filas">
            {data.suscripciones.map((s) => (
              <FilaSuscripcion key={s.id} s={s} divisa={data.divisa} cats={cats} hoy={data.hoy} />
            ))}
          </div>
        </section>
      ) : null}
      {pausados.length > 0 ? (
        <section aria-label={tp.pausados}>
          <h2 className="sec">{tp.pausados}</h2>
          <div className="filas">
            {pausados.map((p) => (
              <FilaFuera key={p.id} p={p} cats={cats} />
            ))}
          </div>
        </section>
      ) : null}
      {terminados.length > 0 ? (
        <section aria-label={tp.terminados}>
          <h2 className="sec">{tp.terminados}</h2>
          <div className="filas">
            {terminados.map((p) => (
              <FilaFuera key={p.id} p={p} cats={cats} />
            ))}
          </div>
        </section>
      ) : null}
    </div>
  );

  return (
    <>
      {error ? <Desactualizado onRetry={reintentar} /> : null}
      {nuevo}
      {avisoBorrado}
      <div className="pmes" aria-busy={cargando}>
        <button type="button" className="ib" onClick={() => cambiarMes(-1)} aria-label={tp.mesAnterior} title={tp.mesAnterior}>
          <ChevronLeft aria-hidden={true} focusable={false} />
        </button>
        <h2 className="pmes-t" aria-live="polite">
          {r}
        </h2>
        <button type="button" className="ib" onClick={() => cambiarMes(1)} aria-label={tp.mesSiguiente} title={tp.mesSiguiente}>
          <ChevronRight aria-hidden={true} focusable={false} />
        </button>
        {!esDeHoy ? (
          <button
            type="button"
            className="btn-s"
            onClick={() => {
              setDia(null);
              setMes(null);
            }}
          >
            {tp.esteMes}
          </button>
        ) : null}
      </div>
      <div className="chips pfiltros" role="group" aria-label={tp.pagos}>
        {FILTROS.map((f) => (
          <button
            key={f.id}
            type="button"
            className={`chip${filtro === f.id ? " on" : ""}`}
            aria-pressed={filtro === f.id}
            onClick={() => {
              setFiltro(f.id);
              setDia(null);
            }}
          >
            {f.texto()}
          </button>
        ))}
      </div>
      <div className={`pag-mes${cargando ? " cargando" : ""}`}>
        {ancho ? (
          <div className="pag-cols">
            <div className="pizq">
              {cifra}
              {calendario}
            </div>
            {lista}
          </div>
        ) : (
          <>
            {cifra}
            {calendario}
            {lista}
          </>
        )}
      </div>
      {data.aproximado ? <p className="note-y">{t.pag.aproximado}</p> : null}
      {data.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      <p className="fade small">{tp.form.nota}</p>
      {detalle}
    </>
  );
}
