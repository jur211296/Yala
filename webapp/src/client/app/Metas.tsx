/**
 * Metas, el cuarto chip de Planificación (lote 13 de la auditoría del 16-dic-2026). En lectura: lo que llevas, lo que hay
 * sin asignar, cada meta con su barra y cuándo llegas, las cumplidas y, al abrir una, cuánto necesitas al mes, de qué
 * cuentas sale y sus movimientos. Las cifras las calcula el servidor (`worker/lecturas/metas.ts`) con las reglas del
 * iPhone (`MetasListView` y `MetaDetailView`).
 *
 * Todo llega de una vez, así que abrir una meta no pide nada. El detalle va a la derecha en una ventana ancha y en una
 * hoja en el resto, como en Cuotas; la dirección dice cuál es (`/metas/<id>`).
 *
 * Mientras la nube no deje leer las metas (`disponible: false`), el chip lo dice y lo demás de Planificación sigue igual.
 *
 * Escritura directa, parte 5: «Nueva meta» arriba de la lista y, en el detalle, «Agregar», «Retirar», «Editar» y
 * «Borrar» (con segundo toque), directo en la nube. Agregar y retirar no crean registros: el dinero ya está en la cuenta,
 * solo pasa de «sin asignar» a la meta o al revés, con el mismo tope que la app. Usar el dinero sigue en el iPhone.
 */
import { useEffect, useId, useRef, useState, useSyncExternalStore, type ReactNode } from "react";
import { Check, Minus, Pencil, Plus, X } from "lucide-react";
import { tCuentas } from "../i18n/areas/cuentas";
import { tPresupuestos } from "../i18n/areas/presupuestos";
import { locale, texts } from "../i18n";
import { avisosAlPie } from "../i18n/areas/comun";
import { tMetas as tm } from "../i18n/areas/metas";
import { tNavegacion } from "../i18n/areas/navegacion";
import type { MetaLeida, Metas as Data, MovimientoDeMeta } from "../../worker/lecturas/metas";
import { borrarPlanificacion, getJson, guardarMeta, leerEditable, moverEnMeta, type DatosMeta, type MetaEditable } from "./api";
import { BotonBorrar, Campo, Campos, numeroDe, Segmentos, SelectorColor, SelectorMultiple, textoDeFallo, useOpciones } from "./formulario";
import "./formulario.css";
import { CifraPrincipal } from "./Cifra";
import { money, named } from "./format";
import { Hoja } from "./Hoja";
import { Monto } from "./Monto";
import { escribirDireccion, nav, type Direccion } from "./navegacion";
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
const porcentaje = (v: number) => new Intl.NumberFormat(locale(), { style: "percent", maximumFractionDigits: 2 }).format(v);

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
  return tm.detailNeeds(mesLargo(objetivo), money(m.necesitas ?? 0, m.divisa));
}

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

function Barra({ avance, apagada }: { avance: number; apagada?: boolean }) {
  return (
    <span className="bar met-bar" aria-hidden="true">
      <i style={{ width: `${Math.round(Math.min(1, Math.max(0, avance)) * 1000) / 10}%`, background: apagada ? "var(--ink2)" : "var(--fill)" }} />
    </span>
  );
}

function Circulo({ m }: { m: MetaLeida }) {
  const fondo = m.color ?? "#0E9F8A";
  return (
    <span className="met-ini" aria-hidden="true" style={{ background: fondo, color: tintaSobre(fondo) }}>
      {iniciales(m.nombre)}
    </span>
  );
}

const avance = (m: MetaLeida) => (m.objetivo > 0 ? m.actual / m.objetivo : 0);

function FilaMeta({ m, abierta, onOpen }: { m: MetaLeida; abierta: boolean; onOpen: () => void }) {
  const cuentas = m.por_cuenta.map((c) => c.nombre).filter((n): n is string => n !== null);
  return (
    <button className="fila fila-btn met-fila" type="button" onClick={onOpen} aria-current={abierta ? "true" : undefined}>
      <Circulo m={m} />
      <span className="met-c">
        <b>{named(m.nombre)}</b>
        <span className="amt-s">
          {tm.rowOf(money(m.actual, m.divisa), money(m.objetivo, m.divisa))} · {subtitulo(m)}
        </span>
        <Barra avance={avance(m)} apagada={m.cumplida} />
        {cuentas.length ? <span className="met-cuentas">{cuentas.map(named).join(" · ")}</span> : null}
      </span>
    </button>
  );
}

function Vacio({ titulo, texto }: { titulo: string; texto: string }) {
  return (
    <section className="cd">
      <h2>{titulo}</h2>
      <p className="empty">{texto}</p>
    </section>
  );
}

/** «En tus metas S/ 1,000 de S/ 6,000», una cifra por divisa, con cuántas son y la tasa de ahorro del mes. */
function Cabecera({ d }: { d: Data }) {
  const porDivisa = new Map<string, { actual: number; objetivo: number }>();
  for (const m of d.metas) {
    const s = porDivisa.get(m.divisa) ?? { actual: 0, objetivo: 0 };
    porDivisa.set(m.divisa, { actual: s.actual + m.actual, objetivo: s.objetivo + m.objetivo });
  }
  const pie = [tm.heroCount(d.metas.length), d.tasa_de_ahorro !== null ? tm.heroRate(porcentaje(d.tasa_de_ahorro)) : null].filter(Boolean).join(" · ");
  return (
    <CifraPrincipal rotulo={tm.heroLabel} debajo={<p className="fade small">{pie}</p>}>
      {[...porDivisa].sort(([a], [b]) => a.localeCompare(b)).map(([divisa, s]) => (
        <span className="met-cifra" key={divisa}>
          <Monto importe={s.actual} divisa={divisa} tam="hero" />
          <Barra avance={s.objetivo > 0 ? s.actual / s.objetivo : 0} />
          <small className="amt-s">{tm.heroOf(money(s.objetivo, divisa))}</small>
        </span>
      ))}
    </CifraPrincipal>
  );
}

interface Abrir {
  abierta: string | null;
  abrir: (id: string) => void;
}

function Lista({ d, abierta, abrir }: { d: Data } & Abrir) {
  const activas = d.metas.filter((m) => !m.cumplida);
  const cumplidas = d.metas.filter((m) => m.cumplida);
  const nombreDe = (id: string) => named(d.cuentas.find((c) => c.id === id)?.nombre);
  const fila = (m: MetaLeida) => <FilaMeta key={m.id} m={m} abierta={abierta === m.id} onOpen={() => abrir(m.id)} />;
  return (
    <>
      <Cabecera d={d} />
      {d.baja ? <p className="note-y amt-s">{tm.dropNotice(money(d.baja.faltan, d.baja.divisa), nombreDe(d.baja.cuenta))}</p> : null}
      {d.sin_asignar ? <p className="met-aviso amt-s">{tm.unassigned(money(d.sin_asignar.monto, d.sin_asignar.divisa), nombreDe(d.sin_asignar.cuenta))}</p> : null}
      {activas.length > 0 ? (
        <section aria-label={tm.sectionGoals}>
          <h2 className="met-h">{tm.sectionGoals}</h2>
          <div className="filas">{activas.map(fila)}</div>
        </section>
      ) : null}
      {d.cuentas.length > 0 ? (
        <section aria-label={tm.sectionAccounts}>
          <h2 className="met-h">{tm.sectionAccounts}</h2>
          <div className="filas">
            {d.cuentas.map((c) => (
              <div className="fila met-cuenta" key={c.id}>
                <span className="fila-t">
                  <b>{named(c.nombre)}</b>
                  <span className="amt-s">{[tm.accountBalance(money(c.saldo, c.divisa)), c.trea ? tm.accountRate(porcentaje(c.trea)) : null].filter(Boolean).join(" · ")}</span>
                </span>
                {c.sin_asignar > 0 ? <span className="fila-a met-libre amt-s">{tm.accountUnassigned(money(c.sin_asignar, c.divisa))}</span> : null}
              </div>
            ))}
          </div>
        </section>
      ) : null}
      {cumplidas.length > 0 ? (
        <section aria-label={tm.sectionDone}>
          <h2 className="met-h">{tm.sectionDone}</h2>
          <div className="filas">{cumplidas.map(fila)}</div>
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
              <td>{money(b.monto, m.divisa)}</td>
            </tr>
          ))}
        </tbody>
      </table>
      <figcaption>
        <span className="amt-s">{frase}</span>
        <small className="fade amt-s">{tm.detailRhythm(money(m.ritmo, m.divisa))}</small>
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
        <Barra avance={avance(m)} />
        <span className="fade amt-s">{m.fecha ? tm.detailOfFor(money(m.objetivo, m.divisa), mes(m.fecha)) : tm.detailOfNoDate(money(m.objetivo, m.divisa))}</span>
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
      <p className="det-list met-mensual amt-s">{m.mensual > 0 ? tm.perMonth(money(m.mensual, m.divisa)) : money(0, m.divisa)}</p>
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
                <span className={`amt${x.monto > 0 ? " in" : ""}`}>{money(x.monto, x.divisa, { sign: true })}</span>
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

/** Desde qué ancho el detalle va a la derecha: el de Registros. */
const mq = () => window.matchMedia("(min-width: 1100px)");
const seguirAncho = (f: () => void) => {
  const m = mq();
  m.addEventListener("change", f);
  return () => m.removeEventListener("change", f);
};

const url = (id?: string) => escribirDireccion({ sec: "metas", id }, "panel");

export function Metas({ dir, refresco }: { dir: Direccion; refresco: number }) {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const ancho = useSyncExternalStore(seguirAncho, () => mq().matches);
  const reintentar = () => setIntento((n) => n + 1);
  const [formulario, setFormulario] = useState<{ id: string | null } | null>(null);
  const [moviendo, setMoviendo] = useState<{ m: MetaLeida; tipo: "agregar" | "retirar" } | null>(null);
  const [aviso, setAviso] = useState<string | null>(null);
  const trasCambio = (mensaje: string) => {
    setAviso(mensaje);
    reintentar();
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
  if (!data.disponible) return <Vacio titulo={tm.noDisponibleTitulo} texto={tm.noDisponible} />;

  // Las cumplidas van al final, como en la lista.
  const todas = [...data.metas.filter((m) => !m.cumplida), ...data.metas.filter((m) => m.cumplida)];
  const pedida = dir.id === null ? null : (todas.find((m) => m.id === dir.id) ?? null);
  // Con sitio siempre hay una abierta a la derecha: la elegida o la primera.
  const alLado = dir.id === null ? (todas[0] ?? null) : pedida;
  const abrir = (id: string) => nav().ir(url(id), { reemplazar: dir.id !== null });
  const abierta = (ancho ? alLado : pedida)?.id ?? null;
  const lineas = [...(data.sin.includes("trea") ? [tm.sinTrea] : []), ...(data.sin.includes("usos") ? [tm.sinUsos] : []), ...avisosAlPie(data.avisos, data.incompleto)];

  const herramientas = (m: MetaLeida) => (
    <AccionesDeMeta
      key={m.id}
      m={m}
      onMover={(tipo) => setMoviendo({ m, tipo })}
      onEditar={() => setFormulario({ id: m.id })}
      onBorrada={(msg) => {
        trasCambio(msg);
        nav().cerrar(url());
      }}
    />
  );
  const hojas = (
    <>
      {formulario ? (
        <HojaFormMeta
          id={formulario.id}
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
          d={data}
          onCerrar={() => setMoviendo(null)}
          onMovido={() => {
            setMoviendo(null);
            trasCambio(tm.form.movido);
          }}
        />
      ) : null}
    </>
  );

  const lista = (
    <div className="met-lista">
      <div className="pl-nuevo">
        <button className="btn-p" type="button" onClick={() => setFormulario({ id: null })}>
          <Plus aria-hidden={true} focusable={false} />
          {tm.form.nueva}
        </button>
      </div>
      {aviso ? (
        <p className="pl-aviso" role="status">
          {aviso}
        </p>
      ) : null}
      {todas.length === 0 ? <Vacio titulo={tm.emptyTitle} texto={tm.emptyMessage} /> : <Lista d={data} abierta={abierta} abrir={abrir} />}
      {lineas.length > 0 ? <p className="note-y">{lineas.join(" ")}</p> : null}
      <p className="fade small">{tm.form.nota}</p>
    </div>
  );

  return (
    <>
      {error ? <Desactualizado onRetry={reintentar} /> : null}
      {ancho && (alLado || dir.id !== null) ? (
        <div className="reg-split">
          {lista}
          {/* Enfocable: no tiene nada dentro que lo sea, y con el teclado no se podría desplazar. */}
          <aside className="reg-det" aria-label={alLado ? named(alLado.nombre) : tm.chip} tabIndex={0}>
            <Ficha m={alLado} herramientas={alLado ? herramientas(alLado) : null} />
          </aside>
        </div>
      ) : (
        lista
      )}
      {!ancho && dir.id !== null ? (
        <Hoja className="det-sheet" etiqueta={pedida ? named(pedida.nombre) : tm.chip} onClose={() => nav().cerrar(url())}>
          <Ficha
            m={pedida}
            herramientas={pedida ? herramientas(pedida) : null}
            acciones={
              <button className="ib cerrar" type="button" onClick={() => nav().cerrar(url())} aria-label={t.app.cerrar}>
                <X aria-hidden={true} focusable={false} />
              </button>
            }
          />
        </Hoja>
      ) : null}
      {hojas}
    </>
  );
}

// ─── Crear, editar, mover y borrar (escritura directa, parte 5) ──────────────────────────────────────────────────

const tf = tm.form;
const tcf = tCuentas.form;
const tpf = tPresupuestos.form;

/** «Agregar», «Retirar», «Editar» y «Borrar» del detalle. Retirar solo si la meta tiene algo apartado. */
function AccionesDeMeta({ m, onMover, onEditar, onBorrada }: { m: MetaLeida; onMover: (tipo: "agregar" | "retirar") => void; onEditar: () => void; onBorrada: (mensaje: string) => void }) {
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
        <button className="btn-s" type="button" onClick={() => onMover("agregar")}>
          <Plus aria-hidden={true} focusable={false} />
          {tm.actionAdd}
        </button>
        <button className="btn-s" type="button" onClick={() => onMover("retirar")} disabled={!tiene}>
          <Minus aria-hidden={true} focusable={false} />
          {tm.actionWithdraw}
        </button>
        <button className="btn-s" type="button" onClick={onEditar}>
          <Pencil aria-hidden={true} focusable={false} />
          {tcf.editar}
        </button>
        <BotonBorrar texto={tpf.borrar} seguro={tpf.borrarSeguro} ocupado={ocupado} onBorrar={() => void borrar()} />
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

const COLOR_META = "#0E9F8A";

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

/** La hoja para crear (`id` null) o editar una meta. Referencia de Mobbin: el formulario corto de Bonsai, con el monto arriba. */
function HojaFormMeta({ id, onCerrar, onGuardado }: { id: string | null; onCerrar: () => void; onGuardado: (id: string, mensaje: string) => void }) {
  const [estado, setEstado] = useState<"cargando" | "error" | "listo">(id ? "cargando" : "listo");
  const [b, setB] = useState<BorradorM>(() => borradorDeM(null));
  const [antes, setAntes] = useState<BorradorM | null>(null);
  const [divisa, setDivisa] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const nombreRef = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const uid = useId();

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

  const enviar = async () => {
    if (ocupado || estado !== "listo") return;
    if (!b.nombre.trim()) {
      setError(tcf.errores.nombre);
      nombreRef.current?.focus();
      return;
    }
    const datos = datosDeMeta(b, antes);
    if (typeof datos === "string") return setError(tf.errores[datos]);
    setOcupado(true);
    setError(null);
    try {
      const r = await guardarMeta(id, datos);
      onGuardado(r.id, r.creada ? tf.creada : tcf.guardada);
    } catch (err) {
      setError(textoDeFallo(err, { nombre: tcf.errores.nombre, objetivo: tf.errores.objetivo, mensual: tf.errores.mensual, cuentas: tf.errores.cuentas }));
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
            <Campo etiqueta={tf.fecha} htmlFor={`${uid}-f`}>
              <input id={`${uid}-f`} type="date" value={b.fecha} aria-label={tf.fecha} onChange={(e) => poner("fecha", e.target.value)} />
            </Campo>
            <Campo etiqueta={tf.mensual} htmlFor={`${uid}-me`}>
              <input id={`${uid}-me`} inputMode="decimal" value={b.mensual} placeholder="0.00" autoComplete="off" onChange={(e) => poner("mensual", e.target.value)} />
            </Campo>
          </Campos>
          <p className="fm-nota">{b.fecha ? tf.mensualNota : `${tf.sinFecha} · ${tf.mensualNota}`}</p>
          <Campos>
            <SelectorMultiple etiqueta={tCuentas.cuentas} opciones={cuentas.map((c) => ({ id: c.id, nombre: `${named(c.nombre)}${c.divisa ? ` · ${c.divisa}` : ""}` }))} valor={b.cuentas} onChange={(v) => poner("cuentas", v)} />
          </Campos>
          <p className="fm-nota">{opciones === "error" ? t.app.noCargo : tf.cuentasNota}</p>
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

/** «Agregar» o «Retirar»: de qué cuenta y cuánto, con lo disponible a la vista (`MetaHojas` de la app). */
function HojaMover({ m, tipo: inicial, d, onCerrar, onMovido }: { m: MetaLeida; tipo: "agregar" | "retirar"; d: Data; onCerrar: () => void; onMovido: () => void }) {
  const [tipo, setTipo] = useState(inicial);
  const cuentas = m.por_cuenta.filter((c) => c.nombre !== null);
  const [cuenta, setCuenta] = useState(cuentas[0]?.id ?? "");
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
        <div className="fm-cab">
          <b>{named(m.nombre)}</b>
        </div>
        <Campos>
          <Segmentos
            etiqueta={tm.moveAmount}
            valor={tipo}
            onChange={setTipo}
            opciones={[
              { v: "agregar", texto: tm.actionAdd },
              { v: "retirar", texto: tm.actionWithdraw },
            ]}
          />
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
        <p className="fm-nota">{tf.disponible(money(tope, divisaCuenta))}</p>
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
