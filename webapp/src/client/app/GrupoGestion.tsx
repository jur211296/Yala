/**
 * Gestionar un grupo desde la web (paridad 5/9, YAL-586): crearlo, sus ajustes (nombre, icono, color, moneda, opciones, archivar y
 * salir), tu nombre en él, editar y borrar gastos, borrar pagos, aprobar o quitar miembros y revocar enlaces. Las opciones, el
 * presupuesto, ceder, eliminar, los administradores y los saldos iniciales están en `GrupoAdministrar.tsx` (YAL-934).
 *
 * Como en la app (`GroupFormView`, `GroupSettingsView`, `GroupMembersView`, `GroupExpenseService`): lo destructivo pide
 * confirmación en la misma hoja o fila (molde de «Descartar» de la Bandeja), con el texto de la app. Quién puede qué lo decide
 * el servidor (`webapp/supabase/web7_02_grupos_gestion.sql`); aquí solo se esconde lo que seguro no se puede.
 *
 * Todo va por el Worker (`/api/grupos/...`), que lo pasa al gateway: la página nunca arma un cambio de la base.
 */
import { useEffect, useRef, useState, type ReactNode } from "react";
import { Check, Copy, Settings, Trash2 } from "lucide-react";
import { texts } from "../i18n";
import { tGestion as tx } from "../i18n/areas/grupos";
import { tAjustes as ta } from "../i18n/areas/ajustes";
import { tSaldos as ts } from "../i18n/areas/grupos-saldos";
import { tAdmin } from "../i18n/areas/grupos-administrar";
import { ApiError, diaDe, getJson, postJson, type GrupoDetalle } from "./api";
import { instantFor, moneyCompleto, shortDate, todayKey } from "./format";
import { importeValido } from "./importe";
import { Interruptor, SelectorColor, SelectorIcono, Vista } from "./formulario";
import { aplicarAjustes, FaltanAjustes, type AjustesDeGrupo, type RespuestasDeGrupo } from "./grupos/crear";
import { esModoDeReparto, MODOS_DE_REPARTO } from "../../../../shared-core/src/logic/groupSplitModes";
import { tAyuda } from "../i18n/areas/grupos-ayuda";
import { GRUPOS_DE_ICONOS } from "./simbolos";
import { enviarDesdeHoja, useHojaViva } from "./envioDesdeHoja";
import { Avatar } from "./Avatar";
import { tonoDe } from "./saldosDeGrupo";
import { AmountField, Sheet, useOnceId, who } from "./Grupos";
import {
  AccionesDeSaldo,
  avisoAlQuitar,
  cambiosDeOpciones,
  DejarElGrupo,
  deudaParaSaldar,
  FilaPresupuesto,
  gestionaSaldos,
  MenuDeMiembro,
  opcionesDe,
  OpcionesDelGrupo,
  YaDebia,
  type AccionDeMiembro,
  type Dejar,
  type IrASaldar,
} from "./GrupoAdministrar";
import { apuntarTraido, HojaDeTraer, monedaDelTraido, TraerGrupo } from "./TraerGrupo";
import type { Traido } from "./importarGrupo";
import { CampoCategoria, cuerpoDelReparto, errorDelReparto, mismoReparto, OpcionesRapidas, pareja, participan, partesDelReparto, rapidaDe, RepartoGasto, repartoGuardado } from "./RepartoGasto";
import { tReparto as tr } from "../i18n/areas/grupos-reparto";
import { tYalaIa } from "../i18n/areas/yala-ia";
import "./formulario.css";
import "./grupos-detalle.css";

const t = texts();

/** Los 15 colores de la app (`IconColorPickerSheet.presetColors`). Con «Otro color» se elige uno propio. */
export const COLORES_DE_GRUPO = [
  "#22C55E", "#16A34A", "#F59E0B", "#EAB308", "#0EA5E9", "#3B82F6", "#6366F1", "#8B5CF6",
  "#A855F7", "#D946EF", "#FF0080", "#EC4899", "#EF4444", "#F97316", "#475569",
] as const;

/** Lo que pone la app a un grupo nuevo si nadie elige (`GroupFormView`). */
export const ICONO_NUEVO = "person.2.fill";
export const COLOR_NUEVO = "#8B5CF6";

/** Las monedas de la app (`CurrencyCode`): las tres más usadas primero, el resto por código. */
export const MONEDAS = [
  "PEN", "USD", "EUR",
  "AED", "ARS", "AUD", "BOB", "BRL", "CAD", "CHF", "CLP", "CNY", "COP", "CRC", "CZK", "DKK", "DOP", "EGP", "GBP", "GTQ",
  "HKD", "HNL", "HUF", "IDR", "ILS", "INR", "JPY", "KES", "KRW", "KWD", "MAD", "MXN", "MYR", "NGN", "NIO", "NOK", "NZD",
  "PAB", "PHP", "PLN", "PYG", "QAR", "RON", "RUB", "SAR", "SEK", "SGD", "THB", "TRY", "TWD", "UAH", "UYU", "VND",
  "ZAR",
] as const;

/** Las de un gasto o un pago: primero las que usa el grupo y después las demás (GRU-09). */
export function monedasPara(delGrupo: readonly string[]): string[] {
  return [...new Set([...delGrupo, ...MONEDAS])];
}

/** El id de un grupo nuevo con la forma de la app (`SplitGroupZone`: `SplitGroup-` y un UUID en mayúsculas). */
export function idDeGrupoNuevo(uuid: string = crypto.randomUUID()): string {
  return `SplitGroup-${uuid.toUpperCase()}`;
}

/** Por qué el servidor no dejó administrar algo (YAL-934), con las frases de la app. */
const MOTIVOS: Record<string, string> = {
  solo_dueno: tAdmin.soloDueno,
  una_moneda: tAdmin.monedaPideUna,
  deudas: tAdmin.eliminarBloqueado,
  saldo_repetido: tAdmin.saldoRepetido,
  saldo_bloqueado: tAdmin.saldoBloqueado,
  ultimo_admin: tAdmin.ultimoAdmin,
  sin_cuenta: tAdmin.sinCuenta,
};

/** El texto de un error de gestión: el motivo o el campo, y si no, el genérico de la app. */
export function textoDeError(err: unknown): string {
  const body = err instanceof ApiError ? err.body : {};
  const e = tx.errores;
  if (body.error === "no_permitido" && typeof body.motivo === "string" && Object.hasOwn(MOTIVOS, body.motivo)) return MOTIVOS[body.motivo]!;
  if (body.error === "no_permitido" && typeof body.motivo === "string" && e[body.motivo]) return e[body.motivo]!;
  if (body.error === "conflicto") return e.conflicto!;
  if (body.error === "no_existe") return e.no_existe!;
  if (body.error === "escritura_apagada") return e.escritura_apagada!;
  if (body.error === "limite") return t.grp.errores.limite ?? e.otro!;
  if (body.error === "entrada" && typeof body.campo === "string") return e[body.campo] ?? t.grp.errores[body.campo] ?? e.otro!;
  return e.otro!;
}

/**
 * Una pregunta antes de algo que no se deshace: el texto, «Cancelar» y la acción en rojo. `otra`: la salida mejor («Saldar
 * primero»), que va destacada y se lleva el foco. `inocua`: la acción no borra ni cambia nada.
 */
export function Confirmar({ pregunta, detalle, accion, otra, inocua, children, ocupado, onCancel, onConfirm }: {
  pregunta: string;
  detalle?: string;
  accion: string;
  otra?: { texto: string; onClick: () => void };
  inocua?: boolean;
  /** Algo que elegir antes de confirmar. */
  children?: ReactNode;
  ocupado?: boolean;
  onCancel: () => void;
  onConfirm: () => void;
}) {
  const boton = useRef<HTMLButtonElement>(null);
  useEffect(() => boton.current?.focus(), []);
  return (
    <div className="gm-conf" role="alertdialog" aria-label={pregunta}>
      <p className="gm-conf-q">
        <b>{pregunta}</b>
        {detalle ? <span>{detalle}</span> : null}
      </p>
      {children}
      <div className="gm-conf-b">
        <button className="btn-s" type="button" onClick={onCancel} disabled={ocupado}>
          {t.app.cancelar}
        </button>
        <button ref={otra ? undefined : boton} className={inocua ? "btn-s" : "btn-s danger"} type="button" onClick={onConfirm} disabled={ocupado}>
          {accion}
        </button>
        {otra ? (
          <button ref={boton} className="btn-p" type="button" onClick={otra.onClick} disabled={ocupado}>
            {otra.texto}
          </button>
        ) : null}
      </div>
    </div>
  );
}

function Fallo({ texto }: { texto: string | null }) {
  return texto ? (
    <p className="err" role="alert">
      {texto}
    </p>
  ) : null;
}

/** Los íconos de la app por temas, con sus títulos: los mismos que al elegir el de una categoría. */
const ICONOS = GRUPOS_DE_ICONOS.map((g) => ({ titulo: ta.edicion.gruposDeIconos[g.grupo], iconos: g.iconos }));

interface DeIconoYColor {
  icono: string;
  color: string;
  setIcono: (v: string) => void;
  setColor: (v: string) => void;
}

export function SelectoresDeIconoYColor({ icono, color, setIcono, setColor }: DeIconoYColor) {
  return (
    <>
      <SelectorIcono etiqueta={tx.icono} valor={icono} grupos={ICONOS} color={color} onChange={setIcono} />
      <SelectorColor etiqueta={tx.color} valor={color} colores={COLORES_DE_GRUPO} onChange={setColor} />
    </>
  );
}

/** Icono y color, como la hoja de la app: una vista previa y debajo los dos selectores. */
function IconoYColor(p: DeIconoYColor) {
  return (
    <div className="gm-ic">
      <Vista icono={p.icono} color={p.color} tam={56} />
      <SelectoresDeIconoYColor {...p} />
    </div>
  );
}

function SelectorDeMoneda({ valor, onChange, extra, clase = "fld" }: { valor: string; onChange: (v: string) => void; extra?: string | null; clase?: string }) {
  const lista = extra && !MONEDAS.includes(extra as (typeof MONEDAS)[number]) ? [extra, ...MONEDAS] : [...MONEDAS];
  return (
    <label className={clase}>
      <span>{tx.divisa}</span>
      <select value={valor} onChange={(e) => onChange(e.target.value)}>
        {lista.map((c) => (
          <option key={c} value={c}>
            {c}
          </option>
        ))}
      </select>
    </label>
  );
}

// ─── Nuevo grupo ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Cómo dividen, si se juntan las deudas y si todo se ve en una moneda: lo que el formulario trae del asistente. */
function AjustesRespondidos({ valor, onChange }: { valor: AjustesDeGrupo; onChange: (v: AjustesDeGrupo) => void }) {
  return (
    <>
      <label className="fld">
        <span>{tAyuda.resumen.reparto}</span>
        <select value={valor.reparto} onChange={(e) => esModoDeReparto(e.target.value) && onChange({ ...valor, reparto: e.target.value })}>
          {MODOS_DE_REPARTO.map((m) => (
            <option key={m} value={m}>
              {tr[m]}
            </option>
          ))}
        </select>
      </label>
      <div className="fm-campos">
        <Interruptor etiqueta={tAyuda.menosPagos} nota={tAyuda.deudas.siNota} valor={valor.menosPagos} onChange={(menosPagos) => onChange({ ...valor, menosPagos })} />
        <Interruptor etiqueta={tAyuda.moneda.una} nota={tAyuda.moneda.unaNota} valor={valor.unaSolaMoneda} onChange={(unaSolaMoneda) => onChange({ ...valor, unaSolaMoneda })} />
      </div>
    </>
  );
}

export function NuevoGrupoHoja({ miNombre, inicial = "", respuestas, divisaPrincipal, onClose, onCreado, onDone }: {
  miNombre: string | null;
  /** El nombre que llega escrito. */
  inicial?: string;
  /** Lo respondido en el asistente antes de «Usar formulario». Sin esto, el grupo nace con los ajustes de siempre. */
  respuestas?: RespuestasDeGrupo;
  /** La moneda principal de la persona, que es la que se propone. */
  divisaPrincipal?: string | null;
  onClose: () => void;
  /** El grupo ya existe, aunque falten sus ajustes. */
  onCreado?: () => void;
  onDone: (id: string, msg: string) => void;
}) {
  const [id] = useState(() => idDeGrupoNuevo());
  const [nombre, setNombre] = useState(respuestas?.nombre ?? inicial);
  const [yo, setYo] = useState(respuestas?.yo ?? miNombre ?? "");
  const [divisa, setDivisa] = useState(respuestas?.divisa || divisaPrincipal || "PEN");
  const [icono, setIcono] = useState<string>(respuestas?.icono ?? ICONO_NUEVO);
  const [color, setColor] = useState<string>(respuestas?.color ?? COLOR_NUEVO);
  const [ajustes, setAjustes] = useState<AjustesDeGrupo | null>(respuestas ? { reparto: respuestas.reparto, menosPagos: respuestas.menosPagos, unaSolaMoneda: respuestas.unaSolaMoneda } : null);
  /** El id del grupo que se creó sin sus ajustes: cerrar lleva a él. */
  const [aMedias, setAMedias] = useState<string | null>(null);
  /** Lo que se trae de Splitwise o Tricount (GRU-19): se apunta al crear el grupo. */
  const [traido, setTraido] = useState<Traido | null>(respuestas?.traido ?? null);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const primero = useRef<HTMLInputElement>(null);
  const viva = useHojaViva();
  const traer = (nuevo: Traido) => {
    setTraido(nuevo);
    if (!nombre.trim() && nuevo.grupo.nombre) setNombre(nuevo.grupo.nombre);
    const suya = monedaDelTraido(nuevo);
    if (suya) setDivisa(suya);
  };

  const send = async () => {
    if (!nombre.trim()) return setError(tx.errores.nombre!);
    if (!yo.trim()) return setError(tx.errores.miNombre!);
    setSending(true);
    setError(null);
    const cuerpo = { id, nombre: nombre.trim(), miNombre: yo.trim(), divisa, icono, color };
    await enviarDesdeHoja({
      viva,
      titulo: tx.nuevoGrupo,
      detalle: cuerpo.nombre,
      enviar: async () => {
        const r = await postJson<{ grupo: string }>("/api/grupos/nuevo", cuerpo);
        if (traido) apuntarTraido(r.grupo || id, traido);
        onCreado?.();
        if (ajustes) await aplicarAjustes(r.grupo || id, ajustes);
        onDone(r.grupo || id, tx.grupoCreado);
      },
      alFallar: (err) => (err instanceof FaltanAjustes ? setAMedias(err.grupo) : setError(textoDeError(err))),
      textoDe: (err) => (err instanceof FaltanAjustes ? tAyuda.sinAjustes : textoDeError(err)),
      hecho: tx.grupoCreado,
    });
    setSending(false);
  };

  if (aMedias) {
    const verlo = () => onDone(aMedias, tx.grupoCreado);
    return (
      <Sheet title={nombre.trim()} onClose={verlo} onSubmit={() => void send()}>
        <Fallo texto={tAyuda.sinAjustes} />
        <button className="btn-p" type="submit" disabled={sending}>
          {sending ? t.grp.guardando : t.app.reintentar}
        </button>
        <button className="btn-s" type="button" disabled={sending} onClick={verlo}>
          {tYalaIa.verGrupo}
        </button>
      </Sheet>
    );
  }
  return (
    <Sheet title={tx.nuevoGrupo} onClose={onClose} onSubmit={() => void send()} inicial={primero}>
      <IconoYColor icono={icono} color={color} setIcono={setIcono} setColor={setColor} />
      <label className="fld">
        <span>{tx.nombre}</span>
        <input ref={primero} value={nombre} onChange={(e) => setNombre(e.target.value)} placeholder={tx.nombrePh} maxLength={120} required />
      </label>
      <label className="fld">
        <span>{tx.tuNombre}</span>
        <input value={yo} onChange={(e) => setYo(e.target.value)} maxLength={80} required autoComplete="nickname" />
      </label>
      <p className="note-y">{tx.tuNombreNota}</p>
      <TraerGrupo traido={traido} onQuitar={() => setTraido(null)} />
      <SelectorDeMoneda valor={divisa} onChange={setDivisa} extra={divisaPrincipal} />
      {ajustes ? <AjustesRespondidos valor={ajustes} onChange={setAjustes} /> : null}
      <Fallo texto={error} />
      <button className="btn-p" type="submit" disabled={sending}>
        {sending ? t.grp.guardando : tx.crearGrupo}
      </button>
      <HojaDeTraer onTraer={traer} />
    </Sheet>
  );
}

// ─── Ajustes del grupo ───────────────────────────────────────────────────────────────────────────────────────────

/** La moneda del grupo la cambia quien lo creó y solo con «una sola moneda» encendida (GRU-43), también recién encendida sin guardar. */
export function puedeCambiarMoneda(data: Pick<GrupoDetalle, "soyDueno" | "unaSolaMoneda">, encendida: boolean = data.unaSolaMoneda !== null): boolean {
  return !!data.soyDueno && encendida;
}

/**
 * Los ajustes: nombre, icono, color, opciones y presupuesto (un administrador, con el grupo sin archivar), la moneda
 * (`puedeCambiarMoneda`), tu nombre en el grupo, archivar o desarchivar (un administrador), salir, cederlo y eliminarlo.
 * `onLeft`: el grupo ya no es tuyo.
 */
export function AjustesHoja({ data, ir, onPresupuesto, onClose, onDone, onLeft }: {
  data: GrupoDetalle;
  ir: IrASaldar;
  onPresupuesto: () => void;
  onClose: () => void;
  onDone: (msg: string) => void;
  onLeft: (msg: string) => void;
}) {
  const yo = data.miembros.find((m) => m.esTu);
  const admin = !!data.soyAdmin;
  const editaGrupo = admin && !data.archivado;
  const [nombre, setNombre] = useState(data.nombre);
  const [icono, setIcono] = useState(data.icono ?? ICONO_NUEVO);
  const [color, setColor] = useState(data.color ?? COLOR_NUEVO);
  const [divisa, setDivisa] = useState(data.divisa ?? "PEN");
  const [miNombre, setMiNombre] = useState(yo?.nombre ?? "");
  const [opciones, setOpciones] = useState(() => opcionesDe(data));
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const eligeMoneda = puedeCambiarMoneda(data, opciones.unaMoneda);

  const cambios: Record<string, string | boolean> = {};
  if (editaGrupo) {
    if (nombre.trim() !== data.nombre) cambios.nombre = nombre.trim();
    if (icono !== (data.icono ?? ICONO_NUEVO)) cambios.icono = icono;
    if (color.toUpperCase() !== (data.color ?? COLOR_NUEVO).toUpperCase()) cambios.color = color;
    if (eligeMoneda && divisa !== (data.divisa ?? "PEN")) cambios.divisa = divisa;
    Object.assign(cambios, cambiosDeOpciones(data, opciones));
  }
  const cambiaMiNombre = !data.archivado && miNombre.trim() !== (yo?.nombre ?? "");
  const hayCambios = Object.keys(cambios).length > 0 || cambiaMiNombre;

  const viva = useHojaViva();
  const correr = async (f: () => Promise<void>, hecho?: string) => {
    setSending(true);
    setError(null);
    await enviarDesdeHoja({ viva, titulo: tx.ajustes, detalle: data.nombre, enviar: f, alFallar: (err) => setError(textoDeError(err)), textoDe: textoDeError, hecho });
    setSending(false);
  };

  const guardar = () =>
    correr(async () => {
      if (editaGrupo && !nombre.trim()) throw new ApiError(400, { error: "entrada", campo: "nombre" });
      if (cambiaMiNombre && !miNombre.trim()) throw new ApiError(400, { error: "entrada", campo: "miNombre" });
      if (Object.keys(cambios).length > 0) await postJson("/api/grupos/ajustes", { grupo: data.id, ...cambios });
      if (cambiaMiNombre) await postJson("/api/grupos/mi-nombre", { grupo: data.id, nombre: miNombre.trim() });
      onDone(tx.cambiosGuardados);
    }, tx.cambiosGuardados);

  const dejar = (d: Dejar) => {
    if (d.tipo === "archivar") {
      const hecho = data.archivado ? tx.grupoDesarchivado : tx.grupoArchivadoOk;
      return correr(async () => {
        await postJson("/api/grupos/ajustes", { grupo: data.id, archivado: !data.archivado });
        onDone(hecho);
      }, hecho);
    }
    const hecho = d.tipo === "eliminar" ? tAdmin.grupoEliminado : tx.saliste;
    return correr(async () => {
      await postJson(`/api/grupos/${d.tipo}`, { grupo: data.id, ...(d.tipo === "ceder" ? { clave: d.clave } : {}) });
      onLeft(hecho);
    }, hecho);
  };

  return (
    <Sheet title={tx.ajustes} onClose={onClose} onSubmit={hayCambios ? () => void guardar() : undefined}>
      {editaGrupo ? (
        <>
          <IconoYColor icono={icono} color={color} setIcono={setIcono} setColor={setColor} />
          <label className="fld">
            <span>{tx.nombre}</span>
            <input value={nombre} onChange={(e) => setNombre(e.target.value)} maxLength={120} required />
          </label>
          <OpcionesDelGrupo soyDueno={!!data.soyDueno} valor={opciones} onChange={setOpciones}>
            {eligeMoneda ? <SelectorDeMoneda clase="fm-campo" valor={divisa} onChange={setDivisa} extra={data.divisa} /> : null}
          </OpcionesDelGrupo>
          <FilaPresupuesto data={data} onClick={onPresupuesto} />
        </>
      ) : null}
      {!data.archivado ? (
        <>
          <label className="fld">
            <span>{tx.tuNombre}</span>
            <input value={miNombre} onChange={(e) => setMiNombre(e.target.value)} maxLength={80} autoComplete="nickname" />
          </label>
          <p className="note-y">{tx.tuNombreNota}</p>
        </>
      ) : null}
      {hayCambios ? (
        <button className="btn-p" type="submit" disabled={sending}>
          {sending ? t.grp.guardando : tx.guardarCambios}
        </button>
      ) : null}
      <Fallo texto={error} />

      <DejarElGrupo data={data} ocupado={sending} onHacer={(d) => void dejar(d)} ir={ir} />
    </Sheet>
  );
}

/** El botón que abre los ajustes, en la cabecera del grupo. */
export function BotonAjustes({ onClick }: { onClick: () => void }) {
  return (
    <button className="btn-s btn-xs" type="button" onClick={onClick}>
      <Settings aria-hidden={true} focusable={false} />
      {tx.ajustes}
    </button>
  );
}

// ─── Editar un gasto ────────────────────────────────────────────────────────────────────────────────────────────

type Gasto = GrupoDetalle["gastos"][number];

/** Quién participa en un gasto, por clave: los que tienen parte (quien solo pagó sale con 0 y no cuenta). */
export function participantesDe(g: Gasto): string[] {
  return g.partes.filter((p) => p.clave && p.importe > 0.0049).map((p) => p.clave!);
}

/**
 * Quiénes salen en la hoja de editar: los miembros y, detrás, quien ya no sigue en el grupo pero participó en este gasto o lo
 * pagó (`GroupExpenseService.updateExpense`). Sin ellos, corregir la descripción repartía su parte entre los demás (GRU-04).
 */
export function personasDelGasto(data: Pick<GrupoDetalle, "miembros" | "salieron">, g: Gasto): { clave: string; nombre: string; esTu: boolean; salio: boolean }[] {
  const suyos = new Set([...participantesDe(g), g.pagadoPorClave]);
  return [
    ...data.miembros.map((m) => ({ clave: m.clave, nombre: m.nombre, esTu: m.esTu, salio: false })),
    ...data.salieron.filter((m) => suyos.has(m.clave)).map((m) => ({ ...m, esTu: false, salio: true })),
  ];
}

/**
 * Qué reparto manda la edición. Mientras no cambie ni el importe ni quién participa, las partes guardadas tal cual, también
 * las de un gasto en partes iguales: recalcularlas movía el céntimo que sobra (GRU-03). Si cambia, partes iguales entre los
 * marcados. La hoja solo lo usa con el gasto sin tocar (YAL-902); lo demás sale de `RepartoGasto`.
 */
export function repartoAlEditar(g: Gasto, importe: number, marcados: readonly string[]):
  | { tipo: "iguales"; participantes: string[] }
  | { tipo: "exacto"; partes: { clave: string; importe: number }[] } {
  const antes = participantesDe(g);
  const mismos = antes.length === marcados.length && antes.every((k) => marcados.includes(k));
  if (Math.abs(importe - g.importe) < 0.005 && mismos) {
    const partes = g.partes.filter((p) => p.clave && p.importe > 0.0049).map((p) => ({ clave: p.clave!, importe: p.importe }));
    // Partes iguales con más de dos decimales no se pueden mandar: van los participantes, y el servidor conserva las suyas.
    const cuadran = partes.reduce((n, p) => n + Math.round(p.importe * 100), 0) === Math.round(importe * 100);
    if (cuadran || g.reparto.tipo !== "equal") return { tipo: "exacto", partes };
  }
  return { tipo: "iguales", participantes: [...marcados] };
}

export function EditarGastoHoja({ data, g, onClose, onDone }: { data: GrupoDetalle; g: Gasto; onClose: () => void; onDone: (msg: string) => void }) {
  const edicion = useOnceId();
  const viva = useHojaViva();
  const diaOriginal = diaDe(g.fecha) ?? todayKey();
  const [importe, setImporte] = useState(g.importe.toFixed(2));
  const [divisa, setDivisa] = useState(g.divisa);
  const [descripcion, setDescripcion] = useState(g.descripcion);
  const [pagadoPor, setPagadoPor] = useState(g.pagadoPorClave ?? data.miembros.find((m) => m.esTu)?.clave ?? "");
  const [fecha, setFecha] = useState(diaOriginal);
  const personas = personasDelGasto(data, g).map((m) => ({ clave: m.clave, esTu: m.esTu, etiqueta: m.esTu ? t.grp.tu : m.salio ? `${who(m.nombre)} · ${ts.salio}` : who(m.nombre) }));
  const par = pareja(personas);
  // Se abre como se guardó: en su modo, con sus porcentajes, proporciones o montos.
  const [guardado] = useState(() => repartoGuardado(g, data.ordenReparto));
  const [reparto, setReparto] = useState(guardado);
  const [completo, setCompleto] = useState(!par || !rapidaDe(guardado, pagadoPor, par.yo.clave, par.otra.clave));
  const [categoria, setCategoria] = useState(g.categoria);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const amountRef = useRef<HTMLInputElement>(null);
  const n = importeValido(importe);
  const repartirAsi = (r: typeof reparto) => {
    setReparto(r);
    setError(null);
  };
  const partes = partesDelReparto(reparto, n, data.ordenReparto);
  // Sin tocar ni el importe ni el reparto van las partes guardadas, sin modo: recalcularlas movería céntimos (GRU-03).
  const intacto = n !== null && Math.abs(n - g.importe) < 0.005 && mismoReparto(reparto, guardado, data.ordenReparto) ? repartoAlEditar(g, n, participan(reparto, data.ordenReparto)) : null;
  const divisas = monedasPara(data.divisas.includes(g.divisa) ? data.divisas : [...data.divisas, g.divisa]);

  const send = async () => {
    if (n === null) return setError(t.grp.errores.importe!);
    if (!descripcion.trim()) return setError(t.grp.errores.descripcion!);
    const suyo = intacto ? (intacto.tipo === "exacto" ? { partes: intacto.partes } : { participantes: intacto.participantes }) : partes ? cuerpoDelReparto(reparto, partes) : null;
    if (!suyo) return setError(errorDelReparto(reparto));
    const recategoriza = categoria !== g.categoria;
    // Una base que aún no cambia la categoría lo dice y no guarda nada: así se sabe por qué.
    const textoDe = (err: unknown) => (recategoriza && err instanceof ApiError && err.body.error === "escritura_apagada" ? tr.categoriaNo : textoDeError(err));
    setSending(true);
    setError(null);
    const cuerpo = {
      grupo: data.id,
      id: g.id,
      edicion,
      descripcion: descripcion.trim(),
      importe: n,
      divisa,
      pagadoPor,
      // El mismo día conserva la hora que tenía: cambiarla movería el gasto entre pagos de ese día.
      fecha: fecha === diaOriginal && g.fecha ? g.fecha : instantFor(fecha),
      ...(recategoriza ? { categoria } : {}),
      ...suyo,
    };
    await enviarDesdeHoja({
      viva,
      titulo: tx.editarGasto,
      detalle: `${cuerpo.descripcion} · ${moneyCompleto(n, divisa)}`,
      enviar: async () => {
        await postJson("/api/grupos/gasto-editar", cuerpo);
        onDone(tx.gastoEditado);
      },
      alFallar: (err) => setError(textoDe(err)),
      textoDe,
      hecho: tx.gastoEditado,
    });
    setSending(false);
  };

  return (
    <Sheet title={tx.editarGasto} onClose={onClose} onSubmit={() => void send()} inicial={amountRef}>
      <AmountField divisa={divisa} divisas={divisas} setDivisa={setDivisa} value={importe} onChange={setImporte} inputRef={amountRef} />
      <label className="fld">
        <span>{t.app.descripcion}</span>
        <input value={descripcion} onChange={(e) => setDescripcion(e.target.value)} maxLength={120} required />
      </label>
      <CampoCategoria nombre={categoria} onCambio={setCategoria} deshabilitado={sending} />
      {completo ? (
        <label className="fld">
          <span>{t.grp.pagadoPorCampo}</span>
          <select value={pagadoPor} onChange={(e) => setPagadoPor(e.target.value)}>
            {personas.map((m) => (
              <option key={m.clave} value={m.clave}>
                {m.etiqueta}
              </option>
            ))}
          </select>
        </label>
      ) : null}
      <label className="fld">
        <span>{t.app.fecha}</span>
        <input type="date" value={fecha} max={todayKey()} onChange={(e) => setFecha(e.target.value)} required />
      </label>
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
        <RepartoGasto
          personas={personas}
          orden={data.ordenReparto}
          reparto={reparto}
          paga={pagadoPor}
          total={n}
          divisa={divisa}
          guardadas={intacto?.tipo === "exacto" ? new Map(intacto.partes.map((p) => [p.clave, p.importe])) : null}
          onCambio={repartirAsi}
          onRapidas={par ? () => setCompleto(false) : undefined}
        />
      )}
      <Fallo texto={error} />
      <button className="btn-p" type="submit" disabled={sending}>
        {sending ? t.grp.guardando : tx.guardarCambios}
      </button>
    </Sheet>
  );
}

/**
 * Editar y Eliminar al pie de la hoja de un gasto, también con el grupo archivado (GRU-29). Un saldo inicial tiene los suyos
 * (`AccionesDeSaldo`), si quien abre la hoja sabe editarlo.
 */
export function AccionesDeGasto({ data, g, onEditar, onEditarSaldo, onEliminado }: {
  data: Pick<GrupoDetalle, "id" | "puedeCorregir"> & Partial<Pick<GrupoDetalle, "puedeGestionar" | "soyAdmin" | "archivado">>;
  g: Gasto;
  onEditar: () => void;
  onEditarSaldo?: () => void;
  onEliminado: (msg: string) => void;
}) {
  const [pregunta, setPregunta] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const viva = useHojaViva();
  if (g.saldoInicial) return onEditarSaldo ? <AccionesDeSaldo data={data} id={g.id} onEditar={onEditarSaldo} onEliminado={onEliminado} /> : null;
  if (!data.puedeCorregir) return null;
  const eliminar = async () => {
    setSending(true);
    setError(null);
    await enviarDesdeHoja({
      viva,
      titulo: g.descripcion ? tx.eliminarGastoTitulo(g.descripcion) : tx.eliminarGastoSinNombre,
      enviar: async () => {
        await postJson("/api/grupos/gasto-borrar", { grupo: data.id, id: g.id });
        onEliminado(tx.gastoEliminado);
      },
      alFallar: (err) => {
        setError(textoDeError(err));
        setPregunta(false);
      },
      textoDe: textoDeError,
      hecho: tx.gastoEliminado,
    });
    setSending(false);
  };
  return (
    <div className="gm-acciones">
      <Fallo texto={error} />
      {pregunta ? (
        <Confirmar
          pregunta={g.descripcion ? tx.eliminarGastoTitulo(g.descripcion) : tx.eliminarGastoSinNombre}
          detalle={tx.eliminarGastoMensaje}
          accion={tx.eliminar}
          ocupado={sending}
          onCancel={() => setPregunta(false)}
          onConfirm={() => void eliminar()}
        />
      ) : (
        <div className="gm-conf-b">
          <button className="btn-s danger" type="button" onClick={() => setPregunta(true)}>
            <Trash2 size={15} aria-hidden={true} focusable={false} />
            {tx.eliminar}
          </button>
          <button className="btn-s" type="button" onClick={onEditar}>
            {tx.editar}
          </button>
        </div>
      )}
    </div>
  );
}

// ─── Borrar un pago ─────────────────────────────────────────────────────────────────────────────────────────────

/** El botón de borrar de una fila de pago, con su pregunta debajo. */
export function BorrarPago({ grupo, id, onEliminado, children }: { grupo: string; id: string; onEliminado: (msg: string) => void; children: ReactNode }) {
  const [pregunta, setPregunta] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const eliminar = async () => {
    setSending(true);
    setError(null);
    try {
      await postJson("/api/grupos/pago-borrar", { grupo, id });
      onEliminado(tx.pagoEliminado);
    } catch (err) {
      setError(textoDeError(err));
      setPregunta(false);
    } finally {
      setSending(false);
    }
  };
  return (
    <div className="gm-pago">
      <div className="gm-pago-fila">
        {children}
        {!pregunta ? (
          <button className="ib gm-borrar" type="button" aria-label={tx.eliminarPago} title={tx.eliminarPago} onClick={() => setPregunta(true)}>
            <Trash2 size={16} aria-hidden={true} focusable={false} />
          </button>
        ) : null}
      </div>
      {pregunta ? (
        <Confirmar pregunta={tx.eliminarPagoTitulo} detalle={tx.eliminarPagoMensaje} accion={tx.eliminar} ocupado={sending} onCancel={() => setPregunta(false)} onConfirm={() => void eliminar()} />
      ) : null}
      <Fallo texto={error} />
    </div>
  );
}

// ─── Miembros y enlaces ─────────────────────────────────────────────────────────────────────────────────────────

type Enlace = { enlace: string; url: string; creado: string; caduca: string | null; usos: number; maxUsos: number | null };
type Accion = { tipo: "aprobar" | "rechazar" | Exclude<AccionDeMiembro, "saldo">; clave: string; nombre: string } | { tipo: "revocar"; enlace: string } | null;

/**
 * La sección «Miembros» del grupo: quién está (con su menú para un administrador: saldo inicial, administrador y quitar), las
 * solicitudes pendientes con Aprobar y Rechazar, y los enlaces de invitación vivos con Copiar y Revocar. `onSaldo`: apuntar el
 * saldo inicial de esa persona.
 */
export function MiembrosDelGrupo({ data, ir, onSaldo, onChanged }: { data: GrupoDetalle; ir: IrASaldar; onSaldo: (clave: string) => void; onChanged: (msg: string) => void }) {
  const gestiona = !!data.puedeGestionar && !!data.soyAdmin && !data.archivado;
  const [accion, setAccion] = useState<Accion>(null);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const [enlaces, setEnlaces] = useState<Enlace[] | null>(null);
  const [copiado, setCopiado] = useState<string | null>(null);
  const [vuelta, setVuelta] = useState(0);
  const pendientes = data.pendientes ?? [];
  /** Recién aprobada: se pregunta si ya debía algo. */
  const [aprobada, setAprobada] = useState<{ clave: string; nombre: string } | null>(null);

  useEffect(() => {
    if (!gestiona) return;
    let vivo = true;
    getJson<{ enlaces: Enlace[] }>(`/api/grupos/invitaciones?id=${encodeURIComponent(data.id)}`).then(
      (r) => vivo && setEnlaces(r.enlaces),
      () => vivo && setEnlaces(null),
    );
    return () => {
      vivo = false;
    };
  }, [gestiona, data.id, vuelta]);

  const correr = async (ruta: string, cuerpo: Record<string, unknown>, msg: string, despues?: () => void) => {
    setSending(true);
    setError(null);
    try {
      await postJson(ruta, { grupo: data.id, ...cuerpo });
      setAccion(null);
      setVuelta((v) => v + 1);
      despues?.();
      onChanged(msg);
    } catch (err) {
      setError(textoDeError(err));
      setAccion(null);
    } finally {
      setSending(false);
    }
  };

  const confirmar = (): ReactNode => {
    if (!accion) return null;
    if (accion.tipo === "revocar") {
      return <Confirmar pregunta={tx.revocarConfirma} accion={tx.revocar} ocupado={sending} onCancel={() => setAccion(null)} onConfirm={() => void correr("/api/grupos/enlace-revocar", { enlace: accion.enlace }, tx.enlaceRevocado)} />;
    }
    const n = who(accion.nombre);
    const { clave } = accion;
    const comun = { ocupado: sending, onCancel: () => setAccion(null) };
    switch (accion.tipo) {
      case "aprobar":
        return <Confirmar {...comun} inocua pregunta={tx.aprobarConfirma(n)} accion={tx.aprobar} onConfirm={() => void correr("/api/grupos/miembro-aprobar", { clave }, tx.miembroAprobado(n), () => gestionaSaldos(data) && setAprobada({ clave, nombre: n }))} />;
      case "rechazar":
        return <Confirmar {...comun} pregunta={tx.rechazarConfirma(n)} accion={tx.rechazar} onConfirm={() => void correr("/api/grupos/miembro-quitar", { clave }, tx.solicitudRechazada)} />;
      case "hacerAdmin":
        return <Confirmar {...comun} inocua pregunta={tAdmin.hacerAdminTitulo(n)} detalle={tAdmin.hacerAdminCuerpo(n)} accion={tAdmin.hacerAdmin} onConfirm={() => void correr("/api/grupos/miembro-rol", { clave, admin: true }, tx.cambiosGuardados)} />;
      case "quitarAdmin":
        return <Confirmar {...comun} pregunta={tAdmin.quitarAdminTitulo(n)} detalle={tAdmin.quitarAdminCuerpo(n)} accion={tAdmin.quitarAdmin} onConfirm={() => void correr("/api/grupos/miembro-rol", { clave, admin: false }, tx.cambiosGuardados)} />;
      case "quitar": {
        const aviso = avisoAlQuitar(data.deudas, accion);
        const saldar = () => {
          const d = deudaParaSaldar(data, clave);
          if (d) ir.saldar(d);
          else ir.saldos();
        };
        return (
          <Confirmar
            {...comun}
            pregunta={tAdmin.quitarTitulo(n)}
            detalle={aviso ?? tAdmin.quitarCuerpo(n)}
            otra={aviso ? { texto: tAdmin.saldarPrimero, onClick: saldar } : undefined}
            accion={tAdmin.quitar}
            onConfirm={() => void correr("/api/grupos/miembro-quitar", { clave }, tx.miembroQuitado(n))}
          />
        );
      }
    }
  };

  const copiar = async (url: string) => {
    try {
      await navigator.clipboard.writeText(url);
      setCopiado(url);
    } catch {
      setCopiado(null);
    }
  };

  const aqui = (clave: string) => accion && accion.tipo !== "revocar" && accion.clave === clave;

  return (
    <>
      {aprobada ? (
        <YaDebia
          nombre={aprobada.nombre}
          onNo={() => setAprobada(null)}
          onSi={() => {
            setAprobada(null);
            onSaldo(aprobada.clave);
          }}
        />
      ) : null}
      {gestiona && pendientes.length > 0 ? (
        <section className="cd gm-sec">
          <h2>{tx.solicitudes}</h2>
          {pendientes.map((p) => (
            <div key={p.clave} className="gm-item">
              <div className="row">
                <Avatar nombre={who(p.nombre)} tono={tonoDe(p.clave)} />
                <span className="t">
                  <b>{who(p.nombre)}</b>
                </span>
                <span className="row-acts">
                  <button className="btn-s" type="button" disabled={sending} onClick={() => setAccion({ tipo: "rechazar", clave: p.clave, nombre: p.nombre })}>
                    {tx.rechazar}
                  </button>
                  <button className="btn-p" type="button" disabled={sending} onClick={() => setAccion({ tipo: "aprobar", clave: p.clave, nombre: p.nombre })}>
                    {tx.aprobar}
                  </button>
                </span>
              </div>
              {aqui(p.clave) ? confirmar() : null}
            </div>
          ))}
        </section>
      ) : null}

      <section className="cd gm-sec">
        <h2>{t.grp.miembros}</h2>
        {data.miembros.map((m) => (
          <div key={m.clave} className="gm-item">
            <div className="row">
              <Avatar nombre={who(m.nombre)} tono={tonoDe(m.clave)} />
              <span className="t">
                <b>{m.esTu ? t.grp.tu : who(m.nombre)}</b>
              </span>
              {m.rol === "admin" || m.rol === "owner" ? <span className="src">{t.grp.admin}</span> : null}
              {gestiona ? <MenuDeMiembro m={m} disabled={sending} onElegir={(a) => (a === "saldo" ? onSaldo(m.clave) : setAccion({ tipo: a, clave: m.clave, nombre: m.nombre }))} /> : null}
            </div>
            {aqui(m.clave) ? confirmar() : null}
          </div>
        ))}
        <Fallo texto={error} />
      </section>

      {gestiona ? (
        <section className="cd gm-sec">
          <h2>{tx.enlaces}</h2>
          {enlaces === null ? null : enlaces.length === 0 ? <p className="empty">{tx.sinEnlaces}</p> : null}
          {(enlaces ?? []).map((e) => (
            <div key={e.enlace} className="gm-item">
              <div className="row">
                <span className="t">
                  <b>{shortDate(e.creado)}</b>
                  <span>{[tx.usos(e.usos, e.maxUsos), e.caduca ? tx.caduca(shortDate(e.caduca)) : null].filter(Boolean).join(" · ")}</span>
                </span>
                <span className="row-acts">
                  <button className="btn-s" type="button" onClick={() => void copiar(e.url)}>
                    <Copy size={14} aria-hidden={true} focusable={false} />
                    {copiado === e.url ? t.grp.copiado : t.grp.copiar}
                  </button>
                  <button className="btn-s danger" type="button" disabled={sending} onClick={() => setAccion({ tipo: "revocar", enlace: e.enlace })}>
                    {tx.revocar}
                  </button>
                </span>
              </div>
              {accion?.tipo === "revocar" && accion.enlace === e.enlace ? confirmar() : null}
            </div>
          ))}
        </section>
      ) : null}
    </>
  );
}
