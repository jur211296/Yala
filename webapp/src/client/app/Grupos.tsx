/**
 * Grupos (lote 3): la lista con lo que te deben y lo que debes, y el detalle de cada grupo con quién le debe a quién,
 * los saldos por persona, los gastos y los pagos. Las cifras salen del núcleo compartido
 * (`shared-core/src/logic/groupBalances.ts`, con paridad contra `GroupBalanceService` de la app).
 *
 * Escribir (opción A de Jürgen, 14-nov; solo staging): «Nuevo gasto» con reparto igual, «Saldar» y «Invitar». Lo hace el
 * gateway con el rol propio de la web (`webapp/src/worker/groupsWrite.ts`); el reparto que se enseña es el mismo
 * `equalSplit` que guarda, con paridad contra `GroupSplitCalculator`. Desde la paridad 5/9 (`GrupoGestion.tsx`) también se
 * crea un grupo, se ajusta, se archiva o se deja, se editan o borran gastos y pagos, y se gestionan miembros y enlaces.
 * Confirmar pagos y los saldos iniciales siguen en el iPhone.
 *
 * Lote 5 de «Yala web como la app»: arriba, con una sola divisa, «Te deben en total · en S/» con el neto en grande, la
 * barra rosa y verde y «Debes» / «Te deben» a los lados (`groups.hero.net*` de la app); con varias, las líneas de antes.
 * Las tarjetas llevan el ícono y el color del grupo. Desde 1100 px de ventana, la lista a la izquierda y el grupo abierto
 * a la derecha, con «Nuevo gasto», «Saldar» e «Invitar» como cápsulas en su cabecera; por debajo, se entra al grupo.
 *
 * El grupo abierto y su pestaña salen de la dirección (`/grupos/<id>?pestana=gastos`), y cada hoja es un paso del historial
 * (`navegacion.ts`): Atrás cierra la hoja, luego el grupo, y vuelve a la lista.
 *
 * Personas (`Personas.tsx`, lote 7 de la auditoría del 16-dic-2026) es la otra mitad de la sección: lee la misma respuesta de
 * `/api/grupos`, que guarda `Shell.tsx` con `useListaGrupos`, y reusa de aquí la lista con su detalle, las filas y la hoja de
 * pago. Una persona no es un grupo: no sale en esta lista.
 */
import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState, useSyncExternalStore, type ReactNode } from "react";
import { ArrowLeftRight, ChevronDown, ChevronLeft, CircleAlert, Pencil, Plus, ReceiptText, Search, UserPlus, X } from "lucide-react";
import type { PersonaTarjeta } from "../../worker/groups";
import { texts } from "../i18n";
import { ApiError, buscarGastos, getJson, porDia, postJson, type Dinero, type GrupoDetalle, type GrupoTarjeta, type GruposLista } from "./api";
import { dayLabel, money, moneyParts, shortDate, todayKey } from "./format";
import { cerrarAvisoDeEnvio, enviarDesdeHoja, envioFallidoActual, seguirEnvio, useHojaViva } from "./envioDesdeHoja";
import { Hoja } from "./Hoja";
import { importeValido } from "./importe";
import { capaDe, escribirDireccion, nav, usePaso, type Capa, type Direccion, type Sec } from "./navegacion";
import { Monto } from "./Monto";
import { CifraPrincipal } from "./Cifra";
import { simboloPorNombre, useCategorias } from "./categorias";
import { resumenNeto } from "./pantallas";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";
import { Desactualizado, ultimoPedido } from "./Shell";
import { equalSplit } from "../../../../shared-core/src/logic/groupSplit";
import { tBoleta, tGestion, tGrupos as tg } from "../i18n/areas/grupos";
import { DividirBoleta } from "./DividirBoleta";
import { GastoGrupoHoja } from "./GastoGrupo";
import { AccionesDeGasto, AjustesHoja, BorrarPago, BotonAjustes, EditarGastoHoja, MiembrosDelGrupo, NuevoGrupoHoja } from "./GrupoGestion";
import { EstadisticasDelGrupo, PresupuestoDelGrupo } from "./GrupoEstadisticas";
import { ResumenHoja } from "./GrupoResumen";
import { tGrupoEst } from "../i18n/areas/grupo-estadisticas";

const t = texts();

/** La respuesta de `/api/grupos`. `puedeEscribir`: si esta web puede añadir gastos. */
export type ListaGrupos = GruposLista & {
  puedeEscribir?: boolean;
  personas: { activas: PersonaTarjeta[]; liquidadas: PersonaTarjeta[]; conArchivados: boolean };
};

export interface Pedido<T> {
  data: T | null;
  error: boolean;
  load: () => void;
}

/** Los grupos y las personas. `activo`: si se está en alguna de las dos; pasar de una a otra no los vuelve a pedir. */
export function useListaGrupos(activo: boolean, refresco: number): Pedido<ListaGrupos> {
  const [data, setData] = useState<ListaGrupos | null>(null);
  const [error, setError] = useState(false);
  const [pedir] = useState(ultimoPedido);
  const load = useCallback(() => {
    setError(false);
    return pedir(getJson<ListaGrupos>("/api/grupos"), setData, () => setError(true));
  }, [pedir]);
  useEffect(() => (activo ? load() : undefined), [activo, load, refresco]);
  return { data, error, load };
}

/** El nombre que se enseña: el de quien borró su cuenta llega como marca y se traduce, como `resolvedDisplayName`. */
export function who(n: string): string {
  if (n === "__deleted_user__") return t.grp.usuarioEliminado;
  return n || t.grp.sinNombre;
}

export function joinMoney(list: Dinero[]): string {
  return list.map((d) => money(d.importe, d.divisa)).join(" · ");
}

export function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "40%" }} />
      <div className="skel" />
      <div className="skel" style={{ width: "70%" }} />
    </div>
  );
}

export function Failed({ message, retry }: { message: string; retry?: () => void }) {
  return (
    <div className="cd">
      <p className="empty">{message}</p>
      {retry ? (
        <button className="btn-s" type="button" onClick={retry}>
          {t.app.reintentar}
        </button>
      ) : null}
    </div>
  );
}

/** El símbolo de una divisa como lo escribe la cifra («S/», «$», «€»), para «Te deben en total · en S/». */
function simboloDivisa(divisa: string): string {
  const p = moneyParts(0, divisa);
  return ((p?.antes ?? "") + (p?.despues ?? "")).trim() || divisa;
}

function GrupoIcono({ icono, color, grande }: { icono: string | null; color: string | null; grande?: boolean }) {
  const Icono = iconoLucide(icono, "person.2.fill");
  return (
    <span className={`circ${grande ? " medio" : ""}`} style={{ background: colorSeguro(color, COLOR_POR_DEFECTO) }} aria-hidden="true">
      <Icono size={grande ? 24 : 20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
    </span>
  );
}

function GroupCard({ g, onOpen, abierto }: { g: GrupoTarjeta; onOpen: () => void; abierto: boolean }) {
  const shown = g.personas.slice(0, 3);
  const rest = g.personas.length - shown.length;
  return (
    <button className="cd gcard" type="button" data-grupo={g.id} onClick={onOpen} aria-current={abierto ? "true" : undefined}>
      <span className="gcard-h">
        <GrupoIcono icono={g.icono} color={g.color} />
        <span className="fila-t">
          <b>
            {g.nombre || t.grp.sinNombre}
            {g.archivado ? <span className="lk arch">{t.grp.archivado}</span> : null}
          </b>
          <span>{[t.grp.personas(g.miembros), t.grp.nGastos(g.gastos)].join(" · ")}</span>
        </span>
        {g.banda.estado === "settled" ? <span className="gsaldado">{t.grp.todoSaldado}</span> : null}
      </span>
      {shown.length > 0 ? (
        <span className="gpeople">
          {shown.map((p, i) => (
            <span className="gp" key={i}>
              <span>{p.sentido === "debes" ? t.grp.leDebes(who(p.nombre)) : t.grp.teDebe(who(p.nombre))}</span>
              <Monto importe={p.importe} divisa={p.divisa} className={`amt ${p.sentido === "debes" ? "owe" : "owed"}`} />
            </span>
          ))}
          {rest > 0 ? <span className="gp more">{t.grp.yMas(rest)}</span> : null}
        </span>
      ) : null}
    </button>
  );
}

export function Cabecera({ resumen }: { resumen: GruposLista["resumen"] }) {
  const n = resumenNeto(resumen);
  const confirmar = resumen.pagosPorConfirmar > 0 ? <span className="inout">{t.grp.pagosPorConfirmar(resumen.pagosPorConfirmar)}</span> : null;
  if (!n) {
    return (
      <CifraPrincipal rotulo={t.grp.enTusGrupos} explica={[t.grp.totalExplica]} debajo={confirmar}>
        <span className="g-lineas">
          {resumen.teDeben.length > 0 ? <span className="amt owed">{t.grp.teDeben(joinMoney(resumen.teDeben))}</span> : null}
          {resumen.debes.length > 0 ? <span className="amt owe">{t.grp.debes(joinMoney(resumen.debes))}</span> : null}
        </span>
      </CifraPrincipal>
    );
  }
  if (n.divisa === null) {
    return (
      <CifraPrincipal rotulo={t.grp.enTusGrupos} debajo={confirmar}>
        {t.grp.todoSaldado}
      </CifraPrincipal>
    );
  }
  const sim = simboloDivisa(n.divisa);
  const rotulo = n.neto > 0.005 ? t.grp.netoTeDeben(sim) : n.neto < -0.005 ? t.grp.netoDebes(sim) : t.grp.netoAMano(sim);
  const total = n.teDeben + n.debes;
  return (
    <CifraPrincipal
      rotulo={rotulo}
      explica={[t.grp.totalExplica]}
      className="g-head"
      debajo={
        <>
          {total > 0 ? (
            <div className="gbar" aria-hidden="true">
              <i className="owe" style={{ flexGrow: n.debes }} />
              <i className="owed" style={{ flexGrow: n.teDeben }} />
            </div>
          ) : null}
          <div className="g-lados">
            <span>
              <span className="owe-t">↗ {t.grp.rotDebes}</span>
              <Monto importe={n.debes} divisa={n.divisa} className="amt" />
            </span>
            <span className="der">
              <span className="owed-t">{t.grp.rotTeDeben} ↙</span>
              <Monto importe={n.teDeben} divisa={n.divisa} className="amt" />
            </span>
          </div>
          {confirmar}
        </>
      }
    >
      <Monto importe={Math.abs(n.neto)} divisa={n.divisa} tam="hero" className={n.neto > 0.005 ? "owed" : n.neto < -0.005 ? "owe" : ""} />
    </CifraPrincipal>
  );
}

function List({ data, viejo, open, onOpen, onNuevo }: { data: ListaGrupos; viejo: (() => void) | null; open: string | null; onOpen: (id: string) => void; onNuevo?: () => void }) {
  const { resumen, grupos } = data;
  // Los archivados, en su sección plegable al final (`groups.settings.showArchivedCount` de la app). Se despliega sola si
  // lo abierto es uno de ellos: si no, su tarjeta marcada quedaría escondida.
  const activos = grupos.filter((g) => !g.archivado);
  const archivados = grupos.filter((g) => g.archivado);
  const abiertoArchivado = archivados.some((g) => g.id === open);
  const [verArchivados, setVerArchivados] = useState(abiertoArchivado);
  useEffect(() => {
    if (abiertoArchivado) setVerArchivados(true);
  }, [abiertoArchivado]);
  return (
    <div className="glista">
      {viejo ? <Desactualizado onRetry={viejo} /> : null}
      <Cabecera resumen={resumen} />
      {onNuevo ? (
        <div className="gm-nuevo">
          <button className="btn-p" type="button" onClick={onNuevo}>
            <Plus aria-hidden={true} focusable={false} />
            {tGestion.nuevoGrupo}
          </button>
        </div>
      ) : null}
      {grupos.length === 0 ? (
        <section className="cd">
          <h2>{t.grp.sinGrupos}</h2>
          <p className="empty">{t.grp.sinGruposNota}</p>
        </section>
      ) : (
        <>
          {activos.length > 0 ? (
            <div className="ggrid">
              {activos.map((g) => (
                <GroupCard key={g.id} g={g} abierto={open === g.id} onOpen={() => onOpen(g.id)} />
              ))}
            </div>
          ) : null}
          {archivados.length > 0 ? (
            <section className="garch" aria-label={tg.verArchivados(archivados.length)}>
              <button className="cap-btn garch-b" type="button" aria-expanded={verArchivados} aria-controls="grupos-archivados" onClick={() => setVerArchivados((v) => !v)}>
                <ChevronDown aria-hidden={true} focusable={false} className={verArchivados ? "gira" : undefined} />
                {verArchivados ? tg.ocultarArchivados : tg.verArchivados(archivados.length)}
              </button>
              <div className="ggrid" id="grupos-archivados" hidden={!verArchivados}>
                {archivados.map((g) => (
                  <GroupCard key={g.id} g={g} abierto={open === g.id} onOpen={() => onOpen(g.id)} />
                ))}
              </div>
            </section>
          ) : null}
        </>
      )}
      {data.incompleto ? <p className="note-y">{t.grp.incompleto}</p> : null}
      <p className="note-y">{data.puedeEscribir ? t.grp.notaEscribe : t.grp.nota}</p>
    </div>
  );
}


// ─── Escribir (opción A) ───────────────────────────────────────────────────────────────────────────────────────

type Miembro = GrupoDetalle["miembros"][number];

/** El instante que se guarda: hoy, ahora; otro día, a mediodía local (no cambia de día en ningún huso cercano). */
export function instantFor(day: string): string {
  if (day === todayKey()) return new Date().toISOString();
  return new Date(`${day}T12:00:00`).toISOString();
}

/** Un id por formulario abierto: si el envío se repite (red lenta, doble toque), el gateway no lo duplica. */
export function useOnceId(): string {
  return useRef(crypto.randomUUID()).current;
}

// ─── Un envío que falla con la hoja ya cerrada (YAL-564): la lógica, en `envioDesdeHoja.ts` ─────────────────────

/** El aviso, encima de todo. Lo pinta `Shell.tsx` una sola vez. */
export function AvisoDeEnvio() {
  const e = useSyncExternalStore(seguirEnvio, envioFallidoActual, envioFallidoActual);
  useEffect(() => {
    if (!e?.hecho) return;
    const id = window.setTimeout(cerrarAvisoDeEnvio, 2800);
    return () => window.clearTimeout(id);
  }, [e]);
  if (!e) return null;
  if (e.hecho) {
    return (
      <div className="toast" role="status">
        {e.hecho}
      </div>
    );
  }
  return (
    <div className="envio-fallido" role="alert">
      <CircleAlert aria-hidden={true} focusable={false} />
      <span className="envio-t">
        <b>
          {tGestion.noSeGuardo}
          {e.titulo ? ` · ${e.titulo}` : ""}
        </b>
        {e.detalle ? <span>{e.detalle}</span> : null}
        <span>{e.error}</span>
      </span>
      {e.reintentar ? (
        <button className="btn-s btn-xs" type="button" disabled={e.reintentando} onClick={() => void e.reintentar?.()}>
          {e.reintentando ? tGestion.reintentando : t.app.reintentar}
        </button>
      ) : null}
      <button className="ib" type="button" aria-label={t.app.cerrar} onClick={cerrarAvisoDeEnvio}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );
}

function errorText(err: unknown): string {
  const body = err instanceof ApiError ? err.body : {};
  const key = body.error === "limite" ? "limite" : body.error === "no_permitido" ? String(body.motivo ?? "otro") : typeof body.campo === "string" ? body.campo : "otro";
  return t.grp.errores[key] ?? t.grp.errores.otro!;
}

export function Sheet({ title, onClose, onSubmit, inicial, children }: {
  title: string;
  onClose: () => void;
  onSubmit?: () => void;
  inicial?: React.RefObject<HTMLElement | null>;
  children: React.ReactNode;
}) {
  return (
    <Hoja etiqueta={title} onClose={onClose} onSubmit={onSubmit} inicial={inicial}>
      <h2>
        {title}
        <button className="btn-s" type="button" onClick={onClose}>
          {onSubmit ? t.app.cancelar : t.grp.cerrar}
        </button>
      </h2>
      {children}
    </Hoja>
  );
}

export function AmountField({ divisa, divisas, setDivisa, value, onChange, inputRef }: {
  divisa: string;
  divisas: string[];
  setDivisa: (d: string) => void;
  value: string;
  onChange: (v: string) => void;
  inputRef: React.RefObject<HTMLInputElement | null>;
}) {
  return (
    <label className="amt-in">
      {divisas.length > 1 ? (
        <select className="amt-cur" value={divisa} onChange={(e) => setDivisa(e.target.value)} aria-label={t.grp.divisaCampo}>
          {divisas.map((d) => (
            <option key={d} value={d}>
              {d}
            </option>
          ))}
        </select>
      ) : (
        <span>{divisa}</span>
      )}
      <input ref={inputRef} inputMode="decimal" autoComplete="off" aria-label={t.app.importe} placeholder="0.00" value={value} onChange={(e) => onChange(e.target.value)} maxLength={16} />
    </label>
  );
}

function ExpenseSheet({ data, onClose, onDone }: { data: GrupoDetalle; onClose: () => void; onDone: (msg: string) => void }) {
  const id = useOnceId();
  const me = data.miembros.find((m) => m.esTu);
  const [importe, setImporte] = useState("");
  const [divisa, setDivisa] = useState(data.divisa ?? data.divisas[0] ?? "PEN");
  const [descripcion, setDescripcion] = useState("");
  const [pagadoPor, setPagadoPor] = useState(me?.clave ?? data.miembros[0]?.clave ?? "");
  const [fecha, setFecha] = useState(todayKey());
  const [entre, setEntre] = useState<string[]>(data.miembros.map((m) => m.clave));
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const amountRef = useRef<HTMLInputElement>(null);
  useEffect(() => amountRef.current?.focus(), []);
  const n = importeValido(importe);
  const ordered = data.miembros.filter((m) => entre.includes(m.clave)).map((m) => m.clave);
  const parts = useMemo(() => new Map((n ? equalSplit(n, ordered) ?? [] : []).map((p) => [p.member, p.amount])), [n, ordered.join("|")]);
  const label = (m: Miembro) => (m.esTu ? t.grp.tu : who(m.nombre));
  const viva = useHojaViva();

  const send = async () => {
    if (n === null) return setError(t.grp.errores.importe!);
    if (!descripcion.trim()) return setError(t.grp.errores.descripcion!);
    if (ordered.length === 0) return setError(t.grp.errores.participantes!);
    setSending(true);
    setError(null);
    const cuerpo = { grupo: data.id, id, descripcion: descripcion.trim(), importe: n, divisa, pagadoPor, fecha: instantFor(fecha), participantes: ordered };
    await enviarDesdeHoja({
      viva,
      titulo: t.grp.nuevoGasto,
      detalle: `${cuerpo.descripcion} · ${money(n, divisa)}`,
      enviar: async () => {
        await postJson("/api/grupos/gasto", cuerpo);
        onDone(t.grp.gastoHecho);
      },
      alFallar: (err) => setError(errorText(err)),
      textoDe: errorText,
      hecho: t.grp.gastoHecho,
    });
    setSending(false);
  };

  return (
    <Sheet title={t.grp.nuevoGasto} onClose={onClose} onSubmit={() => void send()} inicial={amountRef}>
      <AmountField divisa={divisa} divisas={data.divisas} setDivisa={setDivisa} value={importe} onChange={setImporte} inputRef={amountRef} />
      <label className="fld">
        <span>{t.app.descripcion}</span>
        <input value={descripcion} onChange={(e) => setDescripcion(e.target.value)} placeholder={t.app.descripcionPh} maxLength={120} required />
      </label>
      <label className="fld">
        <span>{t.grp.pagadoPorCampo}</span>
        <select value={pagadoPor} onChange={(e) => setPagadoPor(e.target.value)}>
          {data.miembros.map((m) => (
            <option key={m.clave} value={m.clave}>
              {label(m)}
            </option>
          ))}
        </select>
      </label>
      <label className="fld">
        <span>{t.app.fecha}</span>
        <input type="date" value={fecha} max={todayKey()} onChange={(e) => setFecha(e.target.value)} required />
      </label>
      <fieldset className="fld who-list">
        <legend>{t.grp.entre}</legend>
        {data.miembros.map((m) => {
          const on = entre.includes(m.clave);
          const part = parts.get(m.clave);
          return (
            <label className="who" key={m.clave}>
              <input type="checkbox" checked={on} onChange={() => setEntre((xs) => (on ? xs.filter((x) => x !== m.clave) : [...xs, m.clave]))} />
              <span className="t">{label(m)}</span>
              <span className="amt">{on && part !== undefined ? money(part, divisa) : ""}</span>
            </label>
          );
        })}
      </fieldset>
      <p className="note-y">{t.grp.soloIgual}</p>
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      <button className="btn-p" type="submit" disabled={sending}>
        {sending ? t.grp.guardando : t.grp.anadir}
      </button>
    </Sheet>
  );
}

type QuienPaga = Pick<Miembro, "clave" | "nombre" | "esTu">;
/** Lo que la hoja de pago necesita de un grupo. */
export type DatosDePago = Pick<GrupoDetalle, "id" | "divisa" | "divisas"> & { miembros: QuienPaga[] };

export interface PagoInicial {
  de: string;
  a: string;
  importe: number;
  divisa: string;
}

export function SettleSheet({ data, inicial, onClose, onDone }: { data: DatosDePago; inicial: PagoInicial | null; onClose: () => void; onDone: (msg: string) => void }) {
  const id = useOnceId();
  const me = data.miembros.find((m) => m.esTu);
  const other = data.miembros.find((m) => !m.esTu);
  const [de, setDe] = useState(inicial?.de ?? me?.clave ?? "");
  const [a, setA] = useState(inicial?.a ?? other?.clave ?? "");
  const [importe, setImporte] = useState(inicial ? inicial.importe.toFixed(2) : "");
  const [divisa, setDivisa] = useState(inicial?.divisa ?? data.divisa ?? data.divisas[0] ?? "PEN");
  const [fecha, setFecha] = useState(todayKey());
  const [nota, setNota] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const amountRef = useRef<HTMLInputElement>(null);
  useEffect(() => amountRef.current?.focus(), []);
  const label = (m: QuienPaga) => (m.esTu ? t.grp.tu : who(m.nombre));
  const nameOf = (k: string) => {
    const m = data.miembros.find((x) => x.clave === k);
    return m ? label(m) : "";
  };
  // `SettlementSaldar23Logic.confirmsOnRecord`: si no lo apunta ni quien paga ni quien recibe, espera a quien recibe.
  const pendiente = !!me && me.clave !== de && me.clave !== a;
  // Si la divisa del pago no está entre las del grupo (una deuda convertida), se añade para que el selector la enseñe.
  const divisas = data.divisas.includes(divisa) ? data.divisas : [...data.divisas, divisa];

  const viva = useHojaViva();

  const send = async () => {
    const n = importeValido(importe);
    if (n === null) return setError(t.grp.errores.importe!);
    if (!de || !a || de === a) return setError(t.grp.errores.personas!);
    setSending(true);
    setError(null);
    const cuerpo = { grupo: data.id, id, de, a, importe: n, divisa, fecha: instantFor(fecha), nota: nota.trim() };
    const hecho = pendiente ? t.grp.pagoPendienteHecho(nameOf(a)) : t.grp.pagoHecho;
    await enviarDesdeHoja({
      viva,
      titulo: t.grp.saldar,
      detalle: `${nameOf(de)} → ${nameOf(a)} · ${money(n, divisa)}`,
      enviar: async () => {
        await postJson("/api/grupos/pago", cuerpo);
        onDone(hecho);
      },
      alFallar: (err) => setError(errorText(err)),
      textoDe: errorText,
      hecho,
    });
    setSending(false);
  };

  return (
    <Sheet title={t.grp.saldar} onClose={onClose} onSubmit={() => void send()} inicial={amountRef}>
      <label className="fld">
        <span>{t.grp.quienPaga}</span>
        <select value={de} onChange={(e) => setDe(e.target.value)}>
          {data.miembros.map((m) => (
            <option key={m.clave} value={m.clave}>
              {label(m)}
            </option>
          ))}
        </select>
      </label>
      <label className="fld">
        <span>{t.grp.aQuien}</span>
        <select value={a} onChange={(e) => setA(e.target.value)}>
          {data.miembros.map((m) => (
            <option key={m.clave} value={m.clave}>
              {label(m)}
            </option>
          ))}
        </select>
      </label>
      <AmountField divisa={divisa} divisas={divisas} setDivisa={setDivisa} value={importe} onChange={setImporte} inputRef={amountRef} />
      <label className="fld">
        <span>{t.app.fecha}</span>
        <input type="date" value={fecha} max={todayKey()} onChange={(e) => setFecha(e.target.value)} required />
      </label>
      <label className="fld">
        <span>{t.grp.notaOpcional}</span>
        <input value={nota} onChange={(e) => setNota(e.target.value)} maxLength={300} />
      </label>
      {pendiente && a ? <p className="note-y">{t.grp.pendienteDe(nameOf(a))}</p> : null}
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      <button className="btn-p" type="submit" disabled={sending}>
        {sending ? t.grp.guardando : t.grp.apuntarPago}
      </button>
    </Sheet>
  );
}

function InviteSheet({ data, onClose }: { data: GrupoDetalle; onClose: () => void }) {
  const [link, setLink] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);
  const asked = useRef(false);
  useEffect(() => {
    if (asked.current) return;
    asked.current = true;
    postJson<{ enlace: string }>("/api/grupos/invitar", { grupo: data.id }).then((r) => setLink(r.enlace), (err) => setError(errorText(err)));
  }, [data.id]);
  const copy = async () => {
    if (!link) return;
    try {
      await navigator.clipboard.writeText(link);
      setCopied(true);
    } catch {
      setCopied(false);
    }
  };
  return (
    <Sheet title={t.grp.invitarTitulo} onClose={onClose}>
      <p className="empty">{t.grp.invitarCuerpo}</p>
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : link ? (
        <>
          <input className="link-in" readOnly value={link} aria-label={t.grp.invitarTitulo} onFocus={(e) => e.currentTarget.select()} />
          <p className="note-y">{t.grp.invitarComo}</p>
          <button className="btn-p" type="button" onClick={() => void copy()}>
            {copied ? t.grp.copiado : t.grp.copiar}
          </button>
        </>
      ) : (
        <p className="empty" aria-busy="true">
          {t.grp.generando}
        </p>
      )}
    </Sheet>
  );
}

export const TABS = ["saldos", "gastos", "pagos"] as const;
export type Tab = (typeof TABS)[number];
/** Las de un grupo: las de una persona más «Estadísticas» (lote 20), que solo tiene sentido dentro de un grupo. */
export const TABS_GRUPO = [...TABS, "estadisticas"] as const;
export type TabGrupo = (typeof TABS_GRUPO)[number];
const NOMBRE_TAB: Record<TabGrupo, string> = { saldos: t.grp.saldos, gastos: t.grp.gastos, pagos: t.grp.pagos, estadisticas: tGrupoEst.pestana };

type Fallo = "no_existe" | "otro" | null;

/** Lo abierto (un grupo o una persona), que se vuelve a pedir con cada refresco y tras guardar. */
export function useAbierto<T>(id: string, refresco: number) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<Fallo>(null);
  const [pedir] = useState(ultimoPedido);
  const load = useCallback(() => {
    setError(null);
    return pedir(getJson<T>(`/api/grupos/detalle?id=${encodeURIComponent(id)}`), setData, (err) =>
      setError(err instanceof ApiError && err.status === 404 ? "no_existe" : "otro"),
    );
  }, [id, pedir]);
  useEffect(() => load(), [load, refresco]);
  return { data: error === "no_existe" ? null : data, error, load };
}

/** El marco de lo abierto: «‹ Grupos» en el celular, la carga y los fallos. Sin `children`, aún no hay datos. */
export function Abierto({ titulo, volver, noExiste, error, load, onBack, children }: {
  titulo: string;
  volver: string;
  noExiste: string;
  error: Fallo;
  load: () => void;
  onBack?: () => void;
  children?: ReactNode;
}) {
  const caja = useRef<HTMLDivElement>(null);
  // En el celular lo abierto ocupa el sitio de la lista: el foco pasa a él, o se quedaría en un botón que ya no está.
  useEffect(() => {
    if (onBack) caja.current?.focus({ preventScroll: true });
    // Solo al abrirlo.
  }, []);
  return (
    <div className="gdet" ref={caja} tabIndex={-1} role="group" aria-label={titulo} aria-busy={!children && !error ? true : undefined}>
      {/* En escritorio ancho la lista está al lado y no hace falta. */}
      {onBack ? (
        <button className="cap-btn back" type="button" onClick={onBack}>
          <ChevronLeft aria-hidden={true} focusable={false} />
          {volver}
        </button>
      ) : null}
      {children ? (
        <>
          {error ? <Desactualizado onRetry={load} /> : null}
          {children}
        </>
      ) : error ? (
        <Failed message={error === "no_existe" ? noExiste : t.grp.noDisponible} retry={error === "otro" ? load : undefined} />
      ) : (
        <Skeleton />
      )}
    </div>
  );
}

/** Las pestañas de lo abierto. */
export function Pestanas<T extends TabGrupo = Tab>({ tab, url, etiqueta, tabs = TABS as readonly TabGrupo[] as readonly T[] }: {
  tab: T;
  url: (tab: T) => string;
  etiqueta: string;
  tabs?: readonly T[];
}) {
  return (
    <div className="psegs gtabs" role="tablist" aria-label={etiqueta}>
      {tabs.map((x) => (
        <button key={x} type="button" role="tab" className="pseg" aria-selected={tab === x} onClick={() => nav().ir(url(x), { reemplazar: true })}>
          {NOMBRE_TAB[x]}
        </button>
      ))}
    </div>
  );
}

const tuO = (n: string, esTu: boolean) => (esTu ? t.grp.tu : who(n));

/** `donde`: el grupo, cuando la lista junta varios. */
/** `onOpen` (lote 10): la fila abre el gasto, y va bajo la cabecera de su día, así que no repite la fecha. */
export function FilaGasto({ g, donde, onOpen }: { g: GrupoDetalle["gastos"][number]; donde?: string; onOpen?: () => void }) {
  const sim = simboloPorNombre(useCategorias(), g.categoria, { primero: "subcategoria" });
  const extra = [g.saldoInicial ? t.grp.saldoInicial : null, g.saldado ? t.grp.saldado : null];
  const contenido = (
    <>
      <span className="circ chico" style={{ background: sim.color }} aria-hidden="true">
        <sim.Icono size={16} strokeWidth={2.4} aria-hidden={true} focusable={false} />
      </span>
      <span className="t">
        <b>{g.descripcion || g.categoria || t.app.gasto}</b>
        <span>{[g.pagasteTu ? t.grp.pagasteTu : t.grp.pagadoPor(who(g.pagadoPor)), onOpen ? null : shortDate(g.fecha), ...extra].filter(Boolean).join(" · ")}</span>
        {donde ? <span>{donde}</span> : null}
      </span>
      <span className="amt-col">
        <span className="amt">{money(g.importe, g.divisa)}</span>
        <small className="amt-s">{g.tuParte !== null ? t.grp.tuParte(money(g.tuParte, g.divisa)) : t.grp.noParticipas}</small>
      </span>
    </>
  );
  // Abrirlo enseña su reparto (lote 10). Desde Personas la fila sigue siendo solo lectura.
  return onOpen ? (
    <button className="row gg-fila" type="button" onClick={onOpen}>
      {contenido}
    </button>
  ) : (
    <div className="row">{contenido}</div>
  );
}

export function FilaPago({ p, donde, marca }: { p: GrupoDetalle["pagos"][number]; donde?: string; marca?: string }) {
  return (
    <div className="row">
      <span className="t">
        <b>
          {tuO(p.de, p.deTi)} → {tuO(p.a, p.aTi)}
        </b>
        <span>{[marca, shortDate(p.fecha), p.nota, p.confirmado ? null : t.grp.porConfirmar].filter(Boolean).join(" · ")}</span>
        {donde ? <span>{donde}</span> : null}
      </span>
      <span className={`amt${p.deTi ? " owe" : p.aTi ? " owed" : ""}`}>{money(p.importe, p.divisa)}</span>
    </div>
  );
}

function Detail({ id, tab, url, tarjeta, refresco, onSaved, onBack, onLeft }: {
  id: string;
  tab: TabGrupo;
  /** La dirección de este grupo en una pestaña. */
  url: (tab: TabGrupo) => string;
  tarjeta: GrupoTarjeta | undefined;
  refresco: number;
  /** Se guardó un gasto o un pago: la lista y la cabecera también cambian. */
  onSaved: () => void;
  onBack?: () => void;
  /** Saliste del grupo (paridad 5/9): ya no es tuyo y se vuelve a la lista. */
  onLeft: () => void;
}) {
  const { data, error, load } = useAbierto<GrupoDetalle>(id, refresco);
  const paso = usePaso();
  const [hecho, setHecho] = useState<string | null>(null);
  const marco = { titulo: data?.nombre || tarjeta?.nombre || t.app.grupos, volver: t.grp.volver, noExiste: t.grp.noExiste, error, load, onBack };
  if (!data) return <Abierto {...marco} />;
  const name = tuO;
  const cerrar = () => nav().cerrar();
  /** La hoja va sobre la dirección de ESTE grupo: en escritorio el primero se ve sin estar en ella. */
  const abrir = (capa: { tipo: "gasto" | "boleta" | "invitar" | "resumenGrupo" | "ajustes" } | { tipo: "pago"; de?: string; a?: string; divisa?: string }) => {
    nav().ir(url(tab), { reemplazar: true });
    nav().abrir(capa);
  };
  const gasto = capaDe(paso, "gasto");
  const boleta = capaDe(paso, "boleta");
  const pago = capaDe(paso, "pago");
  const verGasto = capaDe(paso, "gastoGrupo");
  const gastoAbierto = typeof verGasto?.id === "string" ? data.gastos.find((g) => g.id === verGasto.id) : undefined;
  const ajustes = capaDe(paso, "ajustes");
  const editar = capaDe(paso, "editarGasto");
  const gastoEditado = typeof editar?.id === "string" ? data.gastos.find((g) => g.id === editar.id) : undefined;
  const abrirGasto = (gid: string) => {
    nav().ir(url(tab), { reemplazar: true });
    nav().abrir({ tipo: "gastoGrupo", id: gid });
  };
  const yo = data.miembros.find((m) => m.esTu);
  const administras = yo?.rol === "admin" || yo?.rol === "owner";
  // Quien confirma un pago pendiente es quien lo recibe (`SettlementSaldar23Logic`, C1).
  const pendientes = data.pagos.filter((p) => !p.confirmado);
  // El importe no viaja en el historial: es el de la deuda que se está saldando.
  const deuda = pago?.de ? data.deudas.find((d) => d.deClave === pago.de && d.aClave === pago.a && d.divisa === pago.divisa) : undefined;
  /** Se guardó lo de esa hoja. Tarda: si la persona ya la cerró, se queda donde está. */
  const done = (capa: Capa | undefined) => (msg: string) => {
    nav().cerrarSuya(capa);
    setHecho(msg);
    load();
    onSaved();
  };
  /** Algo de la gestión cambió el grupo sin cerrar una hoja (miembros, enlaces, un pago borrado). */
  const cambio = (msg: string) => {
    setHecho(msg);
    load();
    onSaved();
  };
  const opts = [data.menosPagos ? t.grp.menosPagos : null, data.unaSolaMoneda ? t.grp.todoEn(data.unaSolaMoneda) : null].filter(Boolean).join(" · ");
  return (
    <Abierto {...marco}>
      <section className="gdet-h" aria-label={data.nombre || t.grp.sinNombre}>
        <div className="gdet-t">
          <GrupoIcono icono={data.icono ?? tarjeta?.icono ?? null} color={data.color ?? tarjeta?.color ?? null} grande />
          <span className="fila-t">
            <b>
              {data.nombre || t.grp.sinNombre}
              {data.archivado ? <span className="lk arch">{t.grp.archivado}</span> : null}
            </b>
            <span>{[t.grp.personas(data.miembros.length), tarjeta ? t.grp.nGastos(tarjeta.gastos) : null, opts].filter(Boolean).join(" · ")}</span>
          </span>
        </div>
        <div className="g-lineas">
          {data.banda.estado === "settled" ? <span className="amt">{t.grp.todoSaldado}</span> : null}
          {data.banda.teDeben.length > 0 ? <span className="amt owed">{t.grp.teDeben(joinMoney(data.banda.teDeben))}</span> : null}
          {data.banda.debes.length > 0 ? <span className="amt owe">{t.grp.debes(joinMoney(data.banda.debes))}</span> : null}
        </div>
        {data.puedeEscribir || data.puedeGestionar ? (
          <div className="psegs gacts">
            {data.puedeEscribir ? (
              <>
            <button className="pseg prim" type="button" onClick={() => abrir({ tipo: "gasto" })}>
              <Pencil aria-hidden={true} focusable={false} />
              {t.grp.nuevoGasto}
            </button>
            <button className="pseg" type="button" onClick={() => abrir({ tipo: "boleta" })}>
              <ReceiptText aria-hidden={true} focusable={false} />
              {tBoleta.titulo}
            </button>
            <button className="pseg" type="button" onClick={() => abrir({ tipo: "pago" })}>
              <ArrowLeftRight aria-hidden={true} focusable={false} />
              {t.grp.saldar}
            </button>
            {data.puedeInvitar ? (
              <button className="pseg" type="button" onClick={() => abrir({ tipo: "invitar" })}>
                <UserPlus aria-hidden={true} focusable={false} />
                {t.grp.invitar}
              </button>
            ) : null}
              </>
            ) : null}
            {data.puedeGestionar ? <BotonAjustes onClick={() => abrir({ tipo: "ajustes" })} /> : null}
          </div>
        ) : null}
      </section>
      {hecho ? (
        <p className="ok-line" role="status">
          {hecho}
        </p>
      ) : null}
      {data.archivado || pendientes.length > 0 ? (
        <div className="gavisos">
          {data.archivado ? (
            <p className="gaviso">
              <b>{tg.grupoArchivado}</b>
              {data.puedeGestionar && data.soyAdmin ? (
                <button className="btn-s btn-xs" type="button" onClick={() => abrir({ tipo: "ajustes" })}>
                  {tGestion.desarchivar}
                </button>
              ) : (
                <span>{administras ? tg.adminDesarchiva : tg.soloAdmin}</span>
              )}
            </p>
          ) : null}
          {pendientes.map((p) => (
            <p className="gaviso pend" key={p.id}>
              <b>{p.aTi ? tg.diceQueTePago(who(p.de), money(p.importe, p.divisa)) : tg.faltaQue(tuO(p.a, p.aTi))}</b>
              <span>{p.aTi ? tg.confirmalo : [tuO(p.de, p.deTi), "→", tuO(p.a, p.aTi), money(p.importe, p.divisa)].join(" ")}</span>
            </p>
          ))}
        </div>
      ) : null}

      <Pestanas tab={tab} url={url} etiqueta={data.nombre} tabs={TABS_GRUPO} />

      {tab === "saldos" ? (
        <>
          <section className="cd">
            <h2>{t.grp.quienDebe}</h2>
            {data.deudas.length === 0 ? <p className="empty">{t.grp.nadieDebe}</p> : null}
            {data.deudas.map((d, i) => (
              <div className="row" key={i}>
                <span className="t">
                  <b>
                    {name(d.de, d.deTi)} → {name(d.a, d.aTi)}
                  </b>
                </span>
                <span className={`amt${d.deTi ? " owe" : d.aTi ? " owed" : ""}`}>{money(d.importe, d.divisa)}</span>
                {data.puedeEscribir ? (
                  <button
                    className="btn-s btn-xs"
                    type="button"
                    aria-label={`${t.grp.saldar}: ${name(d.de, d.deTi)} → ${name(d.a, d.aTi)}`}
                    onClick={() => abrir({ tipo: "pago", de: d.deClave, a: d.aClave, divisa: d.divisa })}
                  >
                    {t.grp.saldar}
                  </button>
                ) : null}
              </div>
            ))}
          </section>
          <section className="cd gpp">
            <h2>{t.grp.porPersona}</h2>
            {/* En el celular (o en una columna estrecha), una fila por persona con el saldo a la derecha y lo que pagó y le
                toca debajo, como la app; con sitio, la tabla. Solo se ve una de las dos. */}
            <div className="gpp-filas">
              {data.saldos.map((s, i) => (
                <div className="row" key={i}>
                  <span className="t">
                    <b>{name(s.nombre, s.esTu)}</b>
                    <span>
                      {t.grp.pago} {money(s.pago, s.divisa)} · {t.grp.leToca} {money(s.leToca, s.divisa)}
                    </span>
                  </span>
                  <span className={`amt${s.neto > 0.005 ? " owed" : s.neto < -0.005 ? " owe" : ""}`}>{money(s.neto, s.divisa, { sign: true })}</span>
                </div>
              ))}
            </div>
            <div className="tbl gpp-tabla" role="table">
              <div className="tr th" role="row">
                <span role="columnheader">{t.grp.miembros}</span>
                <span role="columnheader">{t.grp.pago}</span>
                <span role="columnheader">{t.grp.leToca}</span>
                <span role="columnheader">{t.grp.saldo}</span>
              </div>
              {data.saldos.map((s, i) => (
                <div className="tr" role="row" key={i}>
                  <span role="cell">{name(s.nombre, s.esTu)}</span>
                  <span role="cell" className="amt">{money(s.pago, s.divisa)}</span>
                  <span role="cell" className="amt">{money(s.leToca, s.divisa)}</span>
                  <span role="cell" className={`amt${s.neto > 0.005 ? " owed" : s.neto < -0.005 ? " owe" : ""}`}>{money(s.neto, s.divisa, { sign: true })}</span>
                </div>
              ))}
            </div>
          </section>
          {data.puedeGestionar ? (
            <MiembrosDelGrupo data={data} onChanged={cambio} />
          ) : (
            <section className="cd">
              <h2>{t.grp.miembros}</h2>
              {data.miembros.map((m, i) => (
                <div className="row" key={i}>
                  <span className="t">
                    <b>{name(m.nombre, m.esTu)}</b>
                  </span>
                  {m.rol === "admin" || m.rol === "owner" ? <span className="src">{t.grp.admin}</span> : null}
                </div>
              ))}
            </section>
          )}
        </>
      ) : null}

      {tab === "gastos" ? (
        <>
          {/* El presupuesto va arriba de los gastos, como en la app (`GroupRecordsView.budgetCard`). */}
          {data.presupuesto ? <PresupuestoDelGrupo p={data.presupuesto} /> : null}
          <GastosDelGrupo gastos={data.gastos} onOpen={abrirGasto} />
        </>
      ) : null}

      {tab === "estadisticas" ? <EstadisticasDelGrupo data={data} onResumen={() => abrir({ tipo: "resumenGrupo" })} /> : null}

      {tab === "pagos" ? (
        <section className="cd">
          {data.pagos.length === 0 ? <p className="empty">{t.grp.sinPagos}</p> : null}
          {data.pagos.map((p) =>
            data.puedeEscribir ? (
              <BorrarPago key={p.id} grupo={data.id} id={p.id} onEliminado={cambio}>
                <FilaPago p={p} marca={p.prestamo ? tg.prestamo : tg.pagoDeDeuda} />
              </BorrarPago>
            ) : (
              <FilaPago key={p.id} p={p} marca={p.prestamo ? tg.prestamo : tg.pagoDeDeuda} />
            ),
          )}
        </section>
      ) : null}

      {data.incompleto ? <p className="note-y">{t.grp.grupoIncompleto}</p> : null}
      <p className="note-y">{data.puedeEscribir ? t.grp.notaEscribe : t.grp.nota}</p>

      {data.puedeEscribir && gasto ? <ExpenseSheet data={data} onClose={cerrar} onDone={done(gasto)} /> : null}
      {data.puedeEscribir && boleta ? <DividirBoleta destino={{ tipo: "grupo", grupo: data }} onClose={cerrar} onDone={done(boleta)} /> : null}
      {data.puedeEscribir && pago ? (
        <SettleSheet
          data={data}
          inicial={deuda ? { de: deuda.deClave, a: deuda.aClave, importe: deuda.importe, divisa: deuda.divisa } : null}
          onClose={cerrar}
          onDone={done(pago)}
        />
      ) : null}
      {data.puedeEscribir && data.puedeInvitar && capaDe(paso, "invitar") ? <InviteSheet data={data} onClose={cerrar} /> : null}
      {gastoAbierto ? (
        <GastoGrupoHoja
          g={gastoAbierto}
          onClose={cerrar}
          pie={<AccionesDeGasto data={data} g={gastoAbierto} onEditar={() => nav().abrir({ tipo: "editarGasto", id: gastoAbierto.id })} onEliminado={done(verGasto)} />}
        />
      ) : null}
      {data.puedeEscribir && gastoEditado && !gastoEditado.saldoInicial ? <EditarGastoHoja data={data} g={gastoEditado} onClose={cerrar} onDone={done(editar)} /> : null}
      {data.puedeGestionar && ajustes ? (
        <AjustesHoja
          data={data}
          onClose={cerrar}
          onDone={done(ajustes)}
          onLeft={() => {
            onSaved();
            onLeft();
          }}
        />
      ) : null}
      {capaDe(paso, "resumenGrupo") && !data.resumen.vacio ? <ResumenHoja nombre={data.nombre || t.grp.sinNombre} color={tarjeta?.color ?? null} resumen={data.resumen} onClose={cerrar} /> : null}
    </Abierto>
  );
}

/** La pestaña Gastos: buscar dentro del grupo y los gastos por día (lote 10). Lo buscado no va en la dirección. */
function GastosDelGrupo({ gastos, onOpen }: { gastos: GrupoDetalle["gastos"]; onOpen: (id: string) => void }) {
  const [q, setQ] = useState("");
  const vistos = useMemo(() => buscarGastos(gastos, q), [gastos, q]);
  if (gastos.length === 0) {
    return (
      <section className="cd">
        <p className="empty">{t.grp.sinGastos}</p>
      </section>
    );
  }
  return (
    <>
      <label className="cap-buscar gg-buscar">
        <Search aria-hidden={true} focusable={false} />
        <input type="search" aria-label={tg.buscar} placeholder={tg.buscar} value={q} onChange={(e) => setQ(e.target.value)} maxLength={60} />
      </label>
      <section className="cd gg-lista" aria-live="polite">
        {vistos.length === 0 ? <p className="empty">{tg.sinResultados}</p> : null}
        {porDia(vistos).map((d) => (
          <div className="gg-dia" key={d.dia ?? "sin-dia"}>
            {d.dia ? <h3 className="day">{dayLabel(d.dia)}</h3> : null}
            {d.gastos.map((g) => (
              <FilaGasto key={g.id} g={g} onOpen={() => onOpen(g.id)} />
            ))}
          </div>
        ))}
      </section>
    </>
  );
}

/** ¿La ventana es ancha (desde 1100 px, como el detalle de Registros)? Se recalcula al redimensionar. */
function useAncho(): boolean {
  const query = "(min-width: 1100px)";
  const [ancho, setAncho] = useState(() => typeof window !== "undefined" && window.matchMedia(query).matches);
  useEffect(() => {
    const mq = window.matchMedia(query);
    const on = () => setAncho(mq.matches);
    mq.addEventListener("change", on);
    return () => mq.removeEventListener("change", on);
  }, []);
  return ancho;
}

/**
 * Una lista y lo que se abre de ella: al lado desde 1100 px y en su sitio por debajo. Las tarjetas llevan `data-grupo` con su id.
 */
export function ListaYDetalle({ dir, ids, url, lista, detalle }: {
  dir: Direccion;
  ids: string[];
  /** La dirección de la lista o de algo abierto. */
  url: (id?: string) => string;
  lista: (abierto: string | null, abrir: (id: string) => void) => ReactNode;
  detalle: (id: string, onBack?: () => void) => ReactNode;
}) {
  const ancho = useAncho();
  const primero = useRef<string | null>(null);

  // En el celular, al salir de lo abierto la lista vuelve a donde estaba y el foco a su tarjeta.
  const deDonde = useRef<{ id: string; y: number } | null>(null);
  useLayoutEffect(() => {
    if (dir.id !== null || !deDonde.current) return;
    const { id, y } = deDonde.current;
    deDonde.current = null;
    if (ancho) return;
    window.scrollTo(0, y);
    document.querySelector<HTMLElement>(`[data-grupo="${CSS.escape(id)}"]`)?.focus({ preventScroll: true });
  }, [dir.id, ancho]);

  // En escritorio ancho se abre el primero, como el detalle de Registros: la columna de la derecha nunca queda vacía.
  // Ese primero se queda fijo: si una recarga cambia el orden, no se cierra lo que se estaba escribiendo en él.
  if (primero.current === null || !ids.includes(primero.current)) primero.current = ids[0] ?? null;
  const abierto = dir.id ?? (ancho ? primero.current : null);
  if (!ancho && abierto) return detalle(abierto, () => nav().cerrar(url()));
  const laLista = lista(abierto, (id) => {
    deDonde.current = { id, y: window.scrollY };
    // Con uno ya abierto al lado, el siguiente ocupa su paso: Atrás vuelve a la lista, no por todos los que se miraron.
    nav().ir(url(id), { reemplazar: dir.id !== null });
    if (!ancho) window.scrollTo(0, 0);
  });
  if (!abierto) return laLista;
  return (
    <div className="gsplit">
      {laLista}
      {detalle(abierto)}
    </div>
  );
}

export function Grupos({ dir, home, refresco, lista }: { dir: Direccion; home: Sec; refresco: number; lista: Pedido<ListaGrupos> }) {
  const { data, error, load } = lista;
  const paso = usePaso();
  const nuevo = capaDe(paso, "nuevoGrupo");
  const url = (id?: string, pestana?: TabGrupo) => escribirDireccion({ sec: "grupos", id, q: { pestana: pestana === "saldos" ? undefined : pestana } }, home);
  const tab = TABS_GRUPO.find((x) => x === dir.q.pestana) ?? "saldos";
  if (error && !data) return <Failed message={t.grp.noDisponible} retry={load} />;
  if (!data) return <Skeleton />;
  return (
    <>
      <ListaYDetalle
        dir={dir}
        ids={data.grupos.map((g) => g.id)}
        url={(id) => url(id)}
        lista={(abierto, abrir) => (
          <List data={data} viejo={error ? load : null} open={abierto} onOpen={abrir} onNuevo={data.puedeEscribir ? () => nav().abrir({ tipo: "nuevoGrupo" }) : undefined} />
        )}
        detalle={(id, onBack) => (
          <Detail
            key={id}
            id={id}
            tab={tab}
            url={(x) => url(id, x)}
            tarjeta={data.grupos.find((g) => g.id === id)}
            refresco={refresco}
            onSaved={load}
            onBack={onBack}
            onLeft={() => nav().ir(url(), { reemplazar: true })}
          />
        )}
      />
      {data.puedeEscribir && nuevo ? (
        <NuevoGrupoHoja
          miNombre={data.miNombre ?? null}
          onClose={() => nav().cerrar()}
          onDone={(id) => {
            load();
            // Una sola navegación que sustituye el paso de la hoja: `cerrarSuya` vuelve atrás después y la desharía.
            if (capaDe(nav().paso(), "nuevoGrupo")?.clave === nuevo.clave) nav().ir(url(id), { reemplazar: true });
          }}
        />
      ) : null}
    </>
  );
}

/** Lo que ve una cuenta «solo Grupos» en las secciones de la nube completa (lote 3, decisión D3). */
export function SoloGrupos({ onGroups }: { onGroups: () => void }) {
  return (
    <section className="cd">
      <h2>{t.app.soloGruposTitulo}</h2>
      <p className="empty">{t.app.soloGruposCuerpo}</p>
      <button className="btn-p" type="button" onClick={onGroups}>
        {t.app.irAGrupos}
      </button>
    </section>
  );
}
