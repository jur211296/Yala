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
 */
import { useEffect, useState, useSyncExternalStore, type ReactNode } from "react";
import { Check, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { avisosAlPie } from "../i18n/areas/comun";
import { tMetas as tm } from "../i18n/areas/metas";
import { tNavegacion } from "../i18n/areas/navegacion";
import type { MetaLeida, Metas as Data, MovimientoDeMeta } from "../../worker/lecturas/metas";
import { getJson } from "./api";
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
function Ficha({ m, acciones }: { m: MetaLeida | null; acciones?: ReactNode }) {
  return (
    <>
      <div className="det-h">
        <h2>{m ? named(m.nombre) : tm.chip}</h2>
        {acciones}
      </div>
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

  const lista = (
    <div className="met-lista">
      {todas.length === 0 ? <Vacio titulo={tm.emptyTitle} texto={tm.emptyMessage} /> : <Lista d={data} abierta={abierta} abrir={abrir} />}
      {lineas.length > 0 ? <p className="note-y">{lineas.join(" ")}</p> : null}
      <p className="fade small">{tm.nota}</p>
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
            <Ficha m={alLado} />
          </aside>
        </div>
      ) : (
        lista
      )}
      {!ancho && dir.id !== null ? (
        <Hoja className="det-sheet" etiqueta={pedida ? named(pedida.nombre) : tm.chip} onClose={() => nav().cerrar(url())}>
          <Ficha
            m={pedida}
            acciones={
              <button className="ib cerrar" type="button" onClick={() => nav().cerrar(url())} aria-label={t.app.cerrar}>
                <X aria-hidden={true} focusable={false} />
              </button>
            }
          />
        </Hoja>
      ) : null}
    </>
  );
}
