/**
 * El detalle de un pago planificado (lote 8 de la auditoría del 16-dic-2026): monto, cuenta,
 * categoría, frecuencia, próxima fecha, las 3 siguientes, el historial con el registro que pagó cada fecha, las fechas
 * saltadas, el aviso, la nota y los registros enlazados de los últimos 4 meses. Las reglas, en `worker/lecturas/pagos.ts`.
 *
 * Se abre en `/pagos/<id>`: Atrás lo cierra. En escritorio ancho va al costado de la lista, en el sitio del calendario
 * (`lado`); más angosto, en su hoja (rediseño del 28-dic-2026, pieza 7).
 *
 * Escritura directa, parte 5: «Editar» abre la hoja del pago (`HojaFormPago`, también la de «Nuevo pago» de la lista),
 * con pausar y los días en que se repite incluidos (el del mes, los de la semana y la fecha anual, YAL-823), y «Borrar» lo borra
 * con un segundo toque; directo en la nube. Uno que se comparte con un grupo (YAL-872) lleva su reparto (`pagos/CompartirPago.tsx`) y,
 * cuando vence, «Apuntar en el grupo» (`pagos/ApuntarEnGrupo.tsx`); los
 * préstamos y las ventas en cuotas, en Cuotas (YAL-856): aquí solo sale su avance y el enlace.
 *
 * Desde YAL-851, arriba va la etiqueta de la fecha que toca con «Ya lo pagué» y «Saltar», cada fecha tiene su menú (`PagoFechas.tsx`,
 * `pagos/MenuDeFecha.tsx`) y «Pausar este pago» está abajo. El historial termina en el mes elegido en la lista.
 */
import { useCallback, useEffect, useId, useRef, useState } from "react";
import { MoreHorizontal, Pause, Pencil, X } from "lucide-react";
import { maxDayOfMonth, repeatDaysFor, type RepeatDays } from "../../../../shared-core/src/logic/schedule";
import { tCuentas } from "../i18n/areas/cuentas";
import { locale, texts } from "../i18n";
import { tPrestar as tr } from "../i18n/areas/cuotas";
import { tPagos as tp } from "../i18n/areas/pagos";
import { tFechas as tx } from "../i18n/areas/pagos-fechas";
import type { DetalleDePago, FechaDelDetalle } from "../../worker/lecturas/pagos";
import { tPagoForm as tl } from "../i18n/areas/pagos-formulario";
import { tVarios as tv } from "../i18n/areas/registros-varios";
import { tAcciones as ta } from "../i18n/areas/registros-acciones";
import { getJson, guardarPago, guardarRecurrente, leerEditable, saltarFecha, type DatosPago, type GrupoDetalle, type PagoDesdeRegistro, type PagoEditable } from "./api";
import { SelectorEtiquetas, useEtiquetas } from "./apuntar/SelectorEtiquetas";
import { LogoDePago } from "./logos/LogoDePago";
import { SelectorLogo } from "./logos/SelectorLogo";
import { ApuntarEnGrupo } from "./pagos/ApuntarEnGrupo";
import { CompartirPago } from "./pagos/CompartirPago";
import { compartidoGuardado, datosDeCompartido, partesEscritas, type CompartidoEscrito } from "./pagos/compartido";
import { fechaDicha, primerDia, resumenDePago } from "./pagos/resumen";
import { BotonBorrar, Campo, Campos, Interruptor, numeroDe, Segmentos, textoDeFallo, useOpciones } from "./formulario";
import "./formulario.css";
import { alNavegar } from "./CuentaDetalle";
import { textoDePrestamo } from "./cuotasPiezas";
import { moneyCompleto, named } from "./format";
import { usePreferencias } from "./preferencias";
import { Hoja } from "./Hoja";
import { MontoCompleto } from "./Monto";
import { fechaLarga, textoEstado } from "./PagosCalendario";
import { escribirDireccion, nav } from "./navegacion";
import { AccionesDeArriba, diaYMes, HojaPagado, PreguntaSoltar, textoDeArriba, type Hecho } from "./PagoFechas";
import { accionesDeFecha, MenuDeFecha, type AccionDeFecha } from "./pagos/MenuDeFecha";
import { prefs } from "./preferencias";
import { NoCargo } from "./Shell";

const t = texts();

function fechaCorta(dia: string, hoy: string): string {
  const [y, m, d] = dia.split("-").map(Number) as [number, number, number];
  const otroAnio = dia.slice(0, 4) !== hoy.slice(0, 4);
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", ...(otroAnio ? { year: "numeric" } : {}), timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, d)));
}

function frecuencia(f: string, cada: number): string {
  if (cada > 1 && t.pag.unidades[f]) return t.pag.cada(cada, t.pag.unidades[f]!);
  const s = t.pag.frecuencia[f] ?? f;
  return s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);
}

function diasDeLaSemana(dias: number[]): string {
  const f = new Intl.DateTimeFormat(locale(), { weekday: "long", timeZone: "UTC" });
  // 1 = domingo, como `Calendar.weekday`; el 2 de enero de 2028 es domingo.
  return dias.map((d) => f.format(new Date(Date.UTC(2028, 0, 1 + d)))).join(", ");
}

/** `monto`: una cifra, que el ojo tapa. */
function Fila({ k, v, monto = false }: { k: string; v: React.ReactNode; monto?: boolean }) {
  return (
    <div className="det-row">
      <span>{k}</span>
      <span className={`pdet-v${monto ? " amt-s" : ""}`}>{v}</span>
    </div>
  );
}

/** Una fecha del historial o de las próximas, con su menú si se puede hacer algo con ella. */
function FilaFecha({ h, d, proxima, onMenu }: { h: FechaDelDetalle; d: DetalleDePago; proxima?: boolean; onMenu: ((h: FechaDelDetalle, desde: HTMLElement) => void) | null }) {
  const importe = h.pagado_con ? moneyCompleto(h.pagado_con.importe, h.pagado_con.divisa) : proxima ? moneyCompleto(d.importe, d.divisa) : null;
  return (
    <div className={`det-row pdet-fecha${h.estado === "saltado" ? " saltada" : ""}`}>
      <span>
        {proxima ? fechaLarga(h.dia) : fechaCorta(h.dia, d.hoy)}
        {h.pagado_con?.dia && h.pagado_con.dia !== h.dia ? <small>{tp.pagadoEl(fechaCorta(h.pagado_con.dia, d.hoy))}</small> : null}
      </span>
      <span className="pdet-v">
        {importe ? <span className="amt-s">{importe}</span> : null}
        {proxima && h.estado === "proximo" ? null : <span className={`pest e-${h.estado}`}>{textoEstado({ estado: h.estado, movimiento: d.movimiento })}</span>}
        {onMenu ? (
          <button className="pdet-menu" type="button" aria-haspopup="menu" aria-label={`${tx.acciones}: ${fechaLarga(h.dia)}`} title={tx.acciones} onClick={(e) => onMenu(h, e.currentTarget)}>
            <MoreHorizontal aria-hidden={true} focusable={false} />
          </button>
        ) : null}
      </span>
    </div>
  );
}

/** `mes`: el elegido en la lista (AAAA-MM). `version` sube cuando algo cambió fuera, y se vuelve a leer. `alHacer`: el aviso con «Deshacer». */
export function PagoDetalle({ id, mes, version = 0, lado, onClose, alCambiar, alHacer, alBorrar }: { id: string; mes?: string; version?: number; lado?: boolean; onClose: () => void; alCambiar?: () => void; alHacer: (h: Hecho) => void; alBorrar: (id: string) => void }) {
  const [editando, setEditando] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);
  const [data, setData] = useState<{ pago: DetalleDePago | null; incompleto: boolean } | null>(null);
  const [error, setError] = useState(false);
  const [menu, setMenu] = useState<{ h: FechaDelDetalle; desde: HTMLElement; primera: boolean } | null>(null);
  const [pagando, setPagando] = useState<{ dia: string; ahora: boolean } | null>(null);
  const [soltando, setSoltando] = useState<FechaDelDetalle | null>(null);
  const [compartiendo, setCompartiendo] = useState(false);
  const [ocupado, setOcupado] = useState(false);
  const cargar = useCallback(() => {
    let vivo = true;
    setError(false);
    getJson<{ pago: DetalleDePago | null; incompleto: boolean }>(`/api/pagos/detalle?${new URLSearchParams({ id, ...(mes ? { mes } : {}) })}`).then(
      (r) => vivo && setData(r),
      () => vivo && setError(true),
    );
    return () => {
      vivo = false;
    };
  }, [id, mes]);
  useEffect(cargar, [cargar, version]);

  /** Lo hecho se cuenta en el aviso de abajo; el detalle y la lista se vuelven a leer. */
  const hecho = (h: Hecho) => {
    setPagando(null);
    setCompartiendo(false);
    setSoltando(null);
    setAviso(null);
    alHacer(h);
  };
  const escribir = async (f: () => Promise<Hecho>) => {
    if (ocupado) return;
    setOcupado(true);
    setAviso(null);
    try {
      hecho(await f());
    } catch (err) {
      setAviso(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  const saltar = (dia: string) => void escribir(async () => (await saltarFecha(id, dia, true), { texto: tx.saltaste(diaYMes(dia)), deshacer: () => saltarFecha(id, dia, false) }));
  const pausar = (activo: boolean) => void escribir(async () => (await guardarPago(id, { activo }), { texto: tcf.guardada }));
  const verRegistro = (registro: string) => nav().ir(escribirDireccion({ sec: "registros", id: registro }, "panel"));
  const elegir = (a: AccionDeFecha, h: FechaDelDetalle) => {
    if (a === "pagar" || a === "ahora") setPagando({ dia: h.dia, ahora: a === "ahora" });
    else if (a === "saltar") saltar(h.dia);
    else if (a === "volver") void escribir(async () => (await saltarFecha(id, h.dia, false), { texto: tcf.guardada }));
    else if (a === "ver") verRegistro(h.pagado_con!.id!);
    else setSoltando(h);
  };

  const d = data?.pago;
  const ingreso = d?.movimiento === "ingreso";

  /** Un préstamo o una venta: se edita, se termina y se elimina en Cuotas. */
  const deCuotas = d ? d.prestamo !== undefined || d.venta : false;
  const urlCuotas = escribirDireccion({ sec: "cuotas", id }, "panel");

  const titulo = d ? named(d.nombre) : tp.historial;
  const acciones = (h: FechaDelDetalle, primera: boolean) => (d && !d.de_grupo ? accionesDeFecha(h, { recurrente: d.tipo !== "unico", primera }) : []);
  const conMenu = (h: FechaDelDetalle, primera = false) => (acciones(h, primera).length > 0 ? (x: FechaDelDetalle, desde: HTMLElement) => setMenu((m) => (m?.desde === desde ? null : { h: x, desde, primera })) : null);
  const contenido = (
    <>
      <div className="det-h">
        <h2>{d ? named(d.nombre) : "\u00a0"}</h2>
        <span className="det-ib">
          {d && !deCuotas ? (
            <button className="ib cerrar" type="button" onClick={() => setEditando(true)} aria-label={tcf.editar} title={tcf.editar}>
              <Pencil aria-hidden={true} focusable={false} />
            </button>
          ) : null}
          <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        </span>
      </div>
      {error && !data ? <NoCargo onRetry={cargar} /> : null}
      {!data && !error ? (
        <div aria-busy="true">
          <div className="skel" style={{ width: "40%", height: 30, margin: "18px auto" }} />
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : null}
      {data && !d ? <p className="empty">{tp.noEncontrado}</p> : null}
      {aviso ? (
        <p className="pl-aviso" role="status">
          {aviso}
        </p>
      ) : null}
      {editando && d ? (
        <HojaFormPago
          id={id}
          divisa={d.divisa}
          hoy={d.hoy}
          onCerrar={() => setEditando(false)}
          onGuardado={(_, m) => {
            setEditando(false);
            setAviso(m);
            cargar();
            alCambiar?.();
          }}
        />
      ) : null}
      {d && menu ? <MenuDeFecha f={menu.h} acciones={acciones(menu.h, menu.primera)} ingreso={ingreso} desde={menu.desde} onElegir={(a) => elegir(a, menu.h)} onCerrar={() => setMenu(null)} /> : null}
      {d && pagando ? <HojaPagado d={d} dia={pagando.dia} ahora={pagando.ahora} onCerrar={() => setPagando(null)} onHecho={hecho} /> : null}
      {d?.arriba.dia && compartiendo ? <ApuntarEnGrupo d={d} dia={d.arriba.dia} onCerrar={() => setCompartiendo(false)} onHecho={hecho} /> : null}
      {d && soltando ? <PreguntaSoltar d={d} f={soltando} onCerrar={() => setSoltando(null)} onHecho={hecho} /> : null}
      {d ? (
        <>
          <div className="pdet-top">
            <LogoDePago nombre={d.nombre} logo={d.logo} foto={d.foto} clase="medio">
              {null}
            </LogoDePago>
            <MontoCompleto importe={d.importe} divisa={d.divisa} signo={ingreso} tam="grande" className={`amt${ingreso ? " in" : ""}`} />
            <span className="pdet-chips">
              <span className={`pest e-${d.arriba.estado}`}>{textoDeArriba(d.arriba, ingreso)}</span>
              {d.compartido ? <span className="pest">{tl.compartido}</span> : null}
              {d.estimado ? <span className="pest">{tp.estimado}</span> : null}
              {ingreso ? <span className="pest e-pagado">{t.pag.ingreso}</span> : null}
            </span>
          </div>
          {deCuotas ? (
            <div className="pdet-cuotas">
              {d.prestamo ? (
                <>
                  <span className="amt-s">{textoDePrestamo(d.prestamo, d.divisa)}</span>
                  <span className="bar" aria-hidden="true">
                    <i style={{ width: `${d.prestamo.fraccion * 100}%` }} />
                  </span>
                </>
              ) : null}
              <p className="fade small">{tr.seCambiaEnCuotas}</p>
              <a className="btn-s" href={urlCuotas} onClick={alNavegar(urlCuotas, () => nav().ir(urlCuotas))}>
                {tr.verEnCuotas}
              </a>
            </div>
          ) : null}
          {d.compartido ? <p className="fade small pdet-reparto amt-s">{tl.reparto(d.compartido.entre, (tv.tipos as Record<string, string>)[d.compartido.tipo] ?? tv.tipos.equal, moneyCompleto(d.importe, d.divisa))}</p> : null}
          <AccionesDeArriba d={d} ocupado={ocupado} onPagar={(dia) => setPagando({ dia, ahora: false })} onSaltar={saltar} onReanudar={() => pausar(true)} onApuntar={() => setCompartiendo(true)} />
          <div className="det-list">
            {d.cuenta ? <Fila k={tp.cuenta} v={named(d.cuenta)} /> : null}
            {d.compartido ? <Fila k={tl.totalDeFactura} v={moneyCompleto(d.compartido.total, d.divisa)} monto /> : null}
            {d.categoria ? <Fila k={tp.categoria} v={d.categoria} /> : null}
            {d.etiquetas?.length ? <Fila k={tl.etiquetas} v={d.etiquetas.map((e) => `#${e}`).join(" ")} /> : null}
            <Fila k={tp.frecuencia} v={frecuencia(d.frecuencia, d.cada)} />
            {d.dias_semana.length > 0 ? <Fila k={tp.dias} v={diasDeLaSemana(d.dias_semana)} /> : null}
            {d.proxima_fecha ? <Fila k={tp.proximaFecha} v={fechaLarga(d.proxima_fecha)} /> : null}
            {d.fecha_fin ? <Fila k={tp.fechaFin} v={fechaCorta(d.fecha_fin, d.hoy)} /> : null}
            {d.aviso ? (
              <Fila k={tp.aviso} v={[d.aviso.el_dia ? tp.avisoElDia : null, d.aviso.dias_antes > 0 ? tp.diasAntes(d.aviso.dias_antes) : null].filter(Boolean).join(" · ")} />
            ) : null}
          </div>
          {d.nota ? (
            <section className="pdet-sec" aria-label={tp.nota}>
              <h3>{tp.nota}</h3>
              <p className="pdet-nota">{d.nota}</p>
            </section>
          ) : null}
          {d.proximas.length > 0 ? (
            <section className="pdet-sec" aria-label={tp.proximos}>
              <h3>{tp.proximos}</h3>
              <div className="det-list">
                {d.proximas.map((h, i) => (
                  <FilaFecha key={h.dia} h={h} d={d} proxima onMenu={conMenu(h, i === 0)} />
                ))}
              </div>
            </section>
          ) : null}
          <section className="pdet-sec" aria-label={tp.historial}>
            <h3>{tp.historial}</h3>
            {d.historial.length === 0 ? (
              <p className="fade small">{tp.sinHistorial}</p>
            ) : (
              <div className="det-list">
                {d.historial.map((h) => (
                  <FilaFecha key={h.dia} h={h} d={d} onMenu={conMenu(h)} />
                ))}
              </div>
            )}
          </section>
          {d.saltadas.length > 0 ? (
            <section className="pdet-sec" aria-label={tp.saltadas}>
              <h3>{tp.saltadas}</h3>
              <p className="pdet-saltadas">{d.saltadas.map((s) => fechaCorta(s, d.hoy)).join(" · ")}</p>
            </section>
          ) : null}
          <section className="pdet-sec" aria-label={tp.registros}>
            <h3>{tp.registros}</h3>
            {d.registros.length === 0 ? (
              <p className="fade small">{tp.sinRegistros}</p>
            ) : (
              <div className="det-list">
                {d.registros.map((r, i) => (
                  <div className="det-row" key={r.id ?? i}>
                    <span>
                      {r.id ? (
                        <button className="pdet-ver" type="button" title={tx.verRegistro} onClick={() => verRegistro(r.id!)}>
                          {fechaCorta(r.dia ?? d.hoy, d.hoy)}
                        </button>
                      ) : (
                        fechaCorta(r.dia ?? d.hoy, d.hoy)
                      )}
                      {r.nota || r.cuenta ? <small>{[r.nota, r.cuenta ? named(r.cuenta) : null].filter(Boolean).join(" · ")}</small> : null}
                    </span>
                    <span className="pdet-v amt-s">{moneyCompleto(r.importe, r.divisa)}</span>
                  </div>
                ))}
              </div>
            )}
          </section>
          {data?.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
          {deCuotas ? null : (
            <div className="pl-acciones">
              {d.estado === "activo" && (!d.de_grupo || d.compartido) ? (
                <button className="btn-s" type="button" disabled={ocupado} title={tx.pausarNota} onClick={() => pausar(false)}>
                  <Pause aria-hidden={true} focusable={false} />
                  {tx.pausar}
                </button>
              ) : null}
              {/* Pide un segundo toque; hecho, el detalle se cierra y la lista ofrece «Deshacer» (`borradoAplazado.ts`). */}
              <BotonBorrar
                texto={tf.borrar}
                seguro={tf.borrarSeguro}
                ocupado={false}
                onBorrar={() => {
                  alBorrar(id);
                  onClose();
                }}
              />
            </div>
          )}
        </>
      ) : null}
    </>
  );
  return lado ? (
    <aside className="reg-det pdet" aria-label={titulo}>
      {contenido}
    </aside>
  ) : (
    <Hoja className="det-sheet pdet" etiqueta={titulo} onClose={onClose}>
      {contenido}
    </Hoja>
  );
}

// ─── Crear, editar y borrar un pago planificado (escritura directa, parte 5) ─────────────────────────────────────

const tf = tp.form;
const tcf = tCuentas.form;
type Frecuencia = NonNullable<DatosPago["frecuencia"]>;
const FRECUENCIAS: readonly Frecuencia[] = ["daily", "weekly", "monthly", "yearly"];

export interface BorradorPago {
  nombre: string;
  monto: string;
  divisa: string;
  tipo: "expense" | "income";
  cuenta: string;
  subcategoria: string;
  nota: string;
  recurrente: boolean;
  frecuencia: Frecuencia;
  cada: number;
  fecha: string;
  hasta: string;
  /** Los días en que se repite, de las tres frecuencias que los usan: así cambiar de una a otra ya trae los suyos. */
  dia_del_mes: number;
  dias_semana: number[];
  mes_anual: number;
  dia_anual: number;
  /** La persona ya eligió los días: cambiar la fecha no los toca. */
  dias_elegidos: boolean;
  activo: boolean;
  suscripcion: boolean;
  /** Cambia cada vez: el monto es una estimación. */
  variable: boolean;
  aviso_el_dia: boolean;
  aviso_dias_antes: number;
  etiquetas: string[];
  logo: string | null;
  foto: string | null;
  comparte: boolean;
  /** Con `comparte`, `monto` es el total de la factura. `null` hasta elegir el grupo. */
  compartido: CompartidoEscrito | null;
}

/** Lo que la app pone al crear uno (PAGO-22): avisa el día y tres antes. */
const DE_FABRICA = { suscripcion: false, variable: false, aviso_el_dia: true, aviso_dias_antes: 3, etiquetas: [], logo: null, foto: null, comparte: false, compartido: null } satisfies Partial<BorradorPago>;
const DIAS_DE_AVISO = [0, 1, 2, 3, 5, 7, 14, 30] as const;
/** Cada cuánto se repite, como mucho, como en la app (PAGO-30). */
export const CADA_MAX: Record<Frecuencia, number> = { daily: 30, weekly: 12, monthly: 12, yearly: 5 };

type Dias = Pick<BorradorPago, "dia_del_mes" | "dias_semana" | "mes_anual" | "dia_anual">;

/** Los días que le tocan a `fecha`, conservando los de `de` que sigan valiendo (`repeatDaysFor`). */
export function diasPara(fecha: string, de: Partial<RepeatDays> = {}): Dias {
  const anual = repeatDaysFor("yearly", fecha, de);
  return {
    dia_del_mes: repeatDaysFor("monthly", fecha, de).day_of_month!,
    dias_semana: repeatDaysFor("weekly", fecha, de).weekdays,
    mes_anual: anual.yearly_month!,
    dia_anual: anual.yearly_day!,
  };
}

/** El borrador con otra fecha: los días la siguen, salvo que la persona ya los haya elegido. */
export function conFecha(b: BorradorPago, fecha: string): BorradorPago {
  if (!fecha || b.dias_elegidos) return { ...b, fecha };
  return { ...b, fecha, ...diasPara(fecha, { day_of_month: b.dia_del_mes, weekdays: b.dias_semana, yearly_month: b.mes_anual, yearly_day: b.dia_anual }) };
}

export function borradorDePago(p: PagoEditable | null, divisa: string, hoy: string): BorradorPago {
  if (!p) return { nombre: "", monto: "", divisa, tipo: "expense", cuenta: "", subcategoria: "", nota: "", recurrente: true, frecuencia: "monthly", cada: 1, fecha: hoy, hasta: "", ...diasPara(hoy), dias_elegidos: false, activo: true, ...DE_FABRICA };
  const fecha = p.fecha ?? hoy;
  const deLaFecha = diasPara(fecha);
  return {
    nombre: p.nombre,
    // Compartido, lo que se escribe es el total; lo guardado como monto es tu parte.
    monto: String(p.compartido?.total ?? p.monto),
    divisa: p.divisa,
    tipo: p.tipo,
    cuenta: p.cuenta ?? "",
    subcategoria: p.subcategoria ?? "",
    nota: p.nota,
    recurrente: p.recurrente,
    frecuencia: FRECUENCIAS.includes(p.frecuencia as Frecuencia) ? (p.frecuencia as Frecuencia) : "monthly",
    cada: p.cada,
    fecha,
    hasta: p.hasta ?? "",
    // Lo guardado manda; lo que falte, de la fecha.
    dia_del_mes: p.dia_del_mes ?? deLaFecha.dia_del_mes,
    dias_semana: p.dias_semana.length > 0 ? p.dias_semana : deLaFecha.dias_semana,
    mes_anual: p.mes_anual ?? deLaFecha.mes_anual,
    dia_anual: p.dia_anual ?? deLaFecha.dia_anual,
    dias_elegidos: false,
    activo: p.activo,
    suscripcion: p.suscripcion,
    variable: p.variable,
    aviso_el_dia: p.aviso_el_dia,
    aviso_dias_antes: p.aviso_dias_antes,
    etiquetas: p.etiquetas,
    logo: p.logo,
    foto: p.foto,
    comparte: p.compartido !== null,
    // Las personas llegan con el grupo (`compartidoGuardado`).
    compartido: null,
  };
}

/** El formulario de un pago que nace de un registro (YAL-850): lo suyo, cada mes en su día, como el editor de la app. */
export function borradorDeRegistro(r: PagoDesdeRegistro): BorradorPago {
  const base = borradorDePago(null, r.divisa, r.fecha);
  return { ...base, nombre: r.nombre, monto: Number.isInteger(r.monto) ? String(r.monto) : r.monto.toFixed(2), tipo: r.tipo, cuenta: r.cuenta ?? "", subcategoria: r.subcategoria ?? "", nota: r.nota };
}

/** Los días que se mandan: solo los de su frecuencia. */
function diasDeLaFrecuencia(b: BorradorPago): DatosPago {
  if (!b.recurrente) return {};
  if (b.frecuencia === "monthly") return { dia_del_mes: b.dia_del_mes };
  if (b.frecuencia === "weekly") return { dias_semana: b.dias_semana };
  if (b.frecuencia === "yearly") return { mes_anual: b.mes_anual, dia_anual: b.dia_anual };
  return {};
}

/**
 * Del formulario a lo que se manda: al crear, todo; al editar, solo lo que cambió, y si cambió algo del calendario, también
 * los días en que se repite. `hoy`: al crear, la fecha es hoy o después, como en la app.
 */
export function datosDePago(b: BorradorPago, antes: BorradorPago | null, hoy?: string): DatosPago | "monto" | "cuenta" | "subcategoria" | "fecha" | "fechaPasada" | "hasta" | "grupo" | "reparto" {
  const monto = numeroDe(b.monto);
  if (monto === null || monto <= 0) return "monto";
  if (b.comparte && !b.compartido) return "grupo";
  if (b.comparte && !partesEscritas(b.compartido!, monto)) return "reparto";
  // Uno compartido puede no decir con qué cuenta ni en qué categoría: el gasto es del grupo.
  if (!b.comparte && !b.cuenta) return "cuenta";
  if (!b.comparte && !b.subcategoria) return "subcategoria";
  if (!b.fecha) return "fecha";
  if (!antes && hoy && b.fecha < hoy) return "fechaPasada";
  if (b.recurrente && b.hasta && b.hasta < b.fecha) return "hasta";
  const todo: DatosPago = {
    nombre: b.nombre.trim(),
    monto,
    divisa: b.divisa,
    tipo: b.tipo,
    ...(b.cuenta ? { cuenta: b.cuenta } : {}),
    subcategoria: b.subcategoria || null,
    nota: b.nota.trim(),
    recurrente: b.recurrente,
    frecuencia: b.frecuencia,
    cada: b.cada,
    fecha: b.fecha,
    hasta: b.recurrente && b.hasta ? b.hasta : null,
    ...diasDeLaFrecuencia(b),
    activo: b.activo,
    // Una suscripción es un gasto que se repite, como en la app.
    suscripcion: b.suscripcion && b.tipo === "expense",
    variable: b.variable,
    aviso_el_dia: b.aviso_el_dia,
    aviso_dias_antes: b.aviso_dias_antes,
    ...(b.comparte ? { compartido: datosDeCompartido(b.compartido!) } : { etiquetas: b.etiquetas }),
    ...(b.foto ? { foto: b.foto } : { logo: b.logo }),
  };
  if (!antes) return todo;
  const out: DatosPago = {};
  if (todo.nombre !== antes.nombre) out.nombre = todo.nombre;
  if (monto !== numeroDe(antes.monto)) out.monto = monto;
  if (b.divisa !== antes.divisa) out.divisa = b.divisa;
  if (b.tipo !== antes.tipo) out.tipo = b.tipo;
  if (b.cuenta !== antes.cuenta) out.cuenta = b.cuenta || null;
  if (b.subcategoria !== antes.subcategoria) out.subcategoria = b.subcategoria || null;
  if (todo.nota !== antes.nota.trim()) out.nota = todo.nota;
  if (b.recurrente !== antes.recurrente) out.recurrente = b.recurrente;
  if (b.frecuencia !== antes.frecuencia) out.frecuencia = b.frecuencia;
  if (b.cada !== antes.cada) out.cada = b.cada;
  if (b.fecha !== antes.fecha) out.fecha = b.fecha;
  if ((b.recurrente ? b.hasta : "") !== (antes.recurrente ? antes.hasta : "")) out.hasta = todo.hasta ?? null;
  const dias = diasDeLaFrecuencia(b);
  const cambio = ["recurrente", "frecuencia", "cada", "fecha", "hasta"].some((k) => k in out) || JSON.stringify(dias) !== JSON.stringify(diasDeLaFrecuencia(antes));
  if (cambio) Object.assign(out, dias);
  if (b.activo !== antes.activo) out.activo = b.activo;
  if (todo.suscripcion !== antes.suscripcion) out.suscripcion = todo.suscripcion;
  if (b.variable !== antes.variable) out.variable = b.variable;
  if (b.aviso_el_dia !== antes.aviso_el_dia) out.aviso_el_dia = b.aviso_el_dia;
  if (b.aviso_dias_antes !== antes.aviso_dias_antes) out.aviso_dias_antes = b.aviso_dias_antes;
  if (!b.comparte && [...b.etiquetas].sort().join() !== [...antes.etiquetas].sort().join()) out.etiquetas = b.etiquetas;
  if (b.foto !== antes.foto) out.foto = b.foto;
  if (!b.foto && (b.logo !== antes.logo || antes.foto)) out.logo = b.logo;
  // El total y el reparto van juntos: tu parte sale de los dos.
  if (b.comparte) {
    if (out.monto !== undefined || !antes.comparte || JSON.stringify(datosDeCompartido(b.compartido!)) !== JSON.stringify(antes.compartido && datosDeCompartido(antes.compartido))) Object.assign(out, { monto, compartido: todo.compartido });
  } else if (antes.comparte) Object.assign(out, { monto, compartido: null, cuenta: b.cuenta });
  return out;
}

const hoyLocal = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};

/** Los días de la semana, desde el primero que la persona tiene elegido: la letra, y el nombre entero para quien lo escucha. */
function DiasDeLaSemana({ valor, onChange }: { valor: readonly number[]; onChange: (v: number[]) => void }) {
  const primero = prefs().primerDia;
  const orden = Array.from({ length: 7 }, (_, i) => ((primero - 1 + i) % 7) + 1);
  const letra = new Intl.DateTimeFormat(locale(), { weekday: "narrow", timeZone: "UTC" });
  const nombre = new Intl.DateTimeFormat(locale(), { weekday: "long", timeZone: "UTC" });
  return (
    <div className="fm-campo fm-col">
      <span>{tf.queDias}</span>
      <div className="fm-semana" role="group" aria-label={tf.queDias}>
        {orden.map((d) => {
          const dia = new Date(Date.UTC(2028, 0, 1 + d));
          const puesto = valor.includes(d);
          return (
            <button
              key={d}
              type="button"
              aria-pressed={puesto}
              aria-label={nombre.format(dia)}
              title={nombre.format(dia)}
              // Como en la app, siempre queda uno.
              onClick={() => (puesto ? valor.length > 1 && onChange(valor.filter((x) => x !== d)) : onChange([...valor, d].sort((a, b) => a - b)))}
            >
              {letra.format(dia)}
            </button>
          );
        })}
      </div>
    </div>
  );
}

const hastaN = (n: number) => Array.from({ length: n }, (_, i) => i + 1);
const nombreDelMes = (m: number) => new Intl.DateTimeFormat(locale(), { month: "long", timeZone: "UTC" }).format(new Date(Date.UTC(2028, m - 1, 1)));

/**
 * La hoja para crear (`id` null) o editar un pago planificado. Referencias de Mobbin: el formulario lateral de Expensify
 * (monto con su moneda arriba, fecha y cuenta debajo), el «Se repite cada…» de Contra, y los días de la semana en fila de
 * Microsoft Teams y Bonsai. `hoy`: el de la persona, en la zona de su cuenta.
 */
export function HojaFormPago({ id, divisa, hoy: hoyDado, inicial, desde, onCerrar, onGuardado }: { id: string | null; divisa: string; hoy?: string; /** Al crear, lo que llega escrito. */ inicial?: Partial<BorradorPago>; /** Nace de un registro, que será su primer pago. */ desde?: { registro: string; inicial: PagoDesdeRegistro }; onCerrar: () => void; /** `primera`: al crear, el primer día que cae. */ onGuardado: (id: string, mensaje: string, primera?: string) => void }) {
  const hoy = hoyDado ?? hoyLocal();
  const [estado, setEstado] = useState<"cargando" | "error" | "listo">(id ? "cargando" : "listo");
  const [b, setB] = useState<BorradorPago>(() => (desde ? borradorDeRegistro(desde.inicial) : { ...borradorDePago(null, divisa, hoy), ...inicial }));
  const [antes, setAntes] = useState<BorradorPago | null>(null);
  const [bloqueado, setBloqueado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const nombreRef = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const { soloGastos, primerDia: primerDiaSemana } = usePreferencias();
  const [etiquetas, sumarEtiqueta] = useEtiquetas();
  const uid = useId();

  useEffect(() => {
    if (!id) return;
    let vivo = true;
    leerEditable<{ pago: PagoEditable | null }>("pago", id).then(
      async (r) => {
        if (!vivo) return;
        if (!r.pago) return setEstado("error");
        const x = borradorDePago(r.pago, divisa, hoy);
        const c = r.pago.compartido;
        // Sin poder leer el grupo (ya no estás, o no hay conexión), hay que volver a elegirlo.
        if (c) x.compartido = await getJson<GrupoDetalle>(`/api/grupos/detalle?${new URLSearchParams({ id: c.grupo })}`).then((g) => compartidoGuardado(c, x.divisa, g), () => null);
        if (!vivo) return;
        setB(x);
        setAntes(x);
        setBloqueado(r.pago.bloqueado);
        setEstado("listo");
      },
      () => vivo && setEstado("error"),
    );
    return () => {
      vivo = false;
    };
  }, [id, divisa, hoy]);

  // Lo que faltaba ya se está escribiendo.
  useEffect(() => setError(null), [b]);
  const alCompartir = useCallback((compartido: CompartidoEscrito | null) => setB((x) => ({ ...x, compartido })), []);
  const poner = <K extends keyof BorradorPago>(k: K, v: BorradorPago[K]) => setB((x) => ({ ...x, [k]: v }));
  const ponerDias = (v: Partial<Dias>) => setB((x) => ({ ...x, ...v, dias_elegidos: true }));
  const o = opciones && opciones !== "error" ? opciones : null;
  // La cuenta de uno compartido es solo con qué lo pagas tú: en la moneda del gasto.
  const cuentas = (o?.cuentas ?? []).filter((c) => (!c.archivada || c.id === b.cuenta) && (!b.compartido || !b.comparte || c.divisa === b.compartido.divisa));
  const moneda = b.comparte ? (b.compartido?.divisa ?? b.divisa) : b.divisa;
  /** Un gasto que se repite puede ser una suscripción; uno que nace de un registro no se comparte. */
  const esGasto = b.tipo === "expense";
  const montoEscrito = numeroDe(b.monto);
  const resumen = resumenDePago(b, montoEscrito && montoEscrito > 0 ? moneyCompleto(montoEscrito, moneda) : null, b.variable, hoy, primerDiaSemana);
  /** La moneda es la de la cuenta (PAGO-27); la del registro solo mientras siga en su cuenta. */
  const alElegirCuenta = (cuenta: string) => {
    const c = cuentas.find((x) => x.id === cuenta);
    const deRegistro = desde && cuenta === (desde.inicial.cuenta ?? "") ? desde.inicial.divisa : null;
    setB((x) => ({ ...x, cuenta, divisa: deRegistro ?? (antes && !antes.comparte && cuenta === antes.cuenta ? antes.divisa : (c?.divisa ?? x.divisa)) }));
  };
  const grupos = (o?.categorias ?? []).filter((c) => c.es_ingreso === (b.tipo === "income"));
  const unidades: Record<Frecuencia, string> = { daily: tf.dias, weekly: tf.semanas, monthly: tf.meses, yearly: tf.anios };

  const enviar = async () => {
    if (ocupado || estado !== "listo" || bloqueado) return;
    if (!b.nombre.trim()) {
      setError(tcf.errores.nombre);
      nombreRef.current?.focus();
      return;
    }
    // La fecha de uno que nace de un registro es la del registro, que puede haber pasado.
    // Una cuenta de otra moneda que quedó elegida de antes de compartirlo: en pantalla ya no está.
    const escrito = b.comparte && o && !cuentas.some((c) => c.id === b.cuenta) ? { ...b, cuenta: "" } : b;
    const datos = datosDePago(escrito, antes, desde ? undefined : hoy);
    if (typeof datos === "string") return setError(({ ...tf.errores, subcategoria: tl.eligeSubcategoria, grupo: tl.eligeGrupo, reparto: tl.eligeDivision } as Record<string, string>)[datos]!);
    setOcupado(true);
    setError(null);
    try {
      const r = desde ? await guardarRecurrente(desde.registro, datos) : await guardarPago(id, datos);
      onGuardado(r.id, r.creada ? tf.creado : tcf.guardada, id ? undefined : primerDia(b, primerDiaSemana));
    } catch (err) {
      setError(textoDeFallo(err, { nombre: tcf.errores.nombre, monto: tf.errores.monto, cuenta: b.comparte ? tl.otraMoneda : tf.errores.cuenta, subcategoria: tl.eligeSubcategoria, grupo: tl.eligeGrupo, reparto: tl.eligeDivision, fecha: id || desde ? tf.errores.fecha : tf.errores.fechaPasada, hasta: tf.errores.hasta, divisa: tcf.errores.divisa }));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={nombreRef}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{id ? tf.tituloEditar : desde ? ta.hacerRecurrente : tf.tituloNuevo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {estado === "cargando" ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" style={{ width: "60%" }} />
        </div>
      ) : estado === "error" ? (
        <p className="empty" role="status">
          {tp.noEncontrado}
        </p>
      ) : (
        <div className="fm-form">
          {bloqueado ? <p className="note-y">{tf.bloqueado}</p> : null}
          <fieldset className="fm-form" disabled={bloqueado} style={{ border: 0, padding: 0, margin: 0, minWidth: 0 }}>
            <Campos>
              {/* Con «Solo gastos» no se elige: uno nuevo es un gasto y uno que ya existe conserva su tipo. */}
              {soloGastos ? null : (
                <Segmentos
                  etiqueta={tf.tipo}
                  valor={b.tipo}
                  onChange={(v) => setB((x) => ({ ...x, tipo: v, subcategoria: "", comparte: v === "expense" && x.comparte }))}
                  opciones={[
                    { v: "expense", texto: tf.gasto },
                    { v: "income", texto: tf.ingreso },
                  ]}
                />
              )}
              <Campo etiqueta={tcf.nombre} htmlFor={`${uid}-n`}>
                <input id={`${uid}-n`} ref={nombreRef} value={b.nombre} placeholder={tf.nombreEj} autoComplete="off" onChange={(e) => poner("nombre", e.target.value)} />
              </Campo>
              <Campo etiqueta={`${b.comparte ? tl.totalDeFactura : tf.monto} (${moneda})`} htmlFor={`${uid}-a`}>
                <input id={`${uid}-a`} inputMode="decimal" value={b.monto} placeholder="0.00" autoComplete="off" onChange={(e) => poner("monto", e.target.value)} />
              </Campo>
              <Interruptor etiqueta={tl.variable} nota={tl.variableNota} valor={b.variable} onChange={(v) => poner("variable", v)} />
              <Campo etiqueta={tp.cuenta} htmlFor={`${uid}-c`}>
                <select id={`${uid}-c`} value={cuentas.some((c) => c.id === b.cuenta) ? b.cuenta : ""} onChange={(e) => alElegirCuenta(e.target.value)}>
                  <option value="">{opciones === null ? t.cargando : "—"}</option>
                  {cuentas.map((c) => (
                    <option key={c.id} value={c.id}>
                      {named(c.nombre)}
                    </option>
                  ))}
                </select>
              </Campo>
              <Campo etiqueta={tf.subcategoria} htmlFor={`${uid}-s`}>
                <select id={`${uid}-s`} value={b.subcategoria} onChange={(e) => poner("subcategoria", e.target.value)}>
                  <option value="">{b.comparte ? tf.sinSubcategoria : "—"}</option>
                  {grupos.map((g) => (
                    <optgroup key={g.id} label={named(g.nombre)}>
                      {g.subcategorias
                        .filter((x) => !x.oculta || x.id === b.subcategoria)
                        .map((x) => (
                          <option key={x.id} value={x.id}>
                            {named(x.nombre)}
                          </option>
                        ))}
                    </optgroup>
                  ))}
                </select>
              </Campo>
              {b.comparte ? null : (
                <div className="fm-campo fm-col">
                  <span>{tl.etiquetas}</span>
                  <SelectorEtiquetas catalogo={etiquetas} elegidas={b.etiquetas} onCambio={(v) => poner("etiquetas", v)} onCrear={sumarEtiqueta} />
                </div>
              )}
              <SelectorLogo nombre={b.nombre} valor={{ logo: b.logo, foto: b.foto }} onChange={(v) => setB((x) => ({ ...x, ...v }))} />
            </Campos>
            {esGasto && !desde ? (
              <CompartirPago activo={b.comparte} valor={b.compartido} total={montoEscrito} onActivo={(v) => setB((x) => ({ ...x, comparte: v, compartido: v ? x.compartido : null }))} onChange={alCompartir} />
            ) : null}
            <Campos>
              {esGasto ? <Interruptor etiqueta={tl.suscripcion} valor={b.suscripcion} onChange={(v) => poner("suscripcion", v)} /> : null}
              <Segmentos
                etiqueta={tf.cuando}
                opciones={[
                  { v: "una", texto: tf.unaVez },
                  { v: "repetir", texto: tf.repetir },
                ]}
                valor={b.recurrente ? "repetir" : "una"}
                onChange={(v) => poner("recurrente", v === "repetir")}
              />
              {b.recurrente ? (
                <Campo etiqueta={tf.cada} htmlFor={`${uid}-cada`}>
                  <span className="fm-cada">
                    <input id={`${uid}-cada`} type="number" min={1} max={CADA_MAX[b.frecuencia]} value={b.cada} onChange={(e) => poner("cada", Math.max(1, Math.min(CADA_MAX[b.frecuencia], Math.round(Number(e.target.value) || 1))))} />
                    <select aria-label={tp.frecuencia} value={b.frecuencia} onChange={(e) => setB((x) => ({ ...x, frecuencia: e.target.value as Frecuencia, cada: Math.min(x.cada, CADA_MAX[e.target.value as Frecuencia]) }))}>
                      {FRECUENCIAS.map((f) => (
                        <option key={f} value={f}>
                          {unidades[f]}
                        </option>
                      ))}
                    </select>
                  </span>
                </Campo>
              ) : null}
              {b.recurrente && b.frecuencia === "weekly" ? <DiasDeLaSemana valor={b.dias_semana} onChange={(v) => ponerDias({ dias_semana: v })} /> : null}
              {b.recurrente && b.frecuencia === "monthly" ? (
                <Campo etiqueta={tp.diaDelMes} htmlFor={`${uid}-dm`}>
                  <select id={`${uid}-dm`} value={b.dia_del_mes} onChange={(e) => ponerDias({ dia_del_mes: Number(e.target.value) })}>
                    {hastaN(31).map((d) => (
                      <option key={d} value={d}>
                        {d}
                      </option>
                    ))}
                  </select>
                </Campo>
              ) : null}
              {b.recurrente && b.frecuencia === "yearly" ? (
                <Campo etiqueta={tf.fechaAnual}>
                  <span className="fm-anual">
                    <select aria-label={`${tf.fechaAnual}: ${tp.dia}`} value={b.dia_anual} onChange={(e) => ponerDias({ dia_anual: Number(e.target.value) })}>
                      {hastaN(maxDayOfMonth(b.mes_anual)).map((d) => (
                        <option key={d} value={d}>
                          {d}
                        </option>
                      ))}
                    </select>
                    <select
                      aria-label={`${tf.fechaAnual}: ${tf.mes}`}
                      value={b.mes_anual}
                      onChange={(e) => {
                        const m = Number(e.target.value);
                        ponerDias({ mes_anual: m, dia_anual: Math.min(b.dia_anual, maxDayOfMonth(m)) });
                      }}
                    >
                      {hastaN(12).map((m) => (
                        <option key={m} value={m}>
                          {nombreDelMes(m)}
                        </option>
                      ))}
                    </select>
                  </span>
                </Campo>
              ) : null}
              <Campo etiqueta={b.recurrente ? tf.primeraFecha : tf.fecha} htmlFor={`${uid}-f`}>
                <input id={`${uid}-f`} type="date" value={b.fecha} min={id || desde ? undefined : hoy} onChange={(e) => setB((x) => conFecha(x, e.target.value))} />
              </Campo>
              {b.recurrente ? (
                <Campo etiqueta={tf.hasta} htmlFor={`${uid}-h`}>
                  <input id={`${uid}-h`} type="date" value={b.hasta} min={b.fecha || undefined} aria-describedby={`${uid}-hn`} onChange={(e) => poner("hasta", e.target.value)} />
                </Campo>
              ) : null}
            </Campos>
            {b.recurrente && !b.hasta ? (
              <p className="fm-nota" id={`${uid}-hn`}>
                {tf.sinFin}
              </p>
            ) : null}
            <Campos>
              <Interruptor etiqueta={tl.avisoDia} valor={b.aviso_el_dia} onChange={(v) => poner("aviso_el_dia", v)} />
              <Campo etiqueta={tl.avisoAntes} htmlFor={`${uid}-av`}>
                <select id={`${uid}-av`} value={b.aviso_dias_antes} onChange={(e) => poner("aviso_dias_antes", Number(e.target.value))}>
                  {[...new Set([...DIAS_DE_AVISO, b.aviso_dias_antes])].sort((x, y) => x - y).map((n) => (
                    <option key={n} value={n}>
                      {n === 0 ? tl.desactivado : tp.diasAntes(n)}
                    </option>
                  ))}
                </select>
              </Campo>
            </Campos>
            <Campos>
              <Campo etiqueta={tp.nota} htmlFor={`${uid}-no`}>
                <input id={`${uid}-no`} value={b.nota} autoComplete="off" onChange={(e) => poner("nota", e.target.value)} />
              </Campo>
              <Interruptor etiqueta={tf.activo} nota={tf.activoNota} valor={b.activo} onChange={(v) => poner("activo", v)} />
            </Campos>
          </fieldset>
          {resumen ? (
            <p className="pag-resumen" role="status">
              {resumen}
            </p>
          ) : null}
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <div className="fm-acciones">
            <button className="btn-s" type="button" onClick={onCerrar}>
              {tcf.cancelar}
            </button>
            <button className="btn-p" type="submit" disabled={ocupado || bloqueado} aria-busy={ocupado}>
              {ocupado ? tcf.guardando : id ? tcf.guardar : tf.nuevo}
            </button>
          </div>
        </div>
      )}
    </Hoja>
  );
}

