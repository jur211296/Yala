/**
 * Grupos (lote 3): la lista con lo que te deben y lo que debes, y el detalle de cada grupo con quién le debe a quién,
 * los saldos por persona, los gastos y los pagos. Las cifras salen del núcleo compartido
 * (`shared-core/src/logic/groupBalances.ts`, con paridad contra `GroupBalanceService` de la app).
 *
 * Escribir (opción A de Jürgen, 14-nov; solo staging): «Nuevo gasto» con reparto igual, «Saldar» y «Invitar». Lo hace el
 * gateway con el rol propio de la web (`webapp/src/worker/groupsWrite.ts`); el reparto que se enseña es el mismo
 * `equalSplit` que guarda, con paridad contra `GroupSplitCalculator`. Desde la paridad 5/9 (`GrupoGestion.tsx`) también se
 * crea un grupo, se ajusta, se archiva o se deja, se editan o borran gastos y pagos, y se gestionan miembros y enlaces.
 * Las opciones, el presupuesto, los administradores, ceder o eliminar y los saldos iniciales están en `GrupoAdministrar.tsx`; traer
 * un grupo de otra app, en `TraerGrupo.tsx`, y entrar con una invitación, en `Unirse.tsx` (YAL-934). Confirmar pagos sigue en el
 * iPhone.
 *
 * Rediseño del 28-dic-2026: arriba, «Te deben» y «Debes»; una tarjeta con la lista y, desde 1121 px de ventana, el grupo
 * abierto al costado (por debajo se entra a él). En Saldos la Gota dice quién debe y cuánto falta (`saldosDeGrupo.ts`), y
 * cada deuda lleva «Recordar», que copia un mensaje, y «Saldar».
 *
 * El grupo abierto y su pestaña salen de la dirección (`/grupos/<id>?pestana=gastos`), y cada hoja es un paso del historial
 * (`navegacion.ts`): Atrás cierra la hoja, luego el grupo, y vuelve a la lista.
 *
 * Personas (`Personas.tsx`, lote 7 de la auditoría del 16-dic-2026) es la otra mitad de la sección: lee la misma respuesta de
 * `/api/grupos`, que guarda `Shell.tsx` con `useListaGrupos`, y reusa de aquí la lista con su detalle, las filas y la hoja de
 * pago. Una persona no es un grupo: no sale en esta lista.
 */
import { Fragment, useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState, useSyncExternalStore, type ReactNode } from "react";
import { ArrowLeftRight, Check, ChevronDown, ChevronLeft, CircleAlert, Download, Plus, ReceiptText, Search, Share, Sparkles, UserPlus, X } from "lucide-react";
import type { GruposParaDescargar, PersonaTarjeta } from "../../worker/groups";
import { texts } from "../i18n";
import { ApiError, buscarGastos, buscarPagos, getJson, movimientosDe, porDia, postJson, tuParteDe, type Dinero, type GrupoDetalle, type GrupoTarjeta, type GruposLista } from "./api";
import { dayLabel, instantFor, moneyCompleto, shortDate, todayKey } from "./format";
import { cerrarAvisoDeEnvio, enviarDesdeHoja, envioFallidoActual, seguirEnvio, useHojaViva } from "./envioDesdeHoja";
import { Hoja } from "./Hoja";
import { importeValido } from "./importe";
import { capaDe, escribirDireccion, nav, usePaso, type Capa, type Direccion, type Sec } from "./navegacion";
import { MontoCompleto } from "./Monto";
import { simboloPorNombre, useCategorias } from "./categorias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";
import { Desactualizado, ultimoPedido } from "./Shell";
import { enOrden } from "../../../../shared-core/src/logic/groupSplit";
import { CampoCategoria, cuerpoDelReparto, errorDelReparto, OpcionesRapidas, pareja, partesDelReparto, RepartoGasto, repartoNuevo } from "./RepartoGasto";
import { tAdmin } from "../i18n/areas/grupos-administrar";
import { tBoleta, tGestion, tGrupos as tg } from "../i18n/areas/grupos";
import { HojaActivar } from "./CuentaYala";
import { DividirBoleta } from "./DividirBoleta";
import { GastoGrupoHoja } from "./GastoGrupo";
import { AccionesDeGasto, AjustesHoja, BorrarPago, BotonAjustes, Confirmar, EditarGastoHoja, MiembrosDelGrupo, monedasPara } from "./GrupoGestion";
import { difierenLosPares, gestionaSaldos, PresupuestoHoja, SaldoInicialHoja, saldoDeMiembro, saldosIniciales, SaldosIniciales, type IrASaldar } from "./GrupoAdministrar";
import { EmparejarHoja, FaltanSaldos } from "./TraerGrupo";
import { BotonTengoEnlace, EnEspera, UnirseHoja } from "./Unirse";
import { csvDeVarios, descargarArchivo, EstadisticasDelGrupo, PresupuestoDelGrupo } from "./GrupoEstadisticas";
import { NuevoGrupo } from "./grupos/AsistenteGrupo";
import { ResumenHoja } from "./GrupoResumen";
import { tCuentaYala } from "../i18n/areas/cuenta-yala";
import { tAyuda } from "../i18n/areas/grupos-ayuda";
import { tGrupoEst } from "../i18n/areas/grupo-estadisticas";
import { tLista as tl } from "../i18n/areas/grupos-lista";
import { tPersonaAcc } from "../i18n/areas/personas-acciones";
import { tYalaIa } from "../i18n/areas/yala-ia";
import { tSaldos as ts } from "../i18n/areas/grupos-saldos";
import { Avatar } from "./Avatar";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { fraseDeSaldos, repartirDeudas, saldable, tonoDe, totales, trasElPago, type Deuda, type TrasElPago } from "./saldosDeGrupo";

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
  return list.map((d) => moneyCompleto(d.importe, d.divisa)).join(" · ");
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

function GrupoIcono({ icono, color }: { icono: string | null; color: string | null }) {
  const Icono = iconoLucide(icono, "person.2.fill");
  return (
    <span className="circ" style={{ background: colorSeguro(color, COLOR_POR_DEFECTO) }} aria-hidden="true">
      <Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
    </span>
  );
}

/** A la derecha de una fila: lo que te deben y lo que debes con ese grupo o persona, una línea por divisa. */
export function SaldoDeFila({ teDeben, debes, dice }: { teDeben: Dinero[]; debes: Dinero[]; /** Cómo se dice cada lado. */ dice: { teDeben: string; debes: string } }) {
  if (teDeben.length + debes.length === 0) {
    return (
      <span className="gru-q">
        <small>{t.grp.todoSaldado}</small>
        <Check className="gru-ok" size={18} aria-hidden={true} focusable={false} />
      </span>
    );
  }
  const lado = (lista: Dinero[], rotulo: string, clase: string) =>
    lista.length > 0 ? (
      <span className="gru-q">
        <small>{rotulo}</small>
        {lista.map((d) => (
          <MontoCompleto key={d.divisa} importe={d.importe} divisa={d.divisa} className={clase} />
        ))}
      </span>
    ) : null;
  return (
    <span className="gru-qs">
      {lado(teDeben, dice.teDeben, "amt in")}
      {lado(debes, dice.debes, "amt")}
    </span>
  );
}

/** Con quién tienes algo pendiente en un grupo: hasta tres personas y «y N más», como la tarjeta de la app (`personRows`). */
const PERSONAS_EN_LA_FILA = 3;

function FilaGrupo({ g, onOpen, abierto }: { g: GrupoTarjeta; onOpen: () => void; abierto: boolean }) {
  const mas = g.personas.length - PERSONAS_EN_LA_FILA;
  const pendientes = g.pendientes ?? 0;
  return (
    <button className="gru-fila" type="button" data-grupo={g.id} onClick={onOpen} aria-current={abierto ? "true" : undefined}>
      <GrupoIcono icono={g.icono} color={g.color} />
      <span className="fila-t">
        <b>{g.nombre || t.grp.sinNombre}</b>
        <span>{tl.miembros(g.miembros)}</span>
        {pendientes > 0 ? <span className="gru-pend">{tl.solicitudes(pendientes)}</span> : null}
        {g.personas.slice(0, PERSONAS_EN_LA_FILA).map((p, i) => (
          <span key={i} className="gru-con">
            <span>{p.sentido === "debes" ? t.grp.leDebes(who(p.nombre)) : t.grp.teDebe(who(p.nombre))}</span>
            <MontoCompleto importe={p.importe} divisa={p.divisa} className={p.sentido === "debes" ? "amt" : "amt in"} />
          </span>
        ))}
        {mas > 0 ? <span>{tl.yMas(mas)}</span> : null}
      </span>
      {g.personas.length === 0 ? <SaldoDeFila teDeben={g.banda.teDeben} debes={g.banda.debes} dice={{ teDeben: t.grp.rotTeDeben, debes: t.grp.rotDebes }} /> : null}
    </button>
  );
}

/**
 * Lo de todos los grupos: el neto en tu moneda principal en grande y, debajo, «Te deben» y «Debes» con una cifra por divisa y lo
 * pendiente en los archivados. A la derecha, la acción de la pantalla. Sin neto (cuenta solo Grupos o sin tasa), los dos lados.
 */
export function Cabecera({ resumen, accion }: { resumen: GruposLista["resumen"]; accion?: ReactNode }) {
  const { teDeben, debes, pagosPorConfirmar, neto, archivados } = resumen;
  const lado = (rotulo: string, lista: Dinero[], clase: string) => (
    <div>
      <span>{rotulo}</span>
      {lista.map((d) => (
        <MontoCompleto key={d.divisa} importe={d.importe} divisa={d.divisa} tam={neto ? undefined : "media"} className={clase} />
      ))}
    </div>
  );
  const rotuloNeto = neto ? { teDeben: t.grp.netoTeDeben, debes: t.grp.netoDebes, aMano: t.grp.netoAMano }[neto.sentido](neto.divisa) : null;
  return (
    <div className="gru-cab">
      <div className="gru-cab-t">
        {neto ? (
          <div className="gru-neto" title={t.grp.totalExplica}>
            <span>{rotuloNeto}</span>
            <span>
              {neto.estimado ? <span aria-hidden="true">≈ </span> : null}
              <MontoCompleto importe={neto.importe} divisa={neto.divisa} tam="grande" className={neto.sentido === "teDeben" ? "amt in" : "amt"} />
            </span>
          </div>
        ) : null}
        <div className={`gru-res${neto ? " chica" : ""}`}>
          {teDeben.length > 0 ? lado(t.grp.rotTeDeben, teDeben, "amt in") : null}
          {debes.length > 0 ? lado(t.grp.rotDebes, debes, "amt") : null}
          {teDeben.length + debes.length === 0 ? <b>{t.grp.todoSaldado}</b> : null}
          {pagosPorConfirmar > 0 ? <small>{t.grp.pagosPorConfirmar(pagosPorConfirmar)}</small> : null}
        </div>
        {archivados && archivados.teDeben.length > 0 ? <small className="gru-arch">{tl.archivadosTeDeben(joinMoney(archivados.teDeben))}</small> : null}
        {archivados && archivados.debes.length > 0 ? <small className="gru-arch">{tl.archivadosDebes(joinMoney(archivados.debes))}</small> : null}
      </div>
      {accion}
    </div>
  );
}

/** «Descargar todos los grupos» (GRU-44): un solo archivo con los que no están archivados, como «Incluir grupos» al exportar en la app. */
function DescargarTodos() {
  const [estado, setEstado] = useState<{ texto: string; error: boolean } | null>(null);
  const [bajando, setBajando] = useState(false);
  const descargar = async () => {
    setBajando(true);
    setEstado(null);
    try {
      const { grupos } = await getJson<GruposParaDescargar>("/api/grupos/exportar");
      const n = grupos.reduce((x, g) => x + g.gastos.length + g.pagos.length, 0);
      if (n > 0) descargarArchivo(`Yala_${tl.compartido}_${todayKey()}.csv`, `\uFEFF${csvDeVarios(grupos)}`, "text/csv;charset=utf-8");
      setEstado({ texto: n > 0 ? tPersonaAcc.descargados(n) : tPersonaAcc.sinMovimientos, error: false });
    } catch {
      setEstado({ texto: tPersonaAcc.descargaFallo, error: true });
    } finally {
      setBajando(false);
    }
  };
  return (
    <div className="gru-bajar">
      <button className="btn-s btn-xs" type="button" disabled={bajando} aria-busy={bajando} onClick={() => void descargar()}>
        <Download aria-hidden={true} focusable={false} />
        {tPersonaAcc.descargarTodos}
      </button>
      {estado ? (
        <p className={estado.error ? "err" : "ok-line"} role={estado.error ? "alert" : "status"}>
          {estado.texto}
        </p>
      ) : null}
    </div>
  );
}

function List({ data, open, onOpen }: { data: ListaGrupos; open: string | null; onOpen: (id: string) => void }) {
  const { grupos } = data;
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
    <div className="gru-lista">
      {activos.length > 0 ? (
        <div className="cd gru-filas">
          {activos.map((g) => (
            <FilaGrupo key={g.id} g={g} abierto={open === g.id} onOpen={() => onOpen(g.id)} />
          ))}
        </div>
      ) : null}
      <EnEspera lista={data.enEspera ?? []} />
      {archivados.length > 0 ? (
        <section className="garch" aria-label={tg.verArchivados(archivados.length)}>
          <button className="btn-s btn-xs garch-b" type="button" aria-expanded={verArchivados} aria-controls="grupos-archivados" onClick={() => setVerArchivados((v) => !v)}>
            <ChevronDown aria-hidden={true} focusable={false} className={verArchivados ? "gira" : undefined} />
            {verArchivados ? tg.ocultarArchivados : tg.verArchivados(archivados.length)}
          </button>
          <div className="cd gru-filas" id="grupos-archivados" hidden={!verArchivados}>
            {archivados.map((g) => (
              <FilaGrupo key={g.id} g={g} abierto={open === g.id} onOpen={() => onOpen(g.id)} />
            ))}
          </div>
        </section>
      ) : null}
      {data.puedeEscribir ? <BotonTengoEnlace /> : null}
      {activos.length > 0 ? <DescargarTodos /> : null}
      {data.incompleto ? <p className="note-y">{t.grp.incompleto}</p> : null}
      <p className="gru-nota">{data.puedeEscribir ? t.grp.notaEscribe : t.grp.nota}</p>
    </div>
  );
}

// ─── Escribir (opción A) ───────────────────────────────────────────────────────────────────────────────────────

type Miembro = GrupoDetalle["miembros"][number];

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

export function errorText(err: unknown): string {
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

/** Con lo que abre un gasto de grupo que viene de un pendiente de la Bandeja. */
export interface GastoInicial {
  importe: string;
  /** La del pendiente; `null`: no se sabe. */
  divisa: string | null;
  descripcion: string;
  fecha: string;
  /** Las claves de quienes van marcados; sin esto, todos. */
  participan?: readonly string[];
  /** Lo que hay que revisar antes de guardar, junto a quiénes participan. */
  aviso?: string;
}

export function ExpenseSheet({ data, grupos = [], onGrupo, inicial, preparar, onClose, onDone }: {
  data: GrupoDetalle;
  /** Los grupos donde puede ir el gasto. Con más de uno se elige arriba, y `onGrupo` se lleva lo escrito. */
  grupos?: readonly { id: string; nombre: string }[];
  onGrupo?: (id: string, escrito: GastoInicial) => void;
  inicial?: GastoInicial;
  /** Lo que se comprueba antes de crear el gasto: da el id que llevará, o por qué no se puede. */
  preparar?: () => Promise<{ gasto: string } | { error: string }>;
  onClose: () => void;
  /** `id`: el del gasto creado. */
  onDone: (msg: string, id: string) => void | Promise<void>;
}) {
  const id = useOnceId();
  const me = data.miembros.find((m) => m.esTu);
  const divisas = monedasPara(data.divisas);
  // Una divisa que la app no conoce: el monto se escribe a mano.
  const cabe = !inicial?.divisa || divisas.includes(inicial.divisa);
  const [importe, setImporte] = useState(cabe ? (inicial?.importe ?? "") : "");
  const [divisa, setDivisa] = useState((cabe && inicial?.divisa) || data.divisa || data.divisas[0] || "PEN");
  const [descripcion, setDescripcion] = useState(inicial?.descripcion ?? "");
  const [pagadoPor, setPagadoPor] = useState(me?.clave ?? data.miembros[0]?.clave ?? "");
  const [fecha, setFecha] = useState(inicial?.fecha ?? todayKey());
  const personas = data.miembros.map((m) => ({ clave: m.clave, etiqueta: m.esTu ? t.grp.tu : who(m.nombre), esTu: m.esTu }));
  const par = pareja(personas);
  const [reparto, setReparto] = useState(() => repartoNuevo(data.repartoPorDefecto, enOrden(personas.map((p) => p.clave).filter((k) => inicial?.participan?.includes(k) ?? true), data.ordenReparto)));
  // En un grupo de dos se empieza por las opciones rápidas, salvo que el grupo reparta de otra forma.
  const [completo, setCompleto] = useState(!par || reparto.modo !== "equal" || (inicial?.participan?.length ?? 2) < 2);
  const [categoria, setCategoria] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const amountRef = useRef<HTMLInputElement>(null);
  useEffect(() => amountRef.current?.focus(), []);
  const n = importeValido(importe);
  const repartirAsi = (r: typeof reparto) => {
    setReparto(r);
    setError(null);
  };
  const partes = partesDelReparto(reparto, n, data.ordenReparto);
  const viva = useHojaViva();

  const send = async () => {
    if (n === null) return setError(t.grp.errores.importe!);
    if (!descripcion.trim()) return setError(t.grp.errores.descripcion!);
    if (!partes) return setError(errorDelReparto(reparto));
    setSending(true);
    setError(null);
    const listo = preparar ? await preparar() : { gasto: id };
    if ("error" in listo) {
      setError(listo.error);
      return setSending(false);
    }
    const cuerpo = { grupo: data.id, id: listo.gasto, descripcion: descripcion.trim(), importe: n, divisa, pagadoPor, fecha: instantFor(fecha), ...(categoria ? { categoria } : {}), ...cuerpoDelReparto(reparto, partes) };
    await enviarDesdeHoja({
      viva,
      titulo: t.grp.nuevoGasto,
      detalle: `${cuerpo.descripcion} · ${moneyCompleto(n, divisa)}`,
      enviar: async () => {
        await postJson("/api/grupos/gasto", cuerpo);
        await onDone(t.grp.gastoHecho, cuerpo.id);
      },
      alFallar: (err) => setError(errorText(err)),
      textoDe: errorText,
      hecho: t.grp.gastoHecho,
    });
    setSending(false);
  };

  return (
    <Sheet title={t.grp.nuevoGasto} onClose={onClose} onSubmit={() => void send()} inicial={amountRef}>
      {grupos.length > 1 && onGrupo ? (
        <label className="fld">
          <span>{tYalaIa.enQueGrupo}</span>
          <select value={data.id} onChange={(e) => onGrupo(e.target.value, { importe, divisa, descripcion, fecha })}>
            {grupos.map((g) => (
              <option key={g.id} value={g.id}>
                {g.nombre}
              </option>
            ))}
          </select>
        </label>
      ) : null}
      <AmountField divisa={divisa} divisas={divisas} setDivisa={setDivisa} value={importe} onChange={setImporte} inputRef={amountRef} />
      <label className="fld">
        <span>{t.app.descripcion}</span>
        <input value={descripcion} onChange={(e) => setDescripcion(e.target.value)} placeholder={t.app.descripcionPh} maxLength={120} required />
      </label>
      <CampoCategoria nombre={categoria} onCambio={setCategoria} deshabilitado={sending} />
      {completo ? (
        <label className="fld">
          <span>{t.grp.pagadoPorCampo}</span>
          <select value={pagadoPor} onChange={(e) => setPagadoPor(e.target.value)}>
            {personas.map((p) => (
              <option key={p.clave} value={p.clave}>
                {p.etiqueta}
              </option>
            ))}
          </select>
        </label>
      ) : null}
      <label className="fld">
        <span>{t.app.fecha}</span>
        <input type="date" value={fecha} max={todayKey()} onChange={(e) => setFecha(e.target.value)} required />
      </label>
      {inicial?.aviso ? (
        <p className="note-y" role="status">
          {inicial.aviso}
        </p>
      ) : null}
      {par && !completo ? (
        <OpcionesRapidas
          {...par}
          reparto={reparto}
          paga={pagadoPor}
          total={n}
          divisa={divisa}
          orden={data.ordenReparto}
          onElegir={(r, paga) => {
            repartirAsi(r);
            setPagadoPor(paga);
          }}
          onMas={() => setCompleto(true)}
        />
      ) : (
        <RepartoGasto personas={personas} orden={data.ordenReparto} reparto={reparto} paga={pagadoPor} total={n} divisa={divisa} onCambio={repartirAsi} onRapidas={par ? () => setCompleto(false) : undefined} />
      )}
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

type Lado = { nombre: string; esTu: boolean };
/** La línea bajo el importe de Saldar: a mano, lo que queda o lo que se paga de más. */
export function comoQuedan(tras: TrasElPago, debe: number, divisa: string, de: Lado, a: Lado): string {
  if (tras.caso === "aMano") return de.esTu ? ts.aMano(a.nombre) : a.esTu ? ts.aMano(de.nombre) : ts.aManoOtros(de.nombre, a.nombre);
  const [resto, debia] = [moneyCompleto(tras.importe, divisa), moneyCompleto(debe, divisa)];
  if (tras.caso === "queda") return de.esTu ? ts.quedaTuyo(resto, a.nombre) : a.esTu ? ts.quedaSuyo(de.nombre, resto) : ts.quedaOtros(de.nombre, resto, a.nombre);
  return de.esTu ? ts.deMasTuyo(debia, a.nombre, resto) : a.esTu ? ts.deMasSuyo(debia, resto, de.nombre) : ts.deMasOtros(de.nombre, a.nombre, debia, resto);
}

type QuienPaga = Pick<Miembro, "clave" | "nombre" | "esTu">;
/** Lo que la hoja de pago necesita de un grupo. */
export type DatosDePago = Pick<GrupoDetalle, "id" | "divisa" | "divisas"> & Partial<Pick<GrupoDetalle, "unaSolaMoneda" | "cambio">> & { miembros: QuienPaga[] };

export interface PagoInicial {
  de: string;
  a: string;
  importe: number;
  divisa: string;
}

/**
 * La deuda en otra divisa, con las tasas de hoy (GRU-25). Solo si el grupo ve las deudas en una moneda: si no, cada divisa se
 * salda por su lado y no se convierte nada (`null`).
 */
export function deudaEn(deuda: Pick<Deuda, "importe" | "divisa">, divisa: string, data: Pick<DatosDePago, "unaSolaMoneda" | "cambio">): number | null {
  if (deuda.divisa === divisa) return deuda.importe;
  const tasa = (d: string) => (d === data.unaSolaMoneda ? 1 : data.cambio?.[d]);
  const [de, a] = [tasa(deuda.divisa), tasa(divisa)];
  return data.unaSolaMoneda && de && a ? Math.round(((deuda.importe * de) / a) * 100) / 100 : null;
}

/**
 * Saldar, como la hoja de la app (`SettlementFormView`, `SettlementSaldar23Logic`): si quien paga le debe a quien recibe en esa
 * divisa, se elige «Todo» o «Una parte», se dice cómo quedan y, si se paga de más, se avisa y el botón pasa a «Saldar igual».
 */
export function SettleSheet({ data, inicial, deudas = [], onClose, onDone }: {
  data: DatosDePago;
  inicial: PagoInicial | null;
  /** Las deudas del grupo, por si se cambia de personas o de divisa. */
  deudas?: readonly Deuda[];
  onClose: () => void;
  onDone: (msg: string) => void;
}) {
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
  const divisas = monedasPara(data.divisas);

  const viva = useHojaViva();
  const n = importeValido(importe);
  const debeEn = (d: string): number | null => {
    if (inicial && inicial.de === de && inicial.a === a) {
      const x = deudaEn(inicial, d, data);
      if (x !== null) return x;
    }
    const suyas = deudas.filter((x) => x.deClave === de && x.aClave === a);
    const suya = suyas.find((x) => x.divisa === d) ?? suyas[0];
    return suya ? deudaEn(suya, d, data) : null;
  };
  const debe = debeEn(divisa);
  /** Con «una sola moneda», al cambiar de divisa se vuelve a proponer la deuda entera, como en la app. */
  const cambiarDivisa = (d: string) => {
    setDivisa(d);
    const entera = data.unaSolaMoneda ? debeEn(d) : null;
    if (entera !== null) setImporte(entera.toFixed(2));
  };
  const tras = debe !== null && n !== null ? trasElPago(debe, n) : null;
  const elegir = (texto: string) => {
    setImporte(texto);
    amountRef.current?.focus();
  };

  const send = async () => {
    if (n === null) return setError(t.grp.errores.importe!);
    if (!de || !a || de === a) return setError(t.grp.errores.personas!);
    setSending(true);
    setError(null);
    const cuerpo = { grupo: data.id, id, de, a, importe: n, divisa, fecha: instantFor(fecha), nota: nota.trim() };
    const hecho = pendiente ? t.grp.pagoPendienteHecho(nameOf(a)) : t.grp.pagoHecho;
    await enviarDesdeHoja({
      viva,
      titulo: t.grp.saldar,
      detalle: `${nameOf(de)} → ${nameOf(a)} · ${moneyCompleto(n, divisa)}`,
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
      <AmountField divisa={divisa} divisas={divisas} setDivisa={cambiarDivisa} value={importe} onChange={setImporte} inputRef={amountRef} />
      {debe !== null ? (
        <>
          <div className="seg" role="group" aria-label={ts.cuantoSePaga}>
            <button type="button" aria-pressed={tras?.caso === "aMano"} onClick={() => elegir(debe.toFixed(2))}>
              {ts.todo(moneyCompleto(debe, divisa))}
            </button>
            <button type="button" aria-pressed={tras?.caso !== "aMano"} onClick={() => elegir("")}>
              {ts.unaParte}
            </button>
          </div>
          <p className={tras?.caso === "deMas" ? "note-y gru-demas" : "note-y"} role="status" hidden={!tras}>
            {tras ? comoQuedan(tras, debe, divisa, { nombre: nameOf(de), esTu: me?.clave === de }, { nombre: nameOf(a), esTu: me?.clave === a }) : null}
          </p>
        </>
      ) : null}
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
        {sending ? t.grp.guardando : tras?.caso === "deMas" ? ts.saldarIgual : t.grp.apuntarPago}
      </button>
    </Sheet>
  );
}

/** El mensaje con el que se comparte una invitación, el de la app, con su enlace. */
export function mensajeDeInvitacion(data: Pick<GrupoDetalle, "nombre" | "miembros">, enlace: string): string {
  const yo = data.miembros.find((m) => m.esTu)?.nombre.trim();
  const grupo = data.nombre || t.grp.sinNombre;
  return `${yo ? tAdmin.mensajeInvita(yo, grupo) : tAdmin.mensajeInvitaSinNombre(grupo)}\n${enlace}`;
}

/** Con el grupo entero se comparte el mensaje de la app; con solo su id (una persona nueva), el enlace. */
export function InviteSheet({ data, cuerpo = t.grp.invitarCuerpo, onClose }: { data: Pick<GrupoDetalle, "id"> & Partial<Pick<GrupoDetalle, "nombre" | "miembros">>; cuerpo?: string; onClose: () => void }) {
  const [link, setLink] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [copied, setCopied] = useState<"mensaje" | "enlace" | null>(null);
  const asked = useRef(false);
  useEffect(() => {
    if (asked.current) return;
    asked.current = true;
    postJson<{ enlace: string }>("/api/grupos/invitar", { grupo: data.id }).then((r) => setLink(r.enlace), (err) => setError(errorText(err)));
  }, [data.id]);
  const mensaje = link && data.nombre !== undefined && data.miembros ? mensajeDeInvitacion({ nombre: data.nombre, miembros: data.miembros }, link) : null;
  const copy = async (que: "mensaje" | "enlace", texto: string) => {
    try {
      await navigator.clipboard.writeText(texto);
      setCopied(que);
    } catch {
      setCopied(null);
    }
  };
  // La hoja de compartir es del teléfono; en el resto se copia.
  const comparte = typeof navigator !== "undefined" && typeof navigator.share === "function" && window.matchMedia("(pointer: coarse)").matches;
  const compartir = (texto: string) => {
    // Cerrar la hoja de compartir no es un fallo.
    navigator.share({ text: texto }).catch((e: unknown) => ((e as Error)?.name === "AbortError" ? undefined : void copy("mensaje", texto)));
  };
  return (
    <Sheet title={t.grp.invitarTitulo} onClose={onClose}>
      <p className="empty">{cuerpo}</p>
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : link ? (
        <>
          {mensaje ? <p className="gad-mensaje">{mensaje}</p> : <input className="link-in" readOnly value={link} aria-label={t.grp.invitarTitulo} onFocus={(e) => e.currentTarget.select()} />}
          <p className="note-y">{tAdmin.invitarComo}</p>
          {comparte ? (
            <button className="btn-p" type="button" onClick={() => compartir(mensaje ?? link)}>
              <Share aria-hidden={true} focusable={false} />
              {tAdmin.compartir}
            </button>
          ) : null}
          {mensaje ? (
            <button className={comparte ? "btn-s" : "btn-p"} type="button" onClick={() => void copy("mensaje", mensaje)}>
              {copied === "mensaje" ? t.grp.copiado : tAdmin.copiarMensaje}
            </button>
          ) : null}
          <button className={comparte || mensaje ? "btn-s" : "btn-p"} type="button" onClick={() => void copy("enlace", link)}>
            {copied === "enlace" ? t.grp.copiado : tAdmin.copiarEnlace}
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
/** Las de un grupo, en el orden de la app: los pagos confirmados van entre los gastos de su día, sin pestaña propia. */
export const TABS_GRUPO = ["gastos", "saldos", "estadisticas"] as const;
export type TabGrupo = (typeof TABS_GRUPO)[number];
/** Las de una persona: sus pagos conservan pestaña. */
export const TABS_PERSONA = [...TABS, "estadisticas"] as const;
export type TabPersona = (typeof TABS_PERSONA)[number];
/** Donde se abre un grupo, como en la app. */
export const TAB_DE_ENTRADA: TabGrupo = "gastos";
const NOMBRE_TAB: Record<Tab | TabGrupo, string> = { saldos: t.grp.saldos, gastos: t.grp.gastos, pagos: t.grp.pagos, estadisticas: tGrupoEst.pestana };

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

/** El marco de lo abierto: «‹ Grupos» en angosto, su tarjeta, la carga y los fallos. Sin `children`, aún no hay datos. */
export function Abierto({ titulo, volver, noExiste, error, load, onBack, hojas, children }: {
  titulo: string;
  volver: string;
  noExiste: string;
  error: Fallo;
  load: () => void;
  onBack?: () => void;
  /** Las hojas que se abren desde aquí, fuera de la tarjeta. */
  hojas?: ReactNode;
  children?: ReactNode;
}) {
  const caja = useRef<HTMLDivElement>(null);
  // En el celular lo abierto ocupa el sitio de la lista: el foco pasa a él, o se quedaría en un botón que ya no está.
  useEffect(() => {
    if (onBack) caja.current?.focus({ preventScroll: true });
    // Solo al abrirlo.
  }, []);
  return (
    <>
      <div className="gru-abierto" ref={caja} tabIndex={-1} role="group" aria-label={titulo} aria-busy={!children && !error ? true : undefined}>
        {/* Con la lista al costado no hace falta. */}
        {onBack ? (
          <button className="btn-s btn-xs gru-volver" type="button" onClick={onBack}>
            <ChevronLeft aria-hidden={true} focusable={false} />
            {volver}
          </button>
        ) : null}
        {children ? (
          <>
            {error ? <Desactualizado onRetry={load} /> : null}
            <section className="cd gru-det" aria-label={titulo}>
              {children}
            </section>
          </>
        ) : error ? (
          <Failed message={error === "no_existe" ? noExiste : t.grp.noDisponible} retry={error === "otro" ? load : undefined} />
        ) : (
          <Skeleton />
        )}
      </div>
      {hojas}
    </>
  );
}

/** Las pestañas de lo abierto. */
export function Pestanas<T extends TabPersona | TabGrupo = Tab>({ tab, url, etiqueta, tabs = TABS as readonly (TabPersona | TabGrupo)[] as readonly T[] }: {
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

/** Lo que un gasto te deja: lo que te deben por él o lo que debes. Si ya se saldó, tu parte. */
function ladoDelGasto(g: GrupoDetalle["gastos"][number]): ReactNode {
  const tu = tuParteDe(g);
  if (tu.importe === null) return <small>{t.grp.noParticipas}</small>;
  if (tu.caso !== "leDebes" && tu.importe < 0.005) return <small>{tg.todoTuyo}</small>;
  const [rotulo, importe, clase] = g.saldado ? [tg.tuParte, g.tuParte ?? 0, "amt"] : tu.caso === "leDebes" ? [t.grp.rotDebes, tu.importe, "amt"] : [t.grp.rotTeDeben, tu.importe, "amt in"];
  return (
    <>
      <small>{rotulo}</small>
      <MontoCompleto importe={importe} divisa={g.divisa} className={clase} />
    </>
  );
}

/** El ícono de un gasto sin categoría, según cómo se reparte (`GroupRecordsView.splitTypeBadge`). */
const ICONO_DE_REPARTO: Record<string, string> = { percentage: "percent", exact: "number", shares: "chart.pie.fill" };
export const iconoDeReparto = (tipo: string | null | undefined): string => ICONO_DE_REPARTO[tipo ?? ""] ?? "equal.circle.fill";

/** `donde`: el grupo, cuando la lista junta varios. */
/** `onOpen` (lote 10): la fila abre el gasto, y va bajo la cabecera de su día, así que no repite la fecha. */
export function FilaGasto({ g, donde, onOpen }: { g: GrupoDetalle["gastos"][number]; donde?: string; onOpen?: () => void }) {
  const categorias = useCategorias();
  // Sin categoría, o con una que no es de las tuyas, el ícono dice cómo se reparte, como en la app.
  const suyo = simboloPorNombre(categorias, g.categoria, { primero: "subcategoria", color: "" });
  const sim = g.categoria && suyo.color ? suyo : { color: "var(--acc)", Icono: iconoLucide(iconoDeReparto(g.tipoGuardado)) };
  const quien = g.pagasteTu ? t.grp.pagasteTu : t.grp.pagadoPor(who(g.pagadoPor));
  const contenido = (
    <>
      <span className="circ chico" style={{ background: sim.color }} aria-hidden="true">
        <sim.Icono size={16} strokeWidth={2.4} aria-hidden={true} focusable={false} />
      </span>
      <span className="t">
        <b>{g.descripcion || g.categoria || t.app.gasto}</b>
        <span>
          {quien} <span className="amt-s">{moneyCompleto(g.importe, g.divisa)}</span>
          {[onOpen ? null : shortDate(g.fecha), g.saldoInicial ? t.grp.saldoInicial : null, g.saldado ? t.grp.saldado : null].filter(Boolean).map((x) => ` · ${x}`)}
        </span>
        {donde ? <span>{donde}</span> : null}
      </span>
      <span className="gru-q">
        {ladoDelGasto(g)}
      </span>
    </>
  );
  // Abrirlo enseña su reparto (lote 10).
  return onOpen ? (
    <button className="row gg-fila" type="button" onClick={onOpen}>
      {contenido}
    </button>
  ) : (
    <div className="row">{contenido}</div>
  );
}

/** `entreGastos`: en la pestaña Gastos de un grupo, con su ícono y, si ya se confirmó, bajo la cabecera de su día. */
export function FilaPago({ p, donde, marca, entreGastos }: { p: GrupoDetalle["pagos"][number]; donde?: string; marca?: string; entreGastos?: boolean }) {
  return (
    <div className="row">
      {entreGastos ? (
        <span className="circ chico" style={{ background: "var(--ink2)" }} aria-hidden="true">
          {p.prestamo ? <ArrowLeftRight size={16} strokeWidth={2.4} aria-hidden={true} focusable={false} /> : <Check size={16} strokeWidth={2.4} aria-hidden={true} focusable={false} />}
        </span>
      ) : null}
      <span className="t">
        <b>
          {tuO(p.de, p.deTi)} → {tuO(p.a, p.aTi)}
        </b>
        <span>{[marca, entreGastos && p.confirmado ? null : shortDate(p.fecha), p.nota, p.confirmado ? null : t.grp.porConfirmar].filter(Boolean).join(" · ")}</span>
        {donde ? <span>{donde}</span> : null}
      </span>
      <MontoCompleto importe={p.importe} divisa={p.divisa} className={p.aTi ? "amt in" : "amt"} />
    </div>
  );
}

/** Lo que dice la Gota de los saldos del grupo. Sin deudas, «Cuentas claras». */
function GotaDeSaldos({ deudas }: { deudas: readonly Deuda[] }) {
  const f = fraseDeSaldos(deudas);
  if (f.caso === "claras") return <Vacio de="cuentasClaras" />;
  const de = (d: Dinero) => moneyCompleto(d.importe, d.divisa);
  const [idea, resto] =
    f.caso === "aMano"
      ? [ts.tuAMano, ts.faltanOtros(f.faltan)]
      : f.caso === "leDebes"
        ? [ts.leDebesA(who(f.quien), de(f.total)), ts.conUnPago]
        : f.caso === "teDeben"
          ? [f.quienes.length === 2 ? ts.dosTeDeben(who(f.quienes[0]!), who(f.quienes[1]!), de(f.total)) : ts.unoTeDebe(who(f.quienes[0]!), de(f.total)), ts.faltan(f.faltan)]
          : [[f.debes.length > 0 ? t.grp.debes(joinMoney(f.debes)) : null, f.teDeben.length > 0 ? t.grp.teDeben(joinMoney(f.teDeben)) : null].filter(Boolean).join(" · "), ts.faltan(f.faltan)];
  return (
    <GotaDice sitio="grupos" estado="cuentaSinTomarPartido">
      <b className="amt-s">{idea}</b> {resto}
    </GotaDice>
  );
}

function FilaDeuda({ d, onRecordar, onSaldar }: { d: Deuda; onRecordar?: () => void; onSaldar?: () => void }) {
  const mia = d.deTi || d.aTi;
  const nombre = mia ? who(d.aTi ? d.de : d.a) : `${who(d.de)} → ${who(d.a)}`;
  return (
    <div className="gru-deuda">
      <Avatar nombre={who(d.aTi || !mia ? d.de : d.a)} tono={tonoDe(d.aTi || !mia ? d.deClave : d.aClave)} />
      <span className="fila-t">
        <b>{nombre}</b>
        {mia ? <span>{d.aTi ? ts.teDebe : ts.leDebes}</span> : null}
      </span>
      <MontoCompleto importe={d.importe} divisa={d.divisa} className={d.aTi ? "amt in" : "amt"} />
      {onRecordar || onSaldar ? (
        <span className="gru-deuda-b">
          {onRecordar ? (
            <button className="btn-s" type="button" aria-label={`${ts.recordar}: ${nombre}`} onClick={onRecordar}>
              {ts.recordar}
            </button>
          ) : null}
          {onSaldar ? (
            <button className={d.deTi ? "btn-p" : "btn-s"} type="button" aria-label={`${t.grp.saldar}: ${nombre}`} onClick={onSaldar}>
              {t.grp.saldar}
            </button>
          ) : null}
        </span>
      ) : null}
    </div>
  );
}

const claveDeDeuda = (d: Deuda) => [d.deClave, d.aClave, d.divisa, d.importe.toFixed(2)].join("|");

/**
 * «Marcar todo como pagado»: un pago por cada deuda que tienen contigo, uno detrás de otro y con la escritura de «Saldar».
 * Pregunta antes. Si uno falla, los de antes quedan apuntados y se vuelve a pedir el grupo; el que falló guarda su id, así
 * que repetirlo no lo duplica. El fallo lo enseña el grupo: con una sola deuda pendiente este botón ya no está.
 */
function MarcarTodo({ grupo, deudas, onHecho, onFallo }: { grupo: string; deudas: readonly Deuda[]; onHecho: () => void; onFallo: (texto: string, hechos: number) => void }) {
  const [pregunta, setPregunta] = useState(false);
  const [sending, setSending] = useState(false);
  const ids = useRef(new Map<string, string>());
  // El id de una deuda que ya no está no vuelve a usarse: otra igual, más adelante, es otro pago.
  useEffect(() => {
    const vivas = new Set(deudas.map(claveDeDeuda));
    for (const k of ids.current.keys()) if (!vivas.has(k)) ids.current.delete(k);
  }, [deudas]);

  const marcar = async () => {
    setSending(true);
    let hechos = 0;
    try {
      for (const d of deudas) {
        const k = claveDeDeuda(d);
        const id = ids.current.get(k) ?? crypto.randomUUID();
        ids.current.set(k, id);
        await postJson("/api/grupos/pago", { grupo, id, de: d.deClave, a: d.aClave, importe: Number(d.importe.toFixed(2)), divisa: d.divisa, fecha: instantFor(todayKey()), nota: "" });
        ids.current.delete(k);
        hechos += 1;
      }
      setPregunta(false);
      onHecho();
    } catch (err) {
      setPregunta(false);
      onFallo(errorText(err), hechos);
    } finally {
      setSending(false);
    }
  };

  return (
    <div className="gru-todo">
      {pregunta ? (
        <Confirmar
          pregunta={ts.marcarTodoPregunta}
          detalle={ts.marcarTodoDetalle(deudas.length, joinMoney(totales(deudas)))}
          accion={ts.marcarTodo}
          ocupado={sending}
          onCancel={() => setPregunta(false)}
          onConfirm={() => void marcar()}
        />
      ) : (
        <button className="btn-s" type="button" onClick={() => setPregunta(true)}>
          {ts.marcarTodo}
        </button>
      )}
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
  const [fallo, setFallo] = useState<string | null>(null);
  /** Con «Menos pagos», ver lo que se debe cada par en vez de las deudas juntas. */
  const [enPares, setEnPares] = useState(false);
  const marco = { titulo: data?.nombre || tarjeta?.nombre || tl.compartido, volver: tl.compartido, noExiste: t.grp.noExiste, error, load, onBack };
  if (!data) return <Abierto {...marco} />;
  const name = tuO;
  const cerrar = () => nav().cerrar();
  /** La hoja va sobre la dirección de ESTE grupo: en escritorio el primero se ve sin estar en ella. */
  const abrir = (capa: { tipo: "gasto" | "invitar" | "resumenGrupo" | "ajustes" | "presupuesto" | "emparejar" } | { tipo: "boleta"; con?: "ia" } | { tipo: "saldoInicial"; id?: string; debe?: string } | { tipo: "pago"; de?: string; a?: string; divisa?: string }) => {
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
  const deuda = pago?.de ? data.deudas.find((d) => d.deClave === pago.de && d.aClave === pago.a && d.divisa === pago.divisa && saldable(d, data.miembros)) : undefined;
  /** Se guardó lo de esa hoja. Tarda: si la persona ya la cerró, se queda donde está. */
  const done = (capa: Capa | undefined) => (msg: string) => {
    nav().cerrarSuya(capa);
    setFallo(null);
    setHecho(msg);
    load();
    onSaved();
  };
  /** Algo de la gestión cambió el grupo sin cerrar una hoja (miembros, enlaces, un pago borrado). */
  const refrescar = () => {
    load();
    onSaved();
  };
  const cambio = (msg: string) => {
    setFallo(null);
    setHecho(msg);
    refrescar();
  };
  const falloAlMarcar = (texto: string, hechos: number) => {
    setHecho(null);
    setFallo(texto);
    if (hechos > 0) refrescar();
  };
  const ir: IrASaldar = {
    saldar: (d) => abrir({ tipo: "pago", de: d.deClave, a: d.aClave, divisa: d.divisa }),
    saldos: () => nav().ir(url("saldos"), { reemplazar: true }),
  };
  const presupuesto = capaDe(paso, "presupuesto");
  const saldoCapa = capaDe(paso, "saldoInicial");
  const saldoAbierto = typeof saldoCapa?.id === "string" ? saldosIniciales(data).find((s) => s.id === saldoCapa.id) : undefined;
  const emparejar = capaDe(paso, "emparejar");
  const gestionaPresupuesto = !!data.puedeGestionar && !!data.soyAdmin && !data.archivado;
  const saldoDePersona = (clave: string) => abrir({ tipo: "saldoInicial", ...saldoDeMiembro(saldosIniciales(data), clave) });
  const difieren = difierenLosPares(data);
  const pares = difieren && enPares;
  const deudas = pares ? data.deudasPares! : data.deudas;
  const { debo, meDeben, otros } = repartirDeudas(deudas);
  /** Copia un recordatorio para quien te debe. Si el navegador no deja copiar, lo enseña para copiarlo a mano. */
  const recordar = async (d: Deuda) => {
    const mensaje = ts.mensaje(who(d.de), moneyCompleto(d.importe, d.divisa), data.nombre || t.grp.sinNombre);
    try {
      await navigator.clipboard.writeText(mensaje);
      setHecho(ts.mensajeCopiado(who(d.de)));
    } catch {
      setHecho(mensaje);
    }
  };
  const opts = [data.menosPagos ? t.grp.menosPagos : null, data.unaSolaMoneda ? t.grp.todoEn(data.unaSolaMoneda) : null].filter(Boolean).join(" · ");
  const hojas = (
    <>
      {data.puedeEscribir && gasto ? <ExpenseSheet data={data} onClose={cerrar} onDone={done(gasto)} /> : null}
      {data.puedeEscribir && boleta ? <DividirBoleta key={boleta.clave} destino={{ tipo: "grupo", grupo: data }} conIA={boleta.con === "ia"} onClose={cerrar} onDone={done(boleta)} /> : null}
      {data.puedeEscribir && pago ? (
        <SettleSheet
          data={data}
          inicial={deuda ? { de: deuda.deClave, a: deuda.aClave, importe: deuda.importe, divisa: deuda.divisa } : null}
          deudas={data.deudas}
          onClose={cerrar}
          onDone={done(pago)}
        />
      ) : null}
      {data.puedeEscribir && data.puedeInvitar && capaDe(paso, "invitar") ? <InviteSheet data={data} onClose={cerrar} /> : null}
      {gastoAbierto ? (
        <GastoGrupoHoja
          g={gastoAbierto}
          onClose={cerrar}
          pie={<AccionesDeGasto data={data} g={gastoAbierto} onEditar={() => nav().abrir({ tipo: "editarGasto", id: gastoAbierto.id })} onEditarSaldo={() => nav().abrir({ tipo: "saldoInicial", id: gastoAbierto.id })} onEliminado={done(verGasto)} />}
        />
      ) : null}
      {data.puedeCorregir && gastoEditado && !gastoEditado.saldoInicial ? <EditarGastoHoja data={data} g={gastoEditado} onClose={cerrar} onDone={done(editar)} /> : null}
      {data.puedeGestionar && ajustes ? (
        <AjustesHoja
          data={data}
          ir={ir}
          onPresupuesto={() => nav().abrir({ tipo: "presupuesto" })}
          onClose={cerrar}
          onDone={done(ajustes)}
          onLeft={() => {
            onSaved();
            onLeft();
          }}
        />
      ) : null}
      {gestionaPresupuesto && presupuesto ? <PresupuestoHoja data={data} onClose={cerrar} onDone={done(presupuesto)} /> : null}
      {gestionaSaldos(data) && saldoCapa && (saldoCapa.id === undefined || saldoAbierto) ? (
        <SaldoInicialHoja key={saldoCapa.clave} data={data} saldo={saldoAbierto} debe={typeof saldoCapa.debe === "string" ? saldoCapa.debe : undefined} onClose={cerrar} onDone={done(saldoCapa)} onViejo={load} />
      ) : null}
      {gestionaSaldos(data) && emparejar ? <EmparejarHoja data={data} onClose={cerrar} onDone={done(emparejar)} onPuestos={refrescar} /> : null}
      {capaDe(paso, "resumenGrupo") && !data.resumen.vacio ? <ResumenHoja nombre={data.nombre || t.grp.sinNombre} color={tarjeta?.color ?? null} resumen={data.resumen} onClose={cerrar} /> : null}
    </>
  );
  return (
    <Abierto {...marco} hojas={hojas}>
      <header className="gru-h">
        <GrupoIcono icono={data.icono ?? tarjeta?.icono ?? null} color={data.color ?? tarjeta?.color ?? null} />
        <div className="gru-h-t">
          <h2>
            {data.nombre || t.grp.sinNombre}
            {data.archivado ? <span className="lk arch">{t.grp.archivado}</span> : null}
          </h2>
          <div className="gru-gente">
            <span aria-hidden="true">
              {data.miembros.slice(0, 5).map((m) => (
                <Avatar key={m.clave} nombre={who(m.nombre)} tono={tonoDe(m.clave)} chico />
              ))}
            </span>
            <small>{data.miembros.map((m) => tuO(m.nombre, m.esTu)).join(", ")}</small>
          </div>
          {opts ? <small className="gru-opts">{opts}</small> : null}
        </div>
        {data.puedeEscribir ? (
          <button className="btn-s" type="button" data-atajo="gasto-grupo" aria-keyshortcuts="G" title={`${t.grp.nuevoGasto} (G)`} onClick={() => abrir({ tipo: "gasto" })}>
            <Plus aria-hidden={true} focusable={false} />
            {t.grp.nuevoGasto}
          </button>
        ) : null}
      </header>
      {data.puedeEscribir || data.puedeGestionar ? (
        <div className="gru-acc">
          {data.puedeEscribir ? (
            <>
              <button className="btn-s btn-xs" type="button" onClick={() => abrir({ tipo: "boleta", con: "ia" })}>
                <Sparkles aria-hidden={true} focusable={false} />
                {tAyuda.apuntar}
              </button>
              <button className="btn-s btn-xs" type="button" onClick={() => abrir({ tipo: "pago" })}>
                <ArrowLeftRight aria-hidden={true} focusable={false} />
                {t.grp.saldar}
              </button>
              <button className="btn-s btn-xs" type="button" onClick={() => abrir({ tipo: "boleta" })}>
                <ReceiptText aria-hidden={true} focusable={false} />
                {tBoleta.titulo}
              </button>
              {data.puedeInvitar ? (
                <button className="btn-s btn-xs" type="button" onClick={() => abrir({ tipo: "invitar" })}>
                  <UserPlus aria-hidden={true} focusable={false} />
                  {t.grp.invitar}
                </button>
              ) : null}
            </>
          ) : null}
          {data.puedeGestionar ? <BotonAjustes onClick={() => abrir({ tipo: "ajustes" })} /> : null}
        </div>
      ) : null}
      {hecho ? (
        <p className="ok-line" role="status">
          {hecho}
        </p>
      ) : null}
      {fallo ? (
        <p className="err" role="alert">
          {fallo}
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
              <b>{p.aTi ? tg.diceQueTePago(who(p.de), moneyCompleto(p.importe, p.divisa)) : tg.faltaQue(tuO(p.a, p.aTi))}</b>
              <span>{p.aTi ? tg.confirmalo : [tuO(p.de, p.deTi), "→", tuO(p.a, p.aTi), moneyCompleto(p.importe, p.divisa)].join(" ")}</span>
            </p>
          ))}
        </div>
      ) : null}

      <FaltanSaldos data={data} onEmparejar={() => abrir({ tipo: "emparejar" })} />

      <Pestanas tab={tab} url={url} etiqueta={data.nombre} tabs={TABS_GRUPO} />

      {tab === "saldos" ? (
        <>
          <section aria-label={t.grp.quienDebe}>
            <GotaDeSaldos deudas={deudas} />
            {deudas.length > 0 ? <h2 className="gru-quedar">{t.grp.quienDebe}</h2> : null}
            {difieren ? (
              <div className="gad-pares">
                <p className="gru-nota">{pares ? tAdmin.notaPares : tAdmin.notaJuntas}</p>
                <button className="btn-s btn-xs" type="button" aria-pressed={pares} onClick={() => setEnPares(!enPares)}>
                  {pares ? tAdmin.verJuntas : tAdmin.verPares}
                </button>
              </div>
            ) : null}
            {deudas.length > 0 ? (
              <div className="gru-deudas">
                {[...debo, ...meDeben, ...otros].map((d) => (
                  <FilaDeuda
                    key={claveDeDeuda(d)}
                    d={d}
                    onRecordar={d.aTi && !pares ? () => void recordar(d) : undefined}
                    onSaldar={!pares && data.puedeEscribir && saldable(d, data.miembros) ? () => abrir({ tipo: "pago", de: d.deClave, a: d.aClave, divisa: d.divisa }) : undefined}
                  />
                ))}
              </div>
            ) : null}
            {!pares && data.puedeEscribir && debo.length === 0 && meDeben.length > 1 && meDeben.every((d) => saldable(d, data.miembros)) ? <MarcarTodo grupo={data.id} deudas={meDeben} onHecho={() => cambio(ts.todoPagado)} onFallo={falloAlMarcar} /> : null}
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
                      {t.grp.pago} {moneyCompleto(s.pago, s.divisa)} · {t.grp.leToca} {moneyCompleto(s.leToca, s.divisa)}
                    </span>
                  </span>
                  <span className={`amt${s.neto > 0.005 ? " in" : ""}`}>{moneyCompleto(s.neto, s.divisa, { sign: true })}</span>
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
                  <span role="cell" className="amt">{moneyCompleto(s.pago, s.divisa)}</span>
                  <span role="cell" className="amt">{moneyCompleto(s.leToca, s.divisa)}</span>
                  <span role="cell" className={`amt${s.neto > 0.005 ? " in" : ""}`}>{moneyCompleto(s.neto, s.divisa, { sign: true })}</span>
                </div>
              ))}
            </div>
          </section>
          <SaldosIniciales data={data} onAbrir={abrirGasto} onNuevo={() => abrir({ tipo: "saldoInicial" })} />
          {data.puedeGestionar ? (
            <MiembrosDelGrupo data={data} ir={ir} onSaldo={saldoDePersona} onChanged={cambio} />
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
          {gestionaPresupuesto ? (
            <div className="gru-bajar">
              <button className="btn-s btn-xs" type="button" aria-haspopup="dialog" onClick={() => abrir({ tipo: "presupuesto" })}>
                {data.presupuesto ? tGestion.editar : tAdmin.fijarPresupuesto}
              </button>
            </div>
          ) : null}
          <GastosDelGrupo
            gastos={data.gastos}
            pagos={data.pagos}
            onOpen={abrirGasto}
            pago={(p) => {
              const fila = <FilaPago p={p} marca={p.prestamo ? tg.prestamo : tg.pagoDeDeuda} entreGastos />;
              return data.puedeCorregir ? (
                <BorrarPago key={p.id} grupo={data.id} id={p.id} onEliminado={cambio}>
                  {fila}
                </BorrarPago>
              ) : (
                <Fragment key={p.id}>{fila}</Fragment>
              );
            }}
          />
        </>
      ) : null}

      {tab === "estadisticas" ? <EstadisticasDelGrupo data={data} onResumen={() => abrir({ tipo: "resumenGrupo" })} /> : null}

      {data.incompleto ? <p className="note-y">{t.grp.grupoIncompleto}</p> : null}
      {/* Con escritura, la nota va una vez, en la lista. */}
      {data.puedeEscribir ? null : <p className="gru-nota">{t.grp.nota}</p>}
    </Abierto>
  );
}

/**
 * La pestaña Gastos: buscar dentro del grupo, los pagos por confirmar y, por día, los gastos con los pagos confirmados de ese día, como
 * la app (`GroupFeedItem`). Lo buscado no va en la dirección.
 */
function GastosDelGrupo({ gastos, pagos, onOpen, pago }: { gastos: GrupoDetalle["gastos"]; pagos: GrupoDetalle["pagos"]; onOpen: (id: string) => void; /** La fila de un pago, con su forma de borrarlo. */ pago: (p: GrupoDetalle["pagos"][number]) => ReactNode }) {
  const [q, setQ] = useState("");
  const [vistos, porConfirmar] = useMemo(() => {
    const casan = buscarPagos(pagos, q, (p) => (p.prestamo ? tg.prestamo : tg.pagoDeDeuda));
    return [movimientosDe(buscarGastos(gastos, q), casan), casan.filter((p) => !p.confirmado)] as const;
  }, [gastos, pagos, q]);
  if (gastos.length + pagos.length === 0) {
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
      {porConfirmar.length > 0 ? <section className="cd">{porConfirmar.map(pago)}</section> : null}
      {vistos.length > 0 || porConfirmar.length === 0 ? (
        <section className="cd gg-lista" aria-live="polite">
          {vistos.length === 0 ? <p className="empty">{tg.sinResultados}</p> : null}
          {porDia(vistos).map((d) => (
            <div className="gg-dia" key={d.dia ?? "sin-dia"}>
              {d.dia ? <h3 className="day">{dayLabel(d.dia)}</h3> : null}
              {d.gastos.map((m) => (m.tipo === "gasto" ? <FilaGasto key={m.gasto.id} g={m.gasto} onOpen={() => onOpen(m.gasto.id)} /> : pago(m.pago)))}
            </div>
          ))}
        </section>
      ) : null}
    </>
  );
}

/** ¿La ventana es ancha (desde 1121 px, como el detalle de Registros)? Se recalcula al redimensionar. */
function useAncho(): boolean {
  const query = "(min-width: 1121px)";
  const [ancho, setAncho] = useState(() => typeof window !== "undefined" && window.matchMedia(query).matches);
  useEffect(() => {
    const mq = window.matchMedia(query);
    const on = () => setAncho(mq.matches);
    mq.addEventListener("change", on);
    return () => mq.removeEventListener("change", on);
  }, []);
  return ancho;
}

/** Encima de la lista y del detalle. En angosto, lo abierto ocupa la pantalla y esto se va con la lista. */
export function EncabezadoDeLista({ dir, viejo, cabecera }: { dir: Direccion; viejo: (() => void) | null; cabecera: ReactNode }) {
  const ancho = useAncho();
  if (!ancho && dir.id !== null) return null;
  return (
    <>
      {viejo ? <Desactualizado onRetry={viejo} /> : null}
      {cabecera}
    </>
  );
}

/**
 * Una lista y lo que se abre de ella: al lado desde 1121 px y en su sitio por debajo. Las tarjetas llevan `data-grupo` con su id.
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
    <div className="gru-par">
      {laLista}
      {detalle(abierto)}
    </div>
  );
}

export function Grupos({ dir, home, refresco, lista }: { dir: Direccion; home: Sec; refresco: number; lista: Pedido<ListaGrupos> }) {
  const { data, error, load } = lista;
  const paso = usePaso();
  const nuevo = capaDe(paso, "nuevoGrupo");
  const unirse = capaDe(paso, "unirse");
  const url = (id?: string, pestana?: TabGrupo) => escribirDireccion({ sec: "grupos", id, q: { pestana: pestana === TAB_DE_ENTRADA ? undefined : pestana } }, home);
  // Un enlace viejo a «Pagos» abre Gastos, que es donde están ahora.
  const tab = TABS_GRUPO.find((x) => x === dir.q.pestana) ?? TAB_DE_ENTRADA;
  if (error && !data) return <Failed message={t.grp.noDisponible} retry={load} />;
  if (!data) return <Skeleton />;
  const abrirNuevo = () => nav().abrir({ tipo: "nuevoGrupo" });
  const boton = (clase: string) =>
    data.puedeEscribir ? (
      <button className={clase} type="button" onClick={abrirNuevo}>
        <Plus aria-hidden={true} focusable={false} />
        {tGestion.nuevoGrupo}
      </button>
    ) : undefined;
  return (
    <>
      <EncabezadoDeLista
        dir={dir}
        viejo={error ? load : null}
        cabecera={data.grupos.length > 0 || data.resumen.teDeben.length + data.resumen.debes.length > 0 ? <Cabecera resumen={data.resumen} accion={boton("btn-s")} /> : null}
      />
      {data.grupos.length === 0 ? (
        <div className="cd">
          <Vacio de="grupos" texto={data.puedeEscribir ? undefined : t.grp.sinGruposNota} accion={boton("btn-p")} />
        </div>
      ) : null}
      <ListaYDetalle
        dir={dir}
        ids={data.grupos.map((g) => g.id)}
        url={(id) => url(id)}
        lista={(abierto, abrir) => (
          <List data={data} open={abierto} onOpen={abrir} />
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
      {unirse ? (
        <UnirseHoja
          key={unirse.clave}
          pegar={unirse.pegar === "1"}
          miNombre={data.miNombre ?? null}
          onClose={() => nav().cerrar()}
          onHecho={load}
          onVer={(id) => nav().ir(url(id), { reemplazar: true })}
        />
      ) : null}
      {data.puedeEscribir && nuevo ? (
        <NuevoGrupo
          miNombre={data.miNombre ?? null}
          divisaPrincipal={data.divisaPrincipal}
          onClose={() => nav().cerrar()}
          onCreado={load}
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
  const activando = capaDe(usePaso(), "activar-completo");
  return (
    <section className="cd">
      <h2>{t.app.soloGruposTitulo}</h2>
      <p className="empty">{t.app.soloGruposCuerpo}</p>
      <div className="fm-acciones aj-solo">
        <button className="btn-s" type="button" onClick={onGroups}>
          {t.app.irAGrupos}
        </button>
        <button className="btn-p" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "activar-completo" })}>
          {tCuentaYala.actTitulo}
        </button>
      </div>
      {activando ? <HojaActivar onClose={() => nav().cerrar()} /> : null}
    </section>
  );
}
