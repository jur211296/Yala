/**
 * Pagos planificados, mes a mes (lote 8 de la auditoría del 16-dic-2026; antes, lotes 2, 2b y 5).
 *
 * Rediseño del 28-dic-2026 (pieza 7). Arriba, el mes y los filtros Todos, Recurrentes, Suscripciones e Ingresos. A la
 * izquierda, lo que queda por pagar este mes y la lista: los vencidos sin pagar (en ámbar), lo que viene, las suscripciones,
 * los del mes que están en pausa (PAGO-41). A la derecha, el calendario compacto y lo ya pagado; al elegir un pago, su detalle ocupa ese
 * sitio desde 1.121 px y, más angosto, se abre en su hoja (`/pagos/<id>`, `PagoDetalle.tsx`). Elegir un día del
 * calendario deja en la lista solo lo de ese día.
 *
 * Las fechas, los estados y los totales los calcula el servidor (`worker/lecturas/pagos.ts`) con las reglas de la app. El mes
 * y el filtro no van en la dirección: se recuerdan mientras la página siga abierta.
 *
 * Un préstamo del banco dice en su fila qué cuota es, cuánto debes y su avance, y se abre en Cuotas (YAL-856).
 *
 * Encima de la lista, las ventas en cuotas por cobrar (`VentasPorCobrar`, YAL-855), que abren su detalle en Cuotas.
 *
 * Con «Solo gastos» el servidor no manda los ingresos: no salen en las listas, ni «Por cobrar», ni su filtro.
 *
 * También encima de la lista, los pagos que se repiten y los que cambiaron (`pagos/PagosRepetidos.tsx`, PAGO-33 y PAGO-34). El rótulo
 * del mes abre los doce del año (PAGO-38) y el día elegido dice su total (PAGO-39).
 *
 * Escritura directa, parte 5: «Nuevo pago», arriba, abre la hoja del pago (`HojaFormPago`); al crearlo se vuelve a pedir
 * el mes y se abre su detalle. Editar, marcar como pagado, saltar, pausar y borrar viven en el detalle.
 * Borrar espera unos segundos con «Deshacer» (`borradoAplazado.ts`); mientras, el pago no sale ni cuenta en los totales. El
 * aviso flota abajo con su acción al lado, como Netflix («Quitaste X · Deshacer») y Chronicle en Mobbin: el botón de borrar
 * está al final del detalle, y un aviso arriba quedaba fuera de la vista.
 */
import "./presupuestos.css";
import "./pagos.css";
import { useEffect, useState, type ReactNode } from "react";
import { ChevronLeft, ChevronRight, Plus } from "lucide-react";
import { locale, texts } from "../i18n";
import { tPrestar as tr } from "../i18n/areas/cuotas";
import { tPagos as tp } from "../i18n/areas/pagos";
import { tPagoForm as tl } from "../i18n/areas/pagos-formulario";
import type { AvanceEnFila, FechaDePago, Filtro, MesDePagos, PagoBase, PagoFuera, Suscripcion, Totales } from "../../worker/lecturas/pagos";
import { borrarPlanificacion, getJson } from "./api";
import { borradoAplazado } from "./borradoAplazado";
import { simboloPorNombre, useCategorias, type Cats, type Simbolo } from "./categorias";
import { CifraPrincipal } from "./Cifra";
import { alNavegar } from "./CuentaDetalle";
import { textoDePrestamo } from "./cuotasPiezas";
import { textoDeFallo } from "./formulario";
import { money, moneyCompleto, named } from "./format";
import { Vacio } from "./mascota/Vacio";
import { Monto, MontoCompleto } from "./Monto";
import { escribirDireccion, leerDireccion, nav, usePaso } from "./navegacion";
import { HojaFormPago, PagoDetalle } from "./PagoDetalle";
import { LogoDePago } from "./logos/LogoDePago";
import { fechaDicha } from "./pagos/resumen";
import { usePagosRepetidos } from "./pagos/PagosRepetidos";
import { SelectorDeMes } from "./pagos/SelectorDeMes";
import { totalDelDia } from "./pagos/totalDelDia";
import type { Hecho } from "./PagoFechas";
import { VentasPorCobrar } from "./Ventas";
import "./formulario.css";
import { fechaLarga, PagosCalendario, textoEstado } from "./PagosCalendario";
import { useAncho } from "./Registros";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";

const t = texts();

/** El mes y el filtro elegidos: sobreviven a que la pantalla se vuelva a montar (al volver a la pestaña). */
const recordado: { mes: string | null; filtro: Filtro } = { mes: null, filtro: "todos" };

const FILTROS: { id: Filtro; texto: () => string }[] = [
  { id: "todos", texto: () => tp.todos },
  { id: "recurrentes", texto: () => tp.recurrentes },
  { id: "suscripciones", texto: () => tp.suscripciones },
  { id: "ingresos", texto: () => tp.ingresos },
];

export function rotuloMes(mes: string): string {
  const [y, m] = mes.split("-").map(Number) as [number, number];
  const s = new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, 1)));
  return s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);
}

function otroMes(mes: string, n: number): string {
  const [y, m] = mes.split("-").map(Number) as [number, number];
  const d = new Date(Date.UTC(y, m - 1 + n, 1));
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

export function cuando(dias: number): string | null {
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

/** «24 ene.», partido: el mes suelto saldría con mayúscula en algunos idiomas. */
function diaYMes(dia: string): Intl.DateTimeFormatPart[] {
  const [y, m, d] = dia.split("-").map(Number) as [number, number, number];
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", timeZone: "UTC" }).formatToParts(new Date(Date.UTC(y, m - 1, d)));
}
const fechaCorta = (dia: string) => diaYMes(dia).map((p) => p.value).join("");

/** El día en su columna: «12» y debajo el mes. */
function Fecha({ dia }: { dia: string }) {
  return (
    <span className="pgo-fec">
      <b>{Number(dia.slice(8))}</b>
      {diaYMes(dia).find((p) => p.type === "month")?.value}
    </span>
  );
}

/** Lo que comparten todas las filas: el enlace al detalle y si es el elegido. */
interface Abrir {
  abierto: string | null;
  cats: Cats;
  ir: (id: string) => void;
}

function Fila({ id, abrir, dia, categoria, nombre, linea, clase, prestamo, divisa, adorno, children }: { id: string; abrir: Abrir; dia?: string | null; categoria: string | null; nombre: string; linea: string; clase?: string; prestamo?: AvanceEnFila; divisa?: string; adorno?: Pick<PagoBase, "logo" | "foto" | "compartido">; children: ReactNode }) {
  // Un préstamo del banco se abre en Cuotas, con su calendario (YAL-856).
  const url = prestamo ? escribirDireccion({ sec: "cuotas", id }, "panel") : urlPago(id);
  const sim = simboloPorNombre(abrir.cats, categoria, { primero: "subcategoria" });
  return (
    <a className={`pgo${clase ? ` ${clase}` : ""}`} href={url} aria-current={abrir.abierto === id || undefined} onClick={alNavegar(url, () => (prestamo ? nav().ir(url) : abrir.ir(id)))}>
      {dia ? <Fecha dia={dia} /> : null}
      <LogoDePago nombre={nombre} logo={adorno?.logo} foto={adorno?.foto}>
        <span className="circ" style={{ background: sim.color }} aria-hidden="true">
          <sim.Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
        </span>
      </LogoDePago>
      <span className="pgo-t">
        {prestamo ? (
          <>
            <span className="pgo-nom">
              <b>{named(nombre)}</b>
              <span className="pest">{tr.etiqueta}</span>
            </span>
            <small className="amt-s">{textoDePrestamo(prestamo, divisa ?? "")}</small>
            <span className="bar" aria-hidden="true">
              <i style={{ width: `${prestamo.fraccion * 100}%` }} />
            </span>
          </>
        ) : (
          <>
            {adorno?.compartido ? (
              <span className="pgo-nom">
                <b>{named(nombre)}</b>
                <span className="pest">{tl.compartido}</span>
              </span>
            ) : (
              <b>{named(nombre)}</b>
            )}
            <small>{linea}</small>
          </>
        )}
      </span>
      <span className="pgo-a">{children}</span>
    </a>
  );
}

/** Un gasto con su «−» y un ingreso con su «+», como la fila de la app. */
export const conSigno = (x: { importe: number; movimiento: "gasto" | "ingreso" }) => (x.movimiento === "ingreso" ? x.importe : -Math.abs(x.importe));

/** El avance del mes: la barra con lo pagado sobre el total. Sin nada que pagar, nada. */
export function Avance({ tot, divisa }: { tot: Totales; divisa: string }) {
  if (tot.total <= 0) return null;
  const cifra = (v: number, aprox: boolean) => `${aprox ? "≈ " : ""}${money(v, divisa)}`;
  return (
    <span className="pgo-avance">
      <span className="bar" aria-hidden="true">
        <i style={{ width: `${Math.min(100, Math.max(0, (tot.pagado / tot.total) * 100))}%` }} />
      </span>
      <span>{tp.pagasteDe(cifra(tot.pagado, tot.aprox.pagado), cifra(tot.total, tot.aprox.total))}</span>
    </span>
  );
}

function FilaFecha({ f, abrir }: { f: FechaDePago; abrir: Abrir }) {
  const ingreso = f.movimiento === "ingreso";
  const hecha = f.estado === "pagado" || f.estado === "saltado" || f.estado === "pausado";
  const { importe, divisa } = f.pagado_con ?? f;
  return (
    <Fila id={f.id} adorno={f} prestamo={f.prestamo} divisa={f.divisa} abrir={abrir} dia={f.dia} categoria={f.categoria} nombre={f.nombre} linea={[freq(f.frecuencia, f.cada), f.categoria].filter(Boolean).join(" · ")} clase={hecha ? `hecha e-${f.estado}` : `e-${f.estado}`}>
      <span className={`amt${ingreso ? " in" : ""}`}>
        {f.estimado ? "≈ " : ""}
        <MontoCompleto importe={conSigno({ importe, movimiento: f.movimiento })} divisa={divisa} signo={ingreso} />
      </span>
      <small className="pgo-e">{f.estado === "proximo" ? (cuando(f.en_dias) ?? textoEstado(f)) : textoEstado(f)}</small>
    </Fila>
  );
}

function FilaFuera({ p, abrir }: { p: PagoFuera; abrir: Abrir }) {
  const ingreso = p.movimiento === "ingreso";
  return (
    <Fila id={p.id} adorno={p} prestamo={p.prestamo} divisa={p.divisa} abrir={abrir} dia={p.dia} categoria={p.categoria} nombre={p.nombre} linea={[freq(p.frecuencia, p.cada), p.categoria].filter(Boolean).join(" · ")} clase="hecha">
      <MontoCompleto importe={conSigno(p)} divisa={p.divisa} signo={ingreso} className="amt" />
    </Fila>
  );
}

function FilaSuscripcion({ s, divisa, abrir, hoy }: { s: Suscripcion; divisa: string; abrir: Abrir; hoy: string }) {
  const proximo = s.proximo_cobro && s.proximo_cobro >= hoy ? s.proximo_cobro : null;
  return (
    <Fila id={s.id} adorno={s} abrir={abrir} categoria={s.categoria} nombre={s.nombre} linea={[freq(s.frecuencia, s.cada), proximo ? t.pag.proximo(fechaCorta(proximo)) : null].filter(Boolean).join(" · ")}>
      <MontoCompleto importe={-Math.abs(s.importe)} divisa={s.divisa} className="amt" />
      {s.divisa !== divisa && s.equivalente_mensual_en_divisa_preferida !== null ? <small className="amt-s">≈ {moneyCompleto(s.equivalente_mensual_en_divisa_preferida, divisa)}</small> : null}
    </Fila>
  );
}

function Lista({ titulo, nota, extra, clase, children }: { titulo: string; nota?: string; extra?: ReactNode; clase?: string; children: ReactNode }) {
  return (
    <section className={`cd plan-lista${clase ? ` ${clase}` : ""}`} aria-label={titulo}>
      <h2>
        <span>{titulo}</span>
        {nota ? <small>{nota}</small> : null}
        {extra}
      </h2>
      {children}
    </section>
  );
}

/** Con la barra lateral completa, el detalle va al costado; y antes de eso ya caben la lista y el calendario. */
const ANCHO_DETALLE = "(min-width: 1121px)";
const ANCHO_COLUMNAS = "(min-width: 881px)";

export function Pagos({ onCambio }: { onCambio: () => void }) {
  const paso = usePaso();
  const { sec, id } = leerDireccion(paso.url, "pagos");
  const abierto = sec === "pagos" ? id : null;
  const ancho = useAncho(ANCHO_DETALLE);
  const columnas = useAncho(ANCHO_COLUMNAS);
  const [mes, setMes] = useState<string | null>(recordado.mes);
  const [elegido, setFiltro] = useState<Filtro>(recordado.filtro);
  const [dia, setDia] = useState<string | null>(null);
  const [data, setData] = useState<MesDePagos | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  /** El pago que espera su borrado. */
  const [esperando, setEsperando] = useState<string | null>(null);
  const [falloAlBorrar, setFalloAlBorrar] = useState<string | null>(null);
  const [borrado] = useState(() =>
    borradoAplazado({
      borrar: (x) => borrarPlanificacion("pagos", x),
      alEsperar: setEsperando,
      alTerminar: (err) => {
        if (err) setFalloAlBorrar(textoDeFallo(err, {}));
        setIntento((n) => n + 1);
      },
    }),
  );
  useEffect(() => borrado.terminar, [borrado]);
  useEffect(() => {
    if (!falloAlBorrar) return;
    const reloj = setTimeout(() => setFalloAlBorrar(null), 8_000);
    return () => clearTimeout(reloj);
  }, [falloAlBorrar]);
  const cats = useCategorias();
  /** Lo último que se hizo con una fecha, para deshacerlo. */
  const [hecho, setHecho] = useState<Hecho | null>(null);
  useEffect(() => {
    if (!hecho) return;
    const reloj = setTimeout(() => setHecho(null), 8_000);
    return () => clearTimeout(reloj);
  }, [hecho]);

  useEffect(() => {
    recordado.mes = mes;
    recordado.filtro = elegido;
  }, [mes, elegido]);
  useEffect(() => {
    setError(false);
    return pedir(
      getJson<MesDePagos>(`/api/pagos/mes?${new URLSearchParams({ ...(mes ? { mes } : {}), ...(esperando ? { sin: esperando } : {}) })}`),
      (r) => setData(r),
      () => setError(true),
    );
  }, [mes, intento, pedir, esperando]);
  const reintentar = () => setIntento((n) => n + 1);
  /** Algo cambió: la lista, el detalle, los saldos y la Bandeja. */
  const trasCambio = () => {
    reintentar();
    onCambio();
  };
  const alHacer = (h: Hecho) => {
    setFalloAlBorrar(null);
    setHecho(h);
    trasCambio();
  };
  const deshacer = () => {
    const f = hecho?.deshacer;
    setHecho(null);
    f?.().catch((err: unknown) => setFalloAlBorrar(textoDeFallo(err, {}))).finally(trasCambio);
  };
  /** Cierra el detalle; al costado, el foco vuelve a su fila, que la ✕ desaparece. */
  const cerrar = () => {
    if (ancho) document.querySelector<HTMLElement>('.pgo[aria-current="true"]')?.focus({ preventScroll: true });
    nav().cerrar("/pagos");
  };
  const [creando, setCreando] = useState(false);
  const alBorrar = (x: string) => {
    setFalloAlBorrar(null);
    setHecho(null);
    borrado.pedir(x);
  };
  const repetidos = usePagosRepetidos({ version: intento, divisa: data?.divisa ?? "PEN", hoy: data?.hoy ?? "", urlPago, alHacer, alFallar: setFalloAlBorrar });
  const hojas = (
    <>
      {data ? repetidos.hojas : null}
      {abierto && !(ancho && data?.hay_pagos) ? <PagoDetalle key={abierto} id={abierto} mes={mes ?? undefined} version={intento} onClose={cerrar} alCambiar={trasCambio} alHacer={alHacer} alBorrar={alBorrar} /> : null}
      {creando ? (
        <HojaFormPago
          id={null}
          divisa={data?.divisa ?? "PEN"}
          hoy={data?.hoy}
          onCerrar={() => setCreando(false)}
          onGuardado={(nuevo, mensaje, primera) => {
            setCreando(false);
            alHacer({ texto: primera && data ? tl.listo(fechaDicha(primera, data.hoy)) : mensaje, ver: { texto: tl.ver, url: urlPago(nuevo) } });
          }}
        />
      ) : null}
    </>
  );
  const crear = (clase: string) => (
    <button className={clase} type="button" onClick={() => setCreando(true)}>
      <Plus aria-hidden={true} focusable={false} />
      {tp.form.nuevo}
    </button>
  );
  const avisoBorrado = esperando ? (
    <div className="toast pgo-aviso" role="status">
      {tp.form.borrado}
      <button className="btn-s" type="button" data-atajo="deshacer" onClick={borrado.deshacer}>
        {tp.form.deshacer}
      </button>
    </div>
  ) : falloAlBorrar ? (
    <p className="toast" role="alert">
      {falloAlBorrar}
    </p>
  ) : hecho ? (
    <div className="toast pgo-aviso" role="status">
      <span className="amt-s">{hecho.texto}</span>
      {hecho.deshacer ? (
        <button className="btn-s" type="button" data-atajo="deshacer" onClick={deshacer}>
          {tp.form.deshacer}
        </button>
      ) : null}
      {hecho.ver ? (
        <a className="btn-s" href={hecho.ver.url} onClick={alNavegar(hecho.ver.url, () => { setHecho(null); nav().ir(hecho.ver!.url, { reemplazar: abierto !== null }); })}>
          {hecho.ver.texto}
        </a>
      ) : null}
    </div>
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

  const ventas = <VentasPorCobrar refresco={intento} />;
  if (!data.hay_pagos) {
    return (
      <>
        {avisoBorrado}
        {ventas}
        {repetidos.arriba}
        <div className="cd">
          <Vacio de="pagos" accion={crear("btn-p")} />
        </div>
        {repetidos.pie}
        {hojas}
      </>
    );
  }

  // «Ingresos» puede venir elegido de antes de encender «Solo gastos».
  const filtro: Filtro = data.solo_gastos && elegido === "ingresos" ? "todos" : elegido;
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
  const hechas = fechas.filter((f) => f.estado === "pagado");
  const saltadas = fechas.filter((f) => f.estado === "saltado");
  const vienen = fechas.filter((f) => f.estado !== "vencido" && f.estado !== "pagado" && f.estado !== "saltado");
  const abrir: Abrir = { abierto: ancho ? abierto : null, cats, ir: (x) => nav().ir(urlPago(x), { reemplazar: ancho && abierto !== null }) };
  const filas = (lista: FechaDePago[]) => lista.map((f) => <FilaFecha key={`${f.id}-${f.dia}`} f={f} abrir={abrir} />);
  const tot = data.totales[filtro];
  const soloIngresos = filtro === "ingresos";
  const pausados = data.pausados.filter((p) => deFiltro(p) && (!dia || p.dia === dia));
  const verSuscripciones = filtro === "todos" || filtro === "suscripciones";
  const r = rotuloMes(mesVisto);
  const aprox = soloIngresos ? tot.aprox.por_cobrar : tot.aprox.por_pagar;
  // Por qué lleva «≈» una cifra: el monto estimado lo dice el «?»; el cambio de moneda, esta nota.
  const notaDeTasa = tot.tasa_dudosa || data.sin_convertir;

  const cifra = (
    <CifraPrincipal
      className="cd pgo-total"
      rotulo={`${soloIngresos ? tp.porCobrar : tp.teFalta} · ${r}`}
      explica={[data.solo_gastos ? tp.totalesExplicaSoloGastos : tp.totalesExplica, ...(notaDeTasa ? [t.pag.aproximado] : [])]}
      debajo={
        soloIngresos ? null : (
          <>
            <Avance tot={tot} divisa={data.divisa} />
            <span className="inout ptot">
              {tot.vencido > 0 ? (
                <span className="ptot-v">
                  {tp.vencido} <b>{(tot.aprox.vencido ? "≈ " : "") + money(tot.vencido, data.divisa)}</b>
                </span>
              ) : null}
              {tot.por_cobrar > 0 ? (
                <span>
                  {tp.porCobrar} <b>{(tot.aprox.por_cobrar ? "≈ " : "") + money(tot.por_cobrar, data.divisa)}</b>
                </span>
              ) : null}
            </span>
          </>
        )
      }
    >
      {aprox ? "≈ " : ""}
      <Monto importe={soloIngresos ? tot.por_cobrar : tot.por_pagar} divisa={data.divisa} tam="grande" />
    </CifraPrincipal>
  );

  const calendario = (
    <section className="cd pgo-cal" aria-label={tp.calendario}>
      <h2>{tp.calendario}</h2>
      <PagosCalendario mes={mesVisto} rotuloMes={r} hoy={data.hoy} fw={data.primer_dia_semana} fechas={fechas} cats={cats} elegido={dia} onDia={(d) => setDia((x) => (x === d ? null : d))} />
    </section>
  );

  const lista = (
    <>
      {dia ? (
        <Lista
          titulo={fechaLarga(dia)}
          nota={totalDelDia(fechas.filter((f) => f.dia === dia))}
          clase="pgo-dia"
          extra={
            <button type="button" className="btn-s btn-xs" onClick={() => setDia(null)}>
              {r}
            </button>
          }
        >
          {filas(fechas.filter((f) => f.dia === dia))}
        </Lista>
      ) : null}
      {!dia && vencidas.length > 0 ? (
        <Lista titulo={tp.vencidosSinPagar} clase="pgo-venc">
          {filas(vencidas)}
        </Lista>
      ) : null}
      {!dia && vienen.length > 0 ? <Lista titulo={esDeHoy ? tp.proximos : r}>{filas(vienen)}</Lista> : null}
      {fechas.length === 0 && pausados.length === 0 ? (
        <div className="cd">
          <p className="empty">{tp.mesVacio}</p>
        </div>
      ) : null}
      {verSuscripciones && data.suscripciones.length > 0 ? (
        <Lista titulo={tp.suscripciones} nota={t.pag.alMes(money(data.suscripciones_mensual, data.divisa))}>
          {data.suscripciones.map((s) => (
            <FilaSuscripcion key={s.id} s={s} divisa={data.divisa} abrir={abrir} hoy={data.hoy} />
          ))}
        </Lista>
      ) : null}
      {pausados.length > 0 ? (
        <Lista titulo={`${tp.pausados} · ${pausados.length}`}>
          {pausados.map((p) => (
            <FilaFuera key={`${p.id}-${p.dia}`} p={p} abrir={abrir} />
          ))}
        </Lista>
      ) : null}
    </>
  );

  // Lo que ya se resolvió este mes, debajo del calendario.
  const resueltas = dia ? null : (
    <>
      {hechas.length > 0 ? (
        <Lista titulo={tp.pagados} clase="pgo-hechas">
          {filas(hechas)}
        </Lista>
      ) : null}
      {saltadas.length > 0 ? (
        <Lista titulo={tp.saltadas} clase="pgo-hechas">
          {filas(saltadas)}
        </Lista>
      ) : null}
    </>
  );

  return (
    <>
      {error ? <Desactualizado onRetry={reintentar} /> : null}
      <div className="plan-nuevo">{crear("btn-p")}</div>
      {avisoBorrado}
      <div className="pgo-herr">
        <div className="pmes" aria-busy={cargando}>
          <button type="button" className="ib" onClick={() => cambiarMes(-1)} aria-label={tp.mesAnterior} title={tp.mesAnterior}>
            <ChevronLeft aria-hidden={true} focusable={false} />
          </button>
          <SelectorDeMes
            mes={mesVisto}
            hoy={data.hoy}
            rotulo={r}
            onElegir={(m) => {
              setDia(null);
              setMes(m);
            }}
          />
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
        <div className="psegs pfiltros" role="group" aria-label={tp.pagos}>
          {FILTROS.filter((f) => !data.solo_gastos || f.id !== "ingresos").map((f) => (
            <button
              key={f.id}
              type="button"
              className="pseg"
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
      </div>
      <div className={`pag-mes plan-par${columnas ? " con" : ""}${cargando ? " cargando" : ""}`}>
        {columnas ? (
          <>
            <div className="plan-col">
              {cifra}
              {ventas}
              {repetidos.arriba}
              {lista}
            </div>
            {ancho && abierto ? (
              <PagoDetalle key={abierto} id={abierto} mes={mes ?? undefined} version={intento} lado onClose={cerrar} alCambiar={trasCambio} alHacer={alHacer} alBorrar={alBorrar} />
            ) : (
              <div className="plan-col">
                {calendario}
                {resueltas}
              </div>
            )}
          </>
        ) : (
          <>
            {cifra}
            {ventas}
            {repetidos.arriba}
            {calendario}
            {lista}
            {resueltas}
          </>
        )}
      </div>
      {notaDeTasa ? <p className="note-y">{t.pag.aproximado}</p> : null}
      {data.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      {repetidos.pie}
      {hojas}
    </>
  );
}
