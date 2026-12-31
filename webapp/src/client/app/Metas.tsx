/**
 * Metas, el cuarto chip de Planificación (lote 13 de la auditoría del 16-dic-2026). En lectura: lo que llevas, lo que hay
 * sin asignar, cada meta con su barra y cuándo llegas, las cumplidas y, al abrir una, cuánto necesitas al mes, de qué
 * cuentas sale y sus movimientos. Las cifras las calcula el servidor (`worker/lecturas/metas.ts`) con las reglas del
 * iPhone (`MetasListView` y `MetaDetailView`).
 *
 * Rediseño del 28-dic-2026: una tarjeta por meta, en dos columnas, con lo que llevas, cuándo llegas y tu ritmo.
 *
 * Todo llega de una vez, así que abrir una meta no pide nada. El detalle se abre al costado en una ventana ancha y en una
 * hoja en el resto, como en Cuotas; la dirección dice cuál es (`/metas/<id>`).
 *
 * Mientras la nube no deje leer las metas (`disponible: false`), el chip lo dice y lo demás de Planificación sigue igual.
 *
 * Escritura directa, parte 5: «Nueva meta» arriba de la lista y, en el detalle, «Agregar», «Retirar», «Editar» y
 * «Borrar» (con segundo toque), directo en la nube. Agregar y retirar no crean registros: el dinero ya está en la cuenta,
 * solo pasa de «sin asignar» a la meta o al revés, con el mismo tope que la app.
 *
 * Desde YAL-851 (`MetasDinero.tsx`): «Usar» el dinero, «Repartir» lo sin asignar, decir de qué meta salió lo que bajó una cuenta,
 * empezar una meta con lo que ya hay y la hoja de cada cuenta con su TREA y sus intereses.
 *
 * Desde YAL-871, con las palabras y las reglas de la app: la fecha va de hoy en adelante, el formulario dice si lo mensual alcanza,
 * a una meta cumplida no se le agrega y, sin cuentas, lo primero es crear una.
 */
import { useEffect, useId, useRef, useState, useSyncExternalStore, type ReactNode } from "react";
import { Check, ChevronRight, Minus, Pencil, Plus, ShoppingBag, X } from "lucide-react";
import { tCuentas } from "../i18n/areas/cuentas";
import { locale, localeNumeros, texts } from "../i18n";
import { avisosAlPie } from "../i18n/areas/comun";
import { tMetas as tm, tMetasRitmo as tr } from "../i18n/areas/metas";
import { tDinero as td } from "../i18n/areas/metas-dinero";
import { tNavegacion } from "../i18n/areas/navegacion";
import { cents, importe, necesitasAlMes } from "../../worker/lecturas/metasCalculo";
import type { MetaLeida, Metas as Data, MovimientoDeMeta } from "../../worker/lecturas/metas";
import { borrarPlanificacion, getJson, guardarMeta, leerEditable, moverEnMeta, type DatosMeta, type DisponibleEnCuenta, type MetaEditable } from "./api";
import { BotonBorrar, Campo, Campos, Interruptor, numeroDe, Segmentos, SelectorColor, SelectorMultiple, textoDeFallo, useOpciones } from "./formulario";
import "./formulario.css";
import { money, moneyCompleto, named } from "./format";
import { Hoja } from "./Hoja";
import { HojaCuentaDeMetas, HojaSalio, HojaUsar, inicialDe, ParaEmpezar } from "./MetasDinero";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { escribirDireccion, nav, type Direccion } from "./navegacion";
import { avance, laQueCasiLlega } from "./planes";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import "./metas.css";

const t = texts();

// ─── Formatos ──────────────────────────────────────────────────────────────────────────────────────────────────

const conFormato = (o: Intl.DateTimeFormatOptions) => {
  const f = new Intl.DateTimeFormat(locale(), o);
  return (d: string) => f.format(new Date(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10)) || 1));
};
/** «sep 2027», el mes de una lista; «septiembre de 2027», el de una frase; «sep», el de una barra; «15 ene». */
const mes = conFormato({ month: "short", year: "numeric" });
const mesLargo = conFormato({ month: "long", year: "numeric" });
const mesCorto = conFormato({ month: "short" });
const dia = conFormato({ day: "numeric", month: "short", year: "numeric" });
const porcentaje = (v: number) => new Intl.NumberFormat(localeNumeros(), { style: "percent", maximumFractionDigits: 2 }).format(v);

/** Las iniciales del círculo de la meta (`MetaFilaTexto.iniciales`). */
export function iniciales(nombre: string): string {
  const letras = nombre
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((p) => [...p][0]!.toLocaleUpperCase(locale()))
    .join("");
  return letras || "·";
}

/** Blanco o negro sobre el color de la meta, el que se lea mejor. */
function tintaSobre(hex: string): string {
  const n = parseInt(hex.slice(1), 16);
  const lin = (c: number) => {
    const s = c / 255;
    return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  };
  const l = 0.2126 * lin((n >> 16) & 255) + 0.7152 * lin((n >> 8) & 255) + 0.0722 * lin(n & 255);
  return (1.05 / (l + 0.05)) >= ((l + 0.05) / 0.05) ? "#fff" : "#000";
}

/** «Cumplida», «A tu ritmo llegas en sep 2027», «Vas a tiempo…» o «Te faltan … al mes para jul 2027». */
export function subtitulo(m: MetaLeida): string {
  if (m.cumplida) return tm.rowDone;
  if (!m.fecha) return m.llegas ? tm.rowArrives(mes(m.llegas)) : tm.rowNever;
  const objetivo = m.fecha.slice(0, 7);
  if (m.llegas && m.llegas <= objetivo) return tm.rowOnTime(mes(m.llegas));
  return tm.rowShort(money(m.necesitas ?? 0, m.divisa), mes(objetivo));
}

/** La frase de la proyección del detalle (`MetaDetailView.fraseProyeccion`). */
export function fraseProyeccion(m: MetaLeida): string {
  if (!m.fecha) return m.llegas ? tm.detailArrives(mesLargo(m.llegas)) : tm.detailNever;
  const objetivo = m.fecha.slice(0, 7);
  if (m.llegas && m.llegas <= objetivo) return tm.detailEarly(mesLargo(m.llegas));
  return tm.detailNeeds(mesLargo(objetivo), moneyCompleto(m.necesitas ?? 0, m.divisa));
}

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

const COLOR_META = "#0E9F8A";

/** Del color de la meta. */
function Barra({ m }: { m: MetaLeida }) {
  return (
    <span className="bar met-bar" aria-hidden="true">
      <i style={{ width: `${Math.round(Math.min(1, Math.max(0, avance(m))) * 1000) / 10}%`, background: m.color ?? COLOR_META }} />
    </span>
  );
}

function Circulo({ m }: { m: MetaLeida }) {
  const fondo = m.color ?? COLOR_META;
  return (
    <span className="met-ini" aria-hidden="true" style={{ background: fondo, color: tintaSobre(fondo) }}>
      {iniciales(m.nombre)}
    </span>
  );
}

/** Hacia abajo: 99.9 % no es 100 %. */
const enteroAbajo = (v: number) => new Intl.NumberFormat(localeNumeros(), { style: "percent", maximumFractionDigits: 0 }).format(Math.floor(v * 100 + 1e-9) / 100);

/** Toda la tarjeta abre el detalle (el botón del nombre la cubre); «Agregar» va encima. */
function TarjetaMeta({ m, abierta, onOpen, onAgregar }: { m: MetaLeida; abierta: boolean; onOpen: () => void; onAgregar: () => void }) {
  const cuentas = m.por_cuenta.map((c) => c.nombre).filter((n): n is string => n !== null);
  return (
    <section className={`cd met-t${abierta ? " abierta" : ""}`} aria-label={named(m.nombre)}>
      <header>
        <Circulo m={m} />
        <h2>
          <button className="met-abre" type="button" data-id={m.id} onClick={onOpen} aria-current={abierta ? "true" : undefined}>
            {named(m.nombre)}
          </button>
        </h2>
      </header>
      <Monto importe={m.actual} divisa={m.divisa} tam="grande" className="amt" />
      <p className="met-de amt-s">{tm.heroOf(money(m.objetivo, m.divisa))}</p>
      <Barra m={m} />
      <p className="met-llegas amt-s">{m.cumplida ? tm.detailDoneNotice : subtitulo(m)}</p>
      {m.cumplida ? null : <p className="met-ritmo amt-s">{tr.ritmo(money(m.ritmo, m.divisa))}</p>}
      {cuentas.length ? <p className="met-ritmo">{cuentas.map(named).join(" · ")}</p> : null}
      {m.cumplida ? null : (
        <div className="met-acc">
          <button className="btn-s" type="button" onClick={onAgregar} aria-label={`${tm.actionAdd}: ${named(m.nombre)}`}>
            <Plus aria-hidden={true} focusable={false} />
            {tm.actionAdd}
          </button>
        </div>
      )}
    </section>
  );
}

/** «En tus metas S/ 1,000 de S/ 6,000», una cifra por divisa con su barra, con cuántas son y la tasa de ahorro del mes. */
function Cabecera({ d }: { d: Data }) {
  const porDivisa = new Map<string, { actual: number; objetivo: number }>();
  for (const m of d.metas) {
    const s = porDivisa.get(m.divisa) ?? { actual: 0, objetivo: 0 };
    porDivisa.set(m.divisa, { actual: s.actual + m.actual, objetivo: s.objetivo + m.objetivo });
  }
  const pie = [tm.heroCount(d.metas.length), d.tasa_de_ahorro !== null ? tm.heroRate(porcentaje(d.tasa_de_ahorro)) : null].filter(Boolean).join(" · ");
  return (
    <div className="met-res">
      <span>{tm.heroLabel}</span>
      {[...porDivisa].sort(([a], [b]) => a.localeCompare(b)).map(([divisa, s]) => (
        <span className="met-cifra" key={divisa}>
          <Monto importe={s.actual} divisa={divisa} tam="media" className="amt" /> <span className="amt-s">{tm.heroOf(money(s.objetivo, divisa))}</span>
          <span className="bar met-bar" aria-hidden="true">
            <i style={{ width: `${Math.round(Math.min(1, Math.max(0, avance(s))) * 1000) / 10}%` }} />
          </span>
        </span>
      ))}
      <small>{pie}</small>
    </div>
  );
}

interface Abrir {
  abierta: string | null;
  abrir: (id: string) => void;
}

/** Un aviso con su botón al lado. */
function AvisoConAccion({ clase, texto, accion, onAccion }: { clase: string; texto: string; accion: string; onAccion: () => void }) {
  return (
    <div className={`${clase} met-con-accion`}>
      <span className="amt-s">{texto}</span>
      <button className="btn-s" type="button" onClick={onAccion}>
        {accion}
      </button>
    </div>
  );
}

function Lista({ d, abierta, abrir, agregar, repartir, salio, verCuenta }: { d: Data; agregar: (m: MetaLeida) => void; repartir: (cuenta: string) => void; salio: () => void; verCuenta: (cuenta: string) => void } & Abrir) {
  const activas = d.metas.filter((m) => !m.cumplida);
  const cumplidas = d.metas.filter((m) => m.cumplida);
  const nombreDe = (id: string) => named(d.cuentas.find((c) => c.id === id)?.nombre);
  const fila = (m: MetaLeida) => <TarjetaMeta key={m.id} m={m} abierta={abierta === m.id} onOpen={() => abrir(m.id)} onAgregar={() => agregar(m)} />;
  const casi = laQueCasiLlega(activas);
  return (
    <>
      {d.baja ? <AvisoConAccion clase="note-y" texto={tm.dropNotice(moneyCompleto(d.baja.faltan, d.baja.divisa), nombreDe(d.baja.cuenta))} accion={td.deCual} onAccion={salio} /> : null}
      {d.sin_asignar ? (
        paraRepartir(d, d.sin_asignar.cuenta).length > 0 ? (
          <AvisoConAccion clase="met-aviso" texto={tm.unassigned(moneyCompleto(d.sin_asignar.monto, d.sin_asignar.divisa), nombreDe(d.sin_asignar.cuenta))} accion={td.repartir} onAccion={() => repartir(d.sin_asignar!.cuenta)} />
        ) : (
          <p className="met-aviso amt-s">{tm.unassigned(moneyCompleto(d.sin_asignar.monto, d.sin_asignar.divisa), nombreDe(d.sin_asignar.cuenta))}</p>
        )
      ) : null}
      {activas.length > 0 ? <div className="met-grid">{activas.map(fila)}</div> : null}
      {casi ? (
        <GotaDice sitio="presupuestos" estado="hito">
          <b>{tr.vaPor(named(casi.nombre), enteroAbajo(avance(casi)))}</b> <span className="amt-s">{tr.faltan(money(casi.objetivo - casi.actual, casi.divisa))}</span>
        </GotaDice>
      ) : null}
      {d.cuentas.length > 0 ? (
        <section className="cd met-cuentas" aria-label={tm.sectionAccounts}>
          <h2>{tm.sectionAccounts}</h2>
          <div>
            {d.cuentas.map((c) => (
              <button className="met-cuenta" type="button" key={c.id} onClick={() => verCuenta(c.id)}>
                <span className="fila-t">
                  <b>{named(c.nombre)}</b>
                  <span className="amt-s">{[tm.accountBalance(money(c.saldo, c.divisa)), c.trea ? tm.accountRate(porcentaje(c.trea)) : null].filter(Boolean).join(" · ")}</span>
                </span>
                {c.sin_asignar > 0 ? <span className="fila-a met-libre amt-s">{tm.accountUnassigned(money(c.sin_asignar, c.divisa))}</span> : null}
                <ChevronRight aria-hidden={true} focusable={false} />
              </button>
            ))}
          </div>
        </section>
      ) : null}
      {cumplidas.length > 0 ? (
        <section aria-label={tm.sectionDone}>
          <h2 className="met-h">{tm.sectionDone}</h2>
          <div className="met-grid">{cumplidas.map(fila)}</div>
        </section>
      ) : null}
    </>
  );
}

// ─── El detalle ────────────────────────────────────────────────────────────────────────────────────────────────

const ALTO = 90;

/** Las barras: en gris lo que entró, en el color de la app lo proyectado, ✓ en el mes en que llegas. Con su tabla. */
function Proyeccion({ m }: { m: MetaLeida }) {
  const max = Math.max(1, ...m.barras.map((b) => b.monto));
  const frase = fraseProyeccion(m);
  return (
    <figure className="met-fig">
      <div className="met-barras" aria-hidden="true">
        {m.barras.map((b) => (
          <span className="met-col" key={b.mes}>
            {b.llega ? <Check className="met-llega" aria-hidden={true} focusable={false} /> : null}
            <svg viewBox={`0 0 10 ${ALTO}`} preserveAspectRatio="none" focusable="false">
              <rect x={0} y={ALTO - Math.max(4, (ALTO * b.monto) / max)} width={10} height={Math.max(4, (ALTO * b.monto) / max)} rx={2} className={b.proyectada ? "met-proy" : "met-hist"} />
            </svg>
            <small>{mesCorto(`${b.mes}-01`)}</small>
          </span>
        ))}
      </div>
      <table className="solo-lectores">
        <caption>{tm.detailProjection}</caption>
        <thead>
          <tr>
            <th scope="col">{tm.mes}</th>
            <th scope="col">{tm.moveAmount}</th>
          </tr>
        </thead>
        <tbody>
          {m.barras.map((b) => (
            <tr key={b.mes}>
              <th scope="row">{b.proyectada ? `${mesLargo(`${b.mes}-01`)} (${tm.proyectado})` : mesLargo(`${b.mes}-01`)}</th>
              <td>{moneyCompleto(b.monto, m.divisa)}</td>
            </tr>
          ))}
        </tbody>
      </table>
      <figcaption>
        <span className="amt-s">{frase}</span>
        <small className="fade amt-s">{tm.detailRhythm(moneyCompleto(m.ritmo, m.divisa))}</small>
      </figcaption>
    </figure>
  );
}

function nombreDelMovimiento(x: MovimientoDeMeta): string {
  switch (x.tipo) {
    case "agregar":
      return tm.actionAdd;
    case "retirar":
      return tm.actionWithdraw;
    case "usar":
      return tm.actionUse;
    case "interes":
      return tm.interestNote;
    case "baja":
      return tm.bajaMov;
    default:
      return tm.entro;
  }
}

function Detalle({ m }: { m: MetaLeida }) {
  const donde = m.por_cuenta.filter((c) => c.nombre !== null);
  return (
    <>
      <div className="det-top">
        <span className="fade">{tm.detailHero}</span>
        <Monto importe={m.actual} divisa={m.divisa} className="amt det-amt" />
        <Barra m={m} />
        <span className="fade amt-s">{m.fecha ? tm.detailOfFor(moneyCompleto(m.objetivo, m.divisa), mes(m.fecha)) : tm.detailOfNoDate(moneyCompleto(m.objetivo, m.divisa))}</span>
      </div>
      {m.cumplida ? <p className="met-aviso">{tm.detailDoneNotice}</p> : null}
      {donde.length > 0 ? (
        <>
          <h3 className="met-h3">{tm.detailWhere}</h3>
          <div className="det-list">
            {donde.map((c) => (
              <div className="det-row" key={c.id}>
                <span>{named(c.nombre)}</span>
                <span className="amt-s">{money(c.monto, c.divisa)}</span>
              </div>
            ))}
          </div>
        </>
      ) : null}
      {!m.cumplida ? (
        <>
          <h3 className="met-h3">{tm.detailProjection}</h3>
          <Proyeccion m={m} />
        </>
      ) : null}
      <h3 className="met-h3">{tm.detailMonthly}</h3>
      <p className="det-list met-mensual amt-s">{m.mensual > 0 ? tm.perMonth(moneyCompleto(m.mensual, m.divisa)) : moneyCompleto(0, m.divisa)}</p>
      <p className="fm-nota">{tm.detailExplain}</p>
      {m.movimientos.length > 0 ? (
        <>
          <h3 className="met-h3">{tm.movimientos}</h3>
          <ol className="det-list met-movs" aria-label={tm.movimientos}>
            {m.movimientos.map((x, i) => (
              <li key={`${x.tipo}-${x.fecha}-${i}`}>
                <span className="met-mc">
                  <b>{nombreDelMovimiento(x)}</b>
                  <span>{[x.tipo === "entro" ? mes(x.fecha) : dia(x.fecha), x.cuenta ? named(x.cuenta) : null].filter(Boolean).join(" · ")}</span>
                </span>
                <span className={`amt${x.monto > 0 ? " in" : ""}`}>{moneyCompleto(x.monto, x.divisa, { sign: true })}</span>
              </li>
            ))}
          </ol>
        </>
      ) : null}
    </>
  );
}

/** El detalle, o que ya no está (un enlace a una meta borrada). */
function Ficha({ m, acciones, herramientas }: { m: MetaLeida | null; acciones?: ReactNode; herramientas?: ReactNode }) {
  return (
    <>
      <div className="det-h">
        <h2>{m ? named(m.nombre) : tm.chip}</h2>
        {acciones}
      </div>
      {m ? herramientas : null}
      {m ? (
        <Detalle m={m} />
      ) : (
        <p className="empty" role="status">
          {tNavegacion.registroNoEsta}
        </p>
      )}
    </>
  );
}

// ─── La pantalla ───────────────────────────────────────────────────────────────────────────────────────────────

/** Desde qué ancho el detalle va al costado: el de Registros y el Panel. */
const mq = () => window.matchMedia("(min-width: 1121px)");
const seguirAncho = (f: () => void) => {
  const m = mq();
  m.addEventListener("change", f);
  return () => m.removeEventListener("change", f);
};

const url = (id?: string) => escribirDireccion({ sec: "metas", id }, "panel");

/** Las metas a las que se les puede agregar dinero de esa cuenta: las que la usan y aún no se cumplen. */
const paraRepartir = (d: Data, cuenta: string) => d.metas.filter((m) => !m.cumplida && m.por_cuenta.some((c) => c.id === cuenta && c.nombre !== null));

export function Metas({ dir, refresco, onCambio }: { dir: Direccion; refresco: number; onCambio: () => void }) {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const ancho = useSyncExternalStore(seguirAncho, () => mq().matches);
  const reintentar = () => setIntento((n) => n + 1);
  const [formulario, setFormulario] = useState<{ id: string | null } | null>(null);
  /** Con `cuenta`, «Repartir»: la cuenta viene puesta y se elige la meta. */
  const [moviendo, setMoviendo] = useState<{ m: MetaLeida; tipo: "agregar" | "retirar"; cuenta?: string } | null>(null);
  const [usando, setUsando] = useState<MetaLeida | null>(null);
  const [saliendo, setSaliendo] = useState(false);
  const [cuentaVista, setCuentaVista] = useState<string | null>(null);
  const [aviso, setAviso] = useState<string | null>(null);
  // Con el detalle al costado, el foco va con él, y al cerrar vuelve a la meta.
  const costado = useRef<HTMLElement>(null);
  const par = useRef<HTMLDivElement>(null);
  const antes = useRef<string | null>(null);
  useEffect(() => {
    const previa = antes.current;
    antes.current = dir.id;
    if (!ancho || previa === dir.id) return;
    if (dir.id) costado.current?.focus({ preventScroll: true });
    else if (previa) par.current?.querySelector<HTMLElement>(`[data-id="${CSS.escape(previa)}"]`)?.focus({ preventScroll: true });
  }, [dir.id, ancho]);
  const trasCambio = (mensaje: string) => {
    setAviso(mensaje);
    reintentar();
    onCambio();
  };

  useEffect(() => {
    setError(false);
    return pedir(getJson<Data>("/api/metas"), setData, () => setError(true));
  }, [pedir, intento, refresco]);

  if (error && !data) return <NoCargo onRetry={reintentar} />;
  if (!data) {
    return (
      <div className="cd" aria-busy="true">
        <div className="skel" style={{ width: "30%" }} />
        <div className="skel" style={{ width: "55%", height: 30 }} />
        <div className="skel" />
      </div>
    );
  }
  if (!data.disponible) {
    return (
      <section className="cd">
        <Vacio estado="ayuda" titulo={tm.noDisponibleTitulo} texto={tm.noDisponible} />
      </section>
    );
  }

  const pedida = dir.id === null ? null : (data.metas.find((m) => m.id === dir.id) ?? null);
  const abrir = (id: string) => nav().ir(url(id), { reemplazar: dir.id !== null });
  const cerrar = () => nav().cerrar(url());
  const lineas = [...(data.sin.includes("trea") ? [tm.sinTrea] : []), ...(data.sin.includes("usos") ? [tm.sinUsos] : []), ...avisosAlPie(data.avisos, data.incompleto)];

  const herramientas = (m: MetaLeida) => (
    <AccionesDeMeta
      key={m.id}
      m={m}
      onMover={(tipo) => setMoviendo({ m, tipo })}
      onUsar={() => setUsando(m)}
      onEditar={() => setFormulario({ id: m.id })}
      onBorrada={(msg) => {
        trasCambio(msg);
        nav().cerrar(url());
      }}
    />
  );
  const deLaCuenta = data.cuentas.find((c) => c.id === cuentaVista);
  const hojas = (
    <>
      {formulario ? (
        <HojaFormMeta
          id={formulario.id}
          hoy={data.hoy}
          lleva={data.metas.find((m) => m.id === formulario.id)?.actual ?? 0}
          onCerrar={() => setFormulario(null)}
          onGuardado={(nueva, msg) => {
            setFormulario(null);
            trasCambio(msg);
            if (!formulario.id) abrir(nueva);
          }}
        />
      ) : null}
      {moviendo ? (
        <HojaMover
          m={moviendo.m}
          tipo={moviendo.tipo}
          cuenta={moviendo.cuenta}
          d={data}
          onCerrar={() => setMoviendo(null)}
          onMovido={() => {
            setMoviendo(null);
            trasCambio(tm.form.movido);
          }}
        />
      ) : null}
      {usando ? (
        <HojaUsar
          m={usando}
          hoy={data.hoy}
          onCerrar={() => setUsando(null)}
          onHecho={() => {
            setUsando(null);
            trasCambio(tm.form.movido);
          }}
        />
      ) : null}
      {saliendo ? (
        <HojaSalio
          d={data}
          onCerrar={() => setSaliendo(false)}
          onHecho={(queda) => {
            if (!queda) setSaliendo(false);
            trasCambio(tm.form.movido);
          }}
        />
      ) : null}
      {deLaCuenta ? (
        <HojaCuentaDeMetas
          c={deLaCuenta}
          hoy={data.hoy}
          onCerrar={() => setCuentaVista(null)}
          onGuardado={() => {
            setCuentaVista(null);
            trasCambio(tcf.guardada);
          }}
          onInteres={() => {
            setCuentaVista(null);
            trasCambio(tm.form.movido);
          }}
        />
      ) : null}
    </>
  );

  const nueva = (
    <button className="btn-p met-nueva" type="button" onClick={() => setFormulario({ id: null })}>
      <Plus aria-hidden={true} focusable={false} />
      {tm.form.nueva}
    </button>
  );
  const vacia = data.metas.length === 0;
  const lista = (
    <div className="met-lista">
      {vacia ? null : (
        <div className="met-cab">
          <Cabecera d={data} />
          {nueva}
        </div>
      )}
      {aviso ? (
        <p className="pl-aviso" role="status">
          {aviso}
        </p>
      ) : null}
      {vacia ? (
        <section className="cd">
          {data.sin_cuentas ? (
            // Con botón, a diferencia de la app: en la web, sin cuentas no hay otra entrada a Cuentas a la vista.
            <Vacio
              estado="ayuda"
              titulo={tm.noAccountsTitle}
              texto={tm.noAccountsMessage}
              accion={
                <button className="btn-p" type="button" onClick={() => nav().ir(escribirDireccion({ sec: "cuentas" }, "panel"))}>
                  {tCuentas.cuentas}
                </button>
              }
            />
          ) : (
            <Vacio de="metas" accion={nueva} />
          )}
        </section>
      ) : (
        <Lista d={data} abierta={pedida?.id ?? null} abrir={abrir} agregar={(m) => setMoviendo({ m, tipo: "agregar" })} repartir={(cuenta) => setMoviendo({ m: paraRepartir(data, cuenta)[0]!, tipo: "agregar", cuenta })} salio={() => setSaliendo(true)} verCuenta={setCuentaVista} />
      )}
      {lineas.length > 0 ? <p className="note-y">{lineas.join(" ")}</p> : null}
      <p className="fade small">{tm.form.nota}</p>
    </div>
  );
  const ficha = (
    <Ficha
      m={pedida}
      herramientas={pedida ? herramientas(pedida) : null}
      acciones={
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      }
    />
  );
  const nombre = pedida ? named(pedida.nombre) : tm.chip;

  return (
    <>
      {error ? <Desactualizado onRetry={reintentar} /> : null}
      <div className={`met-par${ancho && dir.id !== null ? " con" : ""}`} ref={par}>
        {lista}
        {ancho && dir.id !== null ? (
          <aside className="reg-det" aria-label={nombre} tabIndex={0} ref={costado}>
            {ficha}
          </aside>
        ) : null}
      </div>
      {!ancho && dir.id !== null ? (
        <Hoja className="det-sheet" etiqueta={nombre} onClose={cerrar}>
          {ficha}
        </Hoja>
      ) : null}
      {hojas}
    </>
  );
}

// ─── Crear, editar, mover y borrar (escritura directa, parte 5) ──────────────────────────────────────────────────

const tf = tm.form;
const tcf = tCuentas.form;

/** «Agregar», «Retirar», «Usar», «Editar» y «Eliminar meta» del detalle. Agregar, mientras no se cumple; retirar y usar, si tiene algo apartado. */
function AccionesDeMeta({ m, onMover, onUsar, onEditar, onBorrada }: { m: MetaLeida; onMover: (tipo: "agregar" | "retirar") => void; onUsar: () => void; onEditar: () => void; onBorrada: (mensaje: string) => void }) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const tiene = m.por_cuenta.some((c) => c.monto > 0);
  const borrar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await borrarPlanificacion("metas", m.id);
      onBorrada(tf.borrada);
    } catch (err) {
      setError(textoDeFallo(err, {}));
      setOcupado(false);
    }
  };
  return (
    <>
      <div className="pl-acciones">
        <button className="btn-s" type="button" onClick={() => onMover("agregar")} disabled={m.cumplida}>
          <Plus aria-hidden={true} focusable={false} />
          {tm.actionAdd}
        </button>
        <button className="btn-s" type="button" onClick={() => onMover("retirar")} disabled={!tiene}>
          <Minus aria-hidden={true} focusable={false} />
          {tm.actionWithdraw}
        </button>
        <button className="btn-s" type="button" onClick={onUsar} disabled={!m.por_cuenta.some((c) => c.monto > 0 && c.nombre !== null)}>
          <ShoppingBag aria-hidden={true} focusable={false} />
          {tm.actionUse}
        </button>
        <button className="btn-s" type="button" onClick={onEditar}>
          <Pencil aria-hidden={true} focusable={false} />
          {tcf.editar}
        </button>
        <BotonBorrar texto={tf.borrar} seguro={tf.borrarSeguro} ocupado={ocupado} onBorrar={() => void borrar()} />
      </div>
      <p className="fm-nota">{tf.borrarNota}</p>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
    </>
  );
}

interface BorradorM {
  nombre: string;
  objetivo: string;
  mensual: string;
  fecha: string;
  color: string;
  cuentas: string[];
}

function borradorDeM(m: MetaEditable | null): BorradorM {
  if (!m) return { nombre: "", objetivo: "", mensual: "", fecha: "", color: COLOR_META, cuentas: [] };
  return { nombre: m.nombre, objetivo: String(m.objetivo), mensual: m.mensual > 0 ? String(m.mensual) : "", fecha: m.fecha ?? "", color: (m.color ?? COLOR_META).toUpperCase(), cuentas: m.cuentas };
}

/** Del formulario a lo que se manda: al crear, todo; al editar, solo lo que cambió. */
export function datosDeMeta(b: BorradorM, antes: BorradorM | null): DatosMeta | "objetivo" | "mensual" | "cuentas" {
  const objetivo = numeroDe(b.objetivo);
  if (objetivo === null || objetivo <= 0) return "objetivo";
  const mensual = b.mensual.trim() === "" ? 0 : numeroDe(b.mensual);
  if (mensual === null) return "mensual";
  if (b.cuentas.length === 0) return "cuentas";
  const todo: DatosMeta = { nombre: b.nombre.trim(), objetivo, mensual, fecha: b.fecha || null, color: b.color, cuentas: b.cuentas };
  if (!antes) return todo;
  const out: DatosMeta = {};
  if (todo.nombre !== antes.nombre) out.nombre = todo.nombre;
  if (objetivo !== numeroDe(antes.objetivo)) out.objetivo = objetivo;
  if (mensual !== (antes.mensual.trim() === "" ? 0 : numeroDe(antes.mensual))) out.mensual = mensual;
  if (b.fecha !== antes.fecha) out.fecha = b.fecha || null;
  if (b.color !== antes.color) out.color = b.color;
  if ([...b.cuentas].sort().join() !== [...antes.cuentas].sort().join()) out.cuentas = b.cuentas;
  return out;
}

/** Un año después; del 29 de febrero, el 28 (`Calendar.date(byAdding: .month, value: 12)`). */
export const enUnAno = (d: string) => `${Number(d.slice(0, 4)) + 1}${d.slice(4) === "-02-29" ? "-02-28" : d.slice(4)}`;

/** Con lo que arranca, en la moneda de la meta: lo de una cuenta en otra moneda, con la última tasa. */
export function arranque(inicial: Readonly<Record<string, number>>, disponible: readonly DisponibleEnCuenta[], divisa: string | null): number {
  const tasa = disponible.find((c) => c.divisa === divisa)?.en_usd;
  return Object.entries(inicial).reduce((suma, [id, monto]) => {
    const c = disponible.find((x) => x.id === id);
    return suma + (c && c.divisa !== divisa && c.en_usd && tasa ? (monto * c.en_usd) / tasa : monto);
  }, 0);
}

/** «Te faltan S/ 450 al mes para septiembre de 2027»: cuánto, solo con fecha y si lo del mes no alcanza (`MetaEditorView.necesitaAlMes`). */
export function faltaAlMes(o: { objetivo: number; mensual: number; fecha: string; lleva: number; hoy: string }): number | null {
  if (!o.fecha || !(o.objetivo > 0)) return null;
  const ms = (d: string) => Date.parse(`${d}T12:00:00Z`);
  const necesita = necesitasAlMes(cents(o.lleva), cents(o.objetivo), ms(o.fecha), ms(o.hoy), "UTC");
  return necesita > cents(o.mensual) ? importe(necesita) : null;
}

/** ¿Vale la fecha? De hoy en adelante, o la que la meta ya tenía. */
export const fechaVale = (fecha: string, hoy: string, antes: string | undefined) => fecha !== "" && (fecha >= hoy || fecha === antes);

/** La hoja para crear (`id` null) o editar una meta. Referencia de Mobbin: el formulario corto de Bonsai, con el monto arriba. */
function HojaFormMeta({ id, hoy, lleva, onCerrar, onGuardado }: { id: string | null; hoy: string; /** Lo que la meta ya tiene. */ lleva: number; onCerrar: () => void; onGuardado: (id: string, mensaje: string) => void }) {
  const [estado, setEstado] = useState<"cargando" | "error" | "listo">(id ? "cargando" : "listo");
  const [b, setB] = useState<BorradorM>(() => borradorDeM(null));
  const [antes, setAntes] = useState<BorradorM | null>(null);
  const [conFecha, setConFecha] = useState(false);
  const [divisa, setDivisa] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  /** «Para empezar, de lo que ya hay»: cuánto hay en cada cuenta y lo que se escribió. Solo al crear. */
  const [disponible, setDisponible] = useState<DisponibleEnCuenta[]>([]);
  const [apartado, setApartado] = useState<Record<string, string>>({});
  const nombreRef = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const uid = useId();
  useEffect(() => {
    if (id) return;
    let vivo = true;
    // Si no llega, la meta se crea igual, desde cero.
    getJson<{ cuentas: DisponibleEnCuenta[] }>("/api/metas/disponible").then((r) => vivo && setDisponible(r.cuentas), () => undefined);
    return () => {
      vivo = false;
    };
  }, [id]);

  useEffect(() => {
    if (!id) return;
    let vivo = true;
    leerEditable<{ meta: MetaEditable | null }>("meta", id).then(
      (r) => {
        if (!vivo) return;
        if (!r.meta) return setEstado("error");
        const x = borradorDeM(r.meta);
        setB(x);
        setAntes(x);
        setConFecha(x.fecha !== "");
        setDivisa(r.meta.divisa);
        setEstado("listo");
      },
      () => vivo && setEstado("error"),
    );
    return () => {
      vivo = false;
    };
  }, [id]);

  const poner = <K extends keyof BorradorM>(k: K, v: BorradorM[K]) => setB((x) => ({ ...x, [k]: v }));
  const cuentas = (opciones && opciones !== "error" ? opciones.cuentas : []).filter((c) => !c.archivada || b.cuentas.includes(c.id));
  const primera = cuentas.find((c) => c.id === b.cuentas[0]);
  const moneda = divisa ?? primera?.divisa ?? null;
  const empieza = inicialDe(apartado, b.cuentas, disponible);
  const falta = faltaAlMes({
    objetivo: numeroDe(b.objetivo) ?? 0,
    mensual: numeroDe(b.mensual) ?? 0,
    fecha: conFecha ? b.fecha : "",
    lleva: id ? lleva : typeof empieza === "string" ? 0 : arranque(empieza, disponible, moneda),
    hoy,
  });

  const enviar = async () => {
    if (ocupado || estado !== "listo") return;
    if (!b.nombre.trim()) {
      setError(tcf.errores.nombre);
      nombreRef.current?.focus();
      return;
    }
    if (conFecha && !fechaVale(b.fecha, hoy, antes?.fecha)) return setError(tf.errores.fecha);
    const datos = datosDeMeta(conFecha ? b : { ...b, fecha: "" }, antes);
    if (typeof datos === "string") return setError(tf.errores[datos]);
    const inicial = id ? {} : empieza;
    if (typeof inicial === "string") return setError(inicial === "tope" ? td.esMas : tf.errores.monto);
    setOcupado(true);
    setError(null);
    try {
      const r = await guardarMeta(id, Object.keys(inicial).length > 0 ? { ...datos, inicial } : datos);
      onGuardado(r.id, r.creada ? tf.creada : tcf.guardada);
    } catch (err) {
      setError(textoDeFallo(err, { nombre: tcf.errores.nombre, objetivo: tf.errores.objetivo, mensual: tf.errores.mensual, fecha: tf.errores.fecha, cuentas: tf.errores.cuentas, inicial_tope: td.esMas, inicial: td.esMas }));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={nombreRef}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{id ? tf.tituloEditar : tf.nueva}</h2>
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
          {tNavegacion.registroNoEsta}
        </p>
      ) : (
        <div className="fm-form">
          <Campos>
            <Campo etiqueta={tcf.nombre} htmlFor={`${uid}-n`}>
              <input id={`${uid}-n`} ref={nombreRef} value={b.nombre} maxLength={120} placeholder={tf.nombreEj} autoComplete="off" onChange={(e) => poner("nombre", e.target.value)} />
            </Campo>
            <Campo etiqueta={moneda ? `${tf.objetivo} (${moneda})` : tf.objetivo} htmlFor={`${uid}-o`}>
              <input id={`${uid}-o`} inputMode="decimal" value={b.objetivo} placeholder="0.00" autoComplete="off" onChange={(e) => poner("objetivo", e.target.value)} />
            </Campo>
            <Interruptor
              etiqueta={tf.conFecha}
              valor={conFecha}
              onChange={(v) => {
                setConFecha(v);
                // Como la app: propone dentro de un año.
                if (v && !b.fecha) poner("fecha", enUnAno(hoy));
              }}
            />
            {/* `min`: con una fecha ya pasada guardada, el navegador no dejaría cambiar nada más; lo decide `fechaVale`. */}
            {conFecha ? (
              <Campo etiqueta={tf.fecha} htmlFor={`${uid}-f`}>
                <input id={`${uid}-f`} type="date" value={b.fecha} min={antes?.fecha && antes.fecha < hoy ? antes.fecha : hoy} onChange={(e) => poner("fecha", e.target.value)} />
              </Campo>
            ) : null}
          </Campos>
          <Campos>
            <SelectorMultiple etiqueta={tf.cuentas} opciones={cuentas.map((c) => ({ id: c.id, nombre: `${named(c.nombre)}${c.divisa ? ` · ${c.divisa}` : ""}` }))} valor={b.cuentas} onChange={(v) => poner("cuentas", v)} />
          </Campos>
          <p className="fm-nota">{opciones === "error" ? t.app.noCargo : tf.cuentasNota}</p>
          {id ? null : (
            <ParaEmpezar
              cuentas={b.cuentas.flatMap((c) => {
                const x = disponible.find((y) => y.id === c);
                const cuenta = cuentas.find((y) => y.id === c);
                return x && cuenta ? [{ ...x, nombre: cuenta.nombre }] : [];
              })}
              textos={apartado}
              onChange={(c, texto) => setApartado((x) => ({ ...x, [c]: texto }))}
            />
          )}
          <Campos>
            <Campo etiqueta={tf.mensual} htmlFor={`${uid}-me`}>
              <input id={`${uid}-me`} inputMode="decimal" value={b.mensual} placeholder="0.00" autoComplete="off" aria-describedby={`${uid}-mn`} onChange={(e) => poner("mensual", e.target.value)} />
            </Campo>
          </Campos>
          <div className="met-mes" id={`${uid}-mn`}>
            <p className="fm-nota amt-s met-falta" aria-live="polite">
              {falta !== null && moneda ? tf.necesitas(moneyCompleto(falta, moneda), mesLargo(b.fecha)) : null}
            </p>
            <p className="fm-nota">{tf.mensualNota}</p>
          </div>
          <Campos>
            <SelectorColor etiqueta={tcf.color} valor={b.color} onChange={(c) => poner("color", c)} />
          </Campos>
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <div className="fm-acciones">
            <button className="btn-s" type="button" onClick={onCerrar}>
              {tcf.cancelar}
            </button>
            <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
              {ocupado ? tcf.guardando : id ? tcf.guardar : tf.nueva}
            </button>
          </div>
        </div>
      )}
    </Hoja>
  );
}

/**
 * «Agregar» o «Retirar»: de qué cuenta y cuánto, con lo disponible a la vista (`MetaHojas` de la app). Con `cuenta`, «Repartir»: lo sin
 * asignar de esa cuenta, eligiendo la meta.
 */
function HojaMover({ m: primera, tipo: inicial, cuenta: dada, d, onCerrar, onMovido }: { m: MetaLeida; tipo: "agregar" | "retirar"; cuenta?: string; d: Data; onCerrar: () => void; onMovido: () => void }) {
  const [tipo, setTipo] = useState(inicial);
  const posibles = dada ? paraRepartir(d, dada) : [primera];
  const [meta, setMeta] = useState(primera.id);
  const m = posibles.find((x) => x.id === meta) ?? primera;
  const cuentas = m.por_cuenta.filter((c) => c.nombre !== null && (!dada || c.id === dada));
  const [cuenta, setCuenta] = useState(dada ?? cuentas[0]?.id ?? "");
  const [monto, setMonto] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const montoRef = useRef<HTMLInputElement | null>(null);
  const uid = useId();
  const elegida = cuentas.find((c) => c.id === cuenta);
  const divisaCuenta = elegida?.divisa ?? m.divisa;
  const tope = tipo === "agregar" ? Math.max(0, d.cuentas.find((c) => c.id === cuenta)?.sin_asignar ?? 0) : Math.max(0, elegida?.monto ?? 0);

  const enviar = async () => {
    if (ocupado || !cuenta) return;
    const n = numeroDe(monto);
    if (n === null || n <= 0) return setError(tf.errores.monto);
    if (n > tope + 1e-9) return setError(tf.errores.monto_tope);
    setOcupado(true);
    setError(null);
    try {
      await moverEnMeta(m.id, tipo, cuenta, n);
      onMovido();
    } catch (err) {
      setError(textoDeFallo(err, { monto: tf.errores.monto, monto_tope: tf.errores.monto_tope }));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={montoRef}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tipo === "agregar" ? tf.agregarTitulo : tf.retirarTitulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        {dada ? null : (
          <div className="fm-cab">
            <b>{named(m.nombre)}</b>
          </div>
        )}
        <Campos>
          {dada ? (
            <Campo etiqueta={td.meta} htmlFor={`${uid}-g`}>
              <select id={`${uid}-g`} value={meta} onChange={(e) => setMeta(e.target.value)}>
                {posibles.map((x) => (
                  <option key={x.id} value={x.id}>
                    {named(x.nombre)}
                  </option>
                ))}
              </select>
            </Campo>
          ) : m.cumplida ? null : (
            <Segmentos
              etiqueta={tm.moveAmount}
              valor={tipo}
              onChange={setTipo}
              opciones={[
                { v: "agregar", texto: tm.actionAdd },
                { v: "retirar", texto: tm.actionWithdraw },
              ]}
            />
          )}
          <Campo etiqueta={tm.moveAccount} htmlFor={`${uid}-c`}>
            <select id={`${uid}-c`} value={cuenta} onChange={(e) => setCuenta(e.target.value)}>
              {cuentas.map((c) => (
                <option key={c.id} value={c.id}>
                  {named(c.nombre)}
                </option>
              ))}
            </select>
          </Campo>
          <Campo etiqueta={`${tm.moveAmount} (${divisaCuenta})`} htmlFor={`${uid}-m`}>
            <input id={`${uid}-m`} ref={montoRef} inputMode="decimal" value={monto} placeholder="0.00" autoComplete="off" onChange={(e) => setMonto(e.target.value)} />
          </Campo>
        </Campos>
        <p className="fm-nota amt-s">{td.hasta(moneyCompleto(tope, divisaCuenta))}</p>
        <p className="fm-nota">{tipo === "agregar" ? td.agregarNota : td.retirarNota}</p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {tcf.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado || !cuenta || tope <= 0} aria-busy={ocupado}>
            {ocupado ? tcf.guardando : tipo === "agregar" ? tm.actionAdd : tm.actionWithdraw}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
