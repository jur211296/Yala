/**
 * Administrar un grupo desde la web (YAL-934): sus opciones, el presupuesto, salir, cederlo o eliminarlo, el menú de cada
 * miembro y los saldos iniciales.
 *
 * Las reglas son las de la app (`GroupSettingsView`, `GroupBudgetSheet`, `GroupMembersView`, `GroupOpeningBalanceFormView`,
 * `GroupDebtCopyLogic`, `GroupOwnerExitLogic`, `OpeningBalanceEdgeLogic`), con sus textos. Quién puede qué lo decide el servidor
 * (`webapp/supabase/web9_27_paridad_grupos_administrar.sql`): aquí solo se esconde lo que seguro diría que no.
 */
import { useRef, useState, type ReactNode } from "react";
import { ChevronRight, Ellipsis, HandCoins, Shield, ShieldOff, Trash2, UserMinus } from "lucide-react";
import { texts } from "../i18n";
import { tAdmin as tx } from "../i18n/areas/grupos-administrar";
import { tGestion as tge, tGrupos as tg } from "../i18n/areas/grupos";
import { conversorDeTasas, presupuestoDeGrupo } from "../../worker/lecturas/grupoEstadisticas";
import { ApiError, diaDe, postJson, type GrupoDetalle } from "./api";
import { enviarDesdeHoja, useHojaViva } from "./envioDesdeHoja";
import { dayLabel, instantFor, moneyCompleto, todayKey } from "./format";
import { Campos, Interruptor } from "./formulario";
import { Confirmar, monedasPara, textoDeError } from "./GrupoGestion";
import { AmountField, Sheet, useOnceId, who } from "./Grupos";
import { importeValido } from "./importe";
import { MenuFlotante, type OpcionDeMenu } from "./menu/MenuFlotante";
import { MontoCompleto } from "./Monto";
import { saldable, type Deuda } from "./saldosDeGrupo";
import "./grupos-detalle.css";

const t = texts();

type Miembro = GrupoDetalle["miembros"][number];
type Gasto = GrupoDetalle["gastos"][number];

/** A dónde lleva «Saldar primero»: la hoja de Saldar con esa deuda, o la pestaña Saldos. */
export interface IrASaldar {
  saldar: (d: Deuda) => void;
  saldos: () => void;
}

export function Fallo({ texto }: { texto: string | null }) {
  return texto ? (
    <p className="err" role="alert">
      {texto}
    </p>
  ) : null;
}

/** Elegir a una persona de una lista corta, con el redondel de siempre. */
export function ElegirPersona({ titulo, personas, valor, onChange, nombre }: { titulo: string; personas: readonly { clave: string; nombre: string }[]; valor: string | null; onChange: (clave: string) => void; /** El de los botones, para que dos listas no se pisen. */ nombre: string }) {
  return (
    <fieldset className="fld who-list">
      <legend>{titulo}</legend>
      {personas.map((p) => (
        <label key={p.clave} className="who">
          <input type="radio" name={nombre} value={p.clave} checked={valor === p.clave} onChange={() => onChange(p.clave)} />
          <span className="t">{p.nombre}</span>
        </label>
      ))}
    </fieldset>
  );
}

// ─── Las deudas en palabras ─────────────────────────────────────────────────────────────────────────────────────

/** «Bruno te debe S/ 80.00.»: una frase por pareja, con sus divisas juntas. `de`: solo las de esa persona. */
export function frasesDeDeuda(deudas: readonly Deuda[], de?: string): string[] {
  const pares = new Map<string, Deuda[]>();
  for (const d of deudas) {
    if (d.importe <= 0.01 || (de !== undefined && d.deClave !== de && d.aClave !== de)) continue;
    const k = JSON.stringify([d.deClave, d.aClave]);
    pares.set(k, [...(pares.get(k) ?? []), d]);
  }
  return [...pares.values()].map((lista) => {
    const d = lista[0]!;
    const cuanto = [...lista]
      .sort((a, b) => (a.divisa < b.divisa ? -1 : 1))
      .map((x) => moneyCompleto(x.importe, x.divisa))
      .join(" + ");
    if (d.aTi) return tx.teDebe(who(d.de), cuanto);
    if (d.deTi) return tx.leDebes(who(d.a), cuanto);
    return tx.leDebeA(who(d.de), cuanto, who(d.a));
  });
}

const mias = (deudas: readonly Deuda[]) => deudas.filter((d) => (d.deTi || d.aTi) && d.importe > 0.01);

/** Lo que se dice al salir debiendo o con algo por cobrar; `null` sin nada tuyo pendiente. */
export function avisoAlSalir(deudas: readonly Deuda[]): string | null {
  const suyas = mias(deudas);
  if (suyas.length === 0) return null;
  const frases = frasesDeDeuda(suyas);
  const sola = frases.length === 1 ? suyas[0]! : null;
  return [...frases, sola ? tx.salirDeudaUna(who(sola.deTi ? sola.a : sola.de)) : tx.salirDeudaVarias].join(" ");
}

/** Lo que se dice al quitar a alguien con cuentas; `null` si está a mano con todos. */
export function avisoAlQuitar(deudas: readonly Deuda[], m: Pick<Miembro, "clave" | "nombre">): string | null {
  const frases = frasesDeDeuda(deudas, m.clave);
  return frases.length > 0 ? [...frases, tx.quitarDeuda(who(m.nombre))].join(" ") : null;
}

/**
 * La deuda que abre «Saldar primero», o `null` si toca ver los saldos. Al salir o archivar, la tuya si es la única; al quitar a
 * alguien, la que tiene contigo.
 */
export function deudaParaSaldar(data: Pick<GrupoDetalle, "deudas" | "miembros" | "puedeEscribir">, conQuien?: string): Deuda | null {
  if (!data.puedeEscribir) return null;
  const suyas = mias(data.deudas);
  const d = conQuien === undefined ? (suyas.length === 1 ? suyas[0] : undefined) : suyas.find((x) => x.deClave === conQuien || x.aClave === conQuien);
  return d && saldable(d, data.miembros) ? d : null;
}

const saldarPrimero = (data: GrupoDetalle, ir: IrASaldar, conQuien?: string) => ({
  texto: tx.saldarPrimero,
  onClick: () => {
    const d = deudaParaSaldar(data, conQuien);
    if (d) ir.saldar(d);
    else ir.saldos();
  },
});

/**
 * ¿Se ofrece ver las deudas de cada par? (`GroupMenosPagosNoteLogic.showsNote`): con «Menos pagos», tres personas o más y si juntarlas
 * cambió algo. Se compara al céntimo.
 */
export function difierenLosPares(data: Pick<GrupoDetalle, "menosPagos" | "miembros" | "deudas" | "deudasPares">): boolean {
  if (!data.menosPagos || data.miembros.length < 3 || !data.deudasPares?.length) return false;
  const huella = (l: readonly Deuda[]) =>
    l
      .map((d) => [d.deClave, d.aClave, d.divisa, Math.round(d.importe * 100)].join("|"))
      .sort()
      .join("\n");
  return huella(data.deudas) !== huella(data.deudasPares);
}

// ─── Opciones ───────────────────────────────────────────────────────────────────────────────────────────────────

const REPARTOS = [
  ["equal", tg.iguales],
  ["exact", tg.exacto],
  ["percentage", tg.porcentaje],
  ["shares", tg.proporciones],
] as const;

export interface Opciones {
  menosPagos: boolean;
  unaMoneda: boolean;
  reparto: string;
}

export const opcionesDe = (data: Pick<GrupoDetalle, "menosPagos" | "unaSolaMoneda" | "repartoPorDefecto">): Opciones => ({
  menosPagos: data.menosPagos,
  unaMoneda: data.unaSolaMoneda !== null,
  reparto: REPARTOS.some(([v]) => v === data.repartoPorDefecto) ? data.repartoPorDefecto! : "equal",
});

/** Lo que cambió, como lo espera `/api/grupos/ajustes`. «Una sola moneda» solo la manda quien creó el grupo. */
export function cambiosDeOpciones(data: Pick<GrupoDetalle, "menosPagos" | "unaSolaMoneda" | "repartoPorDefecto" | "soyDueno">, o: Opciones): Record<string, string | boolean> {
  const antes = opcionesDe(data);
  return {
    ...(o.menosPagos !== antes.menosPagos ? { menosPagos: o.menosPagos } : {}),
    ...(data.soyDueno && o.unaMoneda !== antes.unaMoneda ? { unaSolaMoneda: o.unaMoneda } : {}),
    ...(o.reparto !== antes.reparto ? { reparto: o.reparto } : {}),
  };
}

/** Las opciones del grupo, como en la app: las cambia un administrador, y «una sola moneda», quien lo creó. `children`: su moneda. */
export function OpcionesDelGrupo({ soyDueno, valor, onChange, children }: { soyDueno: boolean; valor: Opciones; onChange: (o: Opciones) => void; children?: ReactNode }) {
  return (
    <Campos titulo={tx.opciones}>
      <Interruptor etiqueta={tx.menosPagos} nota={tx.menosPagosEjemplo} valor={valor.menosPagos} onChange={(menosPagos) => onChange({ ...valor, menosPagos })} />
      <Interruptor etiqueta={tx.unaMoneda} nota={soyDueno ? tx.unaMonedaNota : tx.soloDueno} valor={valor.unaMoneda} disabled={!soyDueno} onChange={(unaMoneda) => onChange({ ...valor, unaMoneda })} />
      {children}
      <label className="fm-campo gad-reparto">
        <span>{tx.repartoNuevo}</span>
        <select value={valor.reparto} onChange={(e) => onChange({ ...valor, reparto: e.target.value })}>
          {REPARTOS.map(([v, texto]) => (
            <option key={v} value={v}>
              {texto}
            </option>
          ))}
        </select>
      </label>
    </Campos>
  );
}

// ─── Presupuesto ────────────────────────────────────────────────────────────────────────────────────────────────

/** Cómo quedaría el grupo con ese tope; sin tope escrito, solo lo gastado. Las cuentas son las de la tarjeta de Gastos. */
export function vistaDelPresupuesto(data: Pick<GrupoDetalle, "divisa" | "gastos" | "tasas">, limite: number | null) {
  const divisa = data.divisa ?? "PEN";
  const p = presupuestoDeGrupo(limite ?? 1, divisa, data.gastos, conversorDeTasas(data.tasas, divisa))!;
  return {
    divisa,
    gastado: p.gastado,
    estimado: p.estimado,
    tras: limite === null ? null : { pasado: p.pasado, importe: p.pasado ? p.exceso : p.queda, porcentaje: Math.max(0, Math.min(100, p.porcentaje)) },
  };
}

/** La fila «Presupuesto» de los ajustes. */
export function FilaPresupuesto({ data, onClick }: { data: Pick<GrupoDetalle, "presupuesto">; onClick: () => void }) {
  const p = data.presupuesto;
  return (
    <button className="gad-fila" type="button" aria-haspopup="dialog" onClick={onClick}>
      <span>{tx.presupuesto}</span>
      <b>{p ? moneyCompleto(p.limite, p.divisa) : tx.sinPresupuesto}</b>
      <ChevronRight aria-hidden={true} focusable={false} />
    </button>
  );
}

/** Fijar, cambiar o quitar el tope del grupo (`GroupBudgetSheet`): la pregunta, lo gastado y cómo quedarían. */
export function PresupuestoHoja({ data, onClose, onDone }: { data: GrupoDetalle; onClose: () => void; onDone: (msg: string) => void }) {
  const actual = data.presupuesto?.limite ?? null;
  const [importe, setImporte] = useState(actual === null ? "" : actual.toFixed(2));
  const [pregunta, setPregunta] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const campo = useRef<HTMLInputElement>(null);
  const viva = useHojaViva();
  const n = importeValido(importe);
  const v = vistaDelPresupuesto(data, n);
  const gastado = `${v.estimado ? "≈ " : ""}${moneyCompleto(v.gastado, v.divisa)}`;

  const guardar = async (presupuesto: number | null) => {
    setSending(true);
    setError(null);
    await enviarDesdeHoja({
      viva,
      titulo: tx.presupuesto,
      detalle: presupuesto === null ? tx.quitarPresupuesto : moneyCompleto(presupuesto, v.divisa),
      enviar: async () => {
        await postJson("/api/grupos/ajustes", { grupo: data.id, presupuesto });
        onDone(tge.cambiosGuardados);
      },
      alFallar: (err) => {
        setPregunta(false);
        setError(textoDeError(err));
      },
      textoDe: textoDeError,
      hecho: tge.cambiosGuardados,
    });
    setSending(false);
  };

  return (
    <Sheet title={tx.presupuesto} onClose={onClose} onSubmit={() => (n === null ? setError(tx.presupuestoInvalido) : void guardar(n))} inicial={campo}>
      <p className="gad-pregunta">{tx.presupuestoPregunta}</p>
      <AmountField divisa={v.divisa} divisas={[v.divisa]} setDivisa={() => undefined} value={importe} onChange={setImporte} inputRef={campo} />
      {v.gastado > 0 ? (
        <div className="gad-vista" aria-live="polite">
          <p>
            <span>{tx.presupuestoHoy(gastado)}</span>
            {v.tras ? <b className={v.tras.pasado ? "gest-pasado" : undefined}>{(v.tras.pasado ? tx.presupuestoSePasarian : tx.presupuestoQuedarian)(moneyCompleto(v.tras.importe, v.divisa))}</b> : null}
          </p>
          {v.tras ? (
            <div className={`bar gest-bar${v.tras.pasado ? " over" : v.tras.porcentaje >= 100 ? " lleno" : ""}`} aria-hidden="true">
              <i style={{ width: `${v.tras.porcentaje}%` }} />
            </div>
          ) : null}
        </div>
      ) : (
        <p className="gru-nota">{tx.presupuestoSinGastos}</p>
      )}
      <p className="note-y">
        {tx.presupuestoLoVen} {tx.presupuestoAvisos}
      </p>
      <Fallo texto={error} />
      {pregunta ? (
        <Confirmar pregunta={tx.quitarPresupuestoConfirma} accion={tx.quitarPresupuesto} ocupado={sending} onCancel={() => setPregunta(false)} onConfirm={() => void guardar(null)} />
      ) : (
        <>
          <button className="btn-p" type="submit" disabled={sending || (n !== null && n === actual)}>
            {sending ? t.grp.guardando : t.app.guardar}
          </button>
          {actual !== null ? (
            <div className="gm-salidas">
              <button className="btn-s danger" type="button" disabled={sending} onClick={() => setPregunta(true)}>
                {tx.quitarPresupuesto}
              </button>
            </div>
          ) : null}
        </>
      )}
    </Sheet>
  );
}

// ─── Archivar, salir, ceder y eliminar ──────────────────────────────────────────────────────────────────────────

/** Qué se ofrece para dejar el grupo (`GroupOwnerExitLogic`): quien lo creó lo cede si hay a quién, y puede eliminarlo. */
export function salidasDe(data: Pick<GrupoDetalle, "soyDueno" | "herederos" | "hayDeudas" | "archivado">): { salir: "salir" | "ceder" | null; eliminar: "si" | "bloqueado" | null; mejor: string | null } {
  if (!data.soyDueno) return { salir: "salir", eliminar: null, mejor: null };
  const cede = (data.herederos ?? []).length > 0;
  return {
    salir: cede ? "ceder" : null,
    eliminar: data.hayDeudas ? "bloqueado" : "si",
    mejor: cede ? tx.mejorCeder : data.archivado ? null : tx.mejorArchivar,
  };
}

export type Dejar = { tipo: "archivar" | "salir" | "eliminar" } | { tipo: "ceder"; clave: string };

export function DejarElGrupo({ data, ocupado, onHacer, ir }: { data: GrupoDetalle; ocupado: boolean; onHacer: (d: Dejar) => void; ir: IrASaldar }) {
  const [pregunta, setPregunta] = useState<Dejar["tipo"] | null>(null);
  const herederos = data.herederos ?? [];
  const [clave, setClave] = useState(herederos[0]?.clave ?? "");
  const { salir, eliminar, mejor } = salidasDe(data);
  const heredero = herederos.find((h) => h.clave === clave) ?? herederos[0];
  const aviso = avisoAlSalir(data.deudas);
  const cancelar = () => setPregunta(null);
  const comun = { ocupado, onCancel: cancelar };
  const saldar = saldarPrimero(data, ir);

  if (pregunta === "archivar") {
    const detalle = data.hayDeudas ? [...frasesDeDeuda(data.deudas), tx.archivarConDeuda].join(" ") : undefined;
    return (
      <div className="gm-salidas">
        <Confirmar {...comun} pregunta={detalle ? tge.archivar : tge.archivarConfirma} detalle={detalle} otra={detalle ? saldar : undefined} accion={tge.archivar} onConfirm={() => onHacer({ tipo: "archivar" })} />
      </div>
    );
  }
  if (pregunta === "salir") {
    return (
      <div className="gm-salidas">
        <Confirmar {...comun} pregunta={aviso ? tge.salir : tge.salirConfirma} detalle={aviso ?? undefined} otra={aviso ? saldar : undefined} accion={tge.salir} onConfirm={() => onHacer({ tipo: "salir" })} />
      </div>
    );
  }
  if (pregunta === "ceder" && heredero) {
    return (
      <div className="gm-salidas">
        <Confirmar {...comun} pregunta={tx.ceder} detalle={[...frasesDeDeuda(mias(data.deudas)), tx.cederConfirma(who(heredero.nombre))].join(" ")} otra={aviso ? saldar : undefined} accion={tx.ceder} onConfirm={() => onHacer({ tipo: "ceder", clave: heredero.clave })}>
          <ElegirPersona titulo={tx.elegirHeredero} nombre="heredero" personas={herederos.map((h) => ({ clave: h.clave, nombre: who(h.nombre) }))} valor={heredero.clave} onChange={setClave} />
        </Confirmar>
      </div>
    );
  }
  if (pregunta === "eliminar") {
    return (
      <div className="gm-salidas">
        {eliminar === "bloqueado" ? (
          <Confirmar {...comun} pregunta={tx.eliminarBloqueado} detalle={mejor ?? undefined} accion={tx.verSaldos} inocua onConfirm={ir.saldos} />
        ) : (
          <Confirmar {...comun} pregunta={tx.eliminarConfirma} detalle={tx.eliminarCuerpo} accion={tx.eliminarGrupo} onConfirm={() => onHacer({ tipo: "eliminar" })} />
        )}
      </div>
    );
  }
  const boton = (texto: string, clase: string, onClick: () => void) => (
    <button className={clase} type="button" disabled={ocupado} onClick={onClick}>
      {texto}
    </button>
  );
  return (
    <div className="gm-salidas">
      {data.soyAdmin ? (data.archivado ? boton(tge.desarchivar, "btn-s", () => onHacer({ tipo: "archivar" })) : boton(tge.archivar, "btn-s", () => setPregunta("archivar"))) : null}
      {salir ? boton(tge.salir, "btn-s danger", () => setPregunta(salir)) : null}
      {eliminar ? boton(tx.eliminarGrupo, "btn-s danger", () => setPregunta("eliminar")) : null}
    </div>
  );
}

// ─── El menú de un miembro ──────────────────────────────────────────────────────────────────────────────────────

export type AccionDeMiembro = "saldo" | "hacerAdmin" | "quitarAdmin" | "quitar";

/** Lo que un administrador puede hacer con otra persona. A quien creó el grupo no se le cambia el rol ni se le quita. */
export function accionesDeMiembro(m: Pick<Miembro, "rol" | "esTu" | "dueno">): AccionDeMiembro[] {
  if (m.esTu) return [];
  if (m.dueno || m.rol === "owner") return ["saldo"];
  return ["saldo", m.rol === "admin" ? "quitarAdmin" : "hacerAdmin", "quitar"];
}

const DE_MIEMBRO: Record<AccionDeMiembro, OpcionDeMenu<AccionDeMiembro>> = {
  saldo: { id: "saldo", texto: tx.saldoInicial, icono: <HandCoins size={18} aria-hidden={true} focusable={false} /> },
  hacerAdmin: { id: "hacerAdmin", texto: tx.hacerAdmin, icono: <Shield size={18} aria-hidden={true} focusable={false} /> },
  quitarAdmin: { id: "quitarAdmin", texto: tx.quitarAdmin, icono: <ShieldOff size={18} aria-hidden={true} focusable={false} /> },
  quitar: { id: "quitar", texto: tx.quitar, icono: <UserMinus size={18} aria-hidden={true} focusable={false} /> },
};

export function MenuDeMiembro({ m, disabled, onElegir }: { m: Miembro; disabled: boolean; onElegir: (a: AccionDeMiembro) => void }) {
  const boton = useRef<HTMLButtonElement>(null);
  const [abierto, setAbierto] = useState(false);
  const acciones = accionesDeMiembro(m);
  if (acciones.length === 0) return null;
  const etiqueta = `${tx.acciones}: ${who(m.nombre)}`;
  return (
    <>
      <button ref={boton} className="ib" type="button" disabled={disabled} aria-haspopup="menu" aria-expanded={abierto} aria-label={etiqueta} title={tx.acciones} onClick={() => setAbierto(!abierto)}>
        <Ellipsis size={18} aria-hidden={true} focusable={false} />
      </button>
      {abierto && boton.current ? <MenuFlotante etiqueta={etiqueta} opciones={acciones.map((a) => DE_MIEMBRO[a])} desde={boton.current} onElegir={onElegir} onCerrar={() => setAbierto(false)} /> : null}
    </>
  );
}

// ─── Saldos iniciales ───────────────────────────────────────────────────────────────────────────────────────────

export interface SaldoInicial {
  id: string;
  debe: string;
  aQuien: string;
  importe: number;
  divisa: string;
  fecha: string | null;
  descripcion: string;
}

/** Un gasto que es un saldo inicial, por sus dos personas: a quien se le debe es quien «pagó». `null` si le falta una. */
export function saldoDe(g: Gasto): SaldoInicial | null {
  const debe = g.saldoInicial ? g.partes.find((p) => p.clave && p.clave !== g.pagadoPorClave && p.importe > 0)?.clave : undefined;
  return debe && g.pagadoPorClave ? { id: g.id, debe, aQuien: g.pagadoPorClave, importe: g.importe, divisa: g.divisa, fecha: g.fecha, descripcion: g.descripcion } : null;
}
export const saldosIniciales = (data: Pick<GrupoDetalle, "gastos">): SaldoInicial[] => data.gastos.flatMap((g) => saldoDe(g) ?? []);

/** Los que ya hay entre esas dos personas en esa moneda, en cualquier sentido: uno nuevo los reemplaza. */
export function losQueReemplaza(saldos: readonly SaldoInicial[], nuevo: Pick<SaldoInicial, "id" | "debe" | "aQuien" | "divisa">): SaldoInicial[] {
  return saldos.filter((s) => s.id !== nuevo.id && s.divisa === nuevo.divisa && ((s.debe === nuevo.debe && s.aQuien === nuevo.aQuien) || (s.debe === nuevo.aQuien && s.aQuien === nuevo.debe)));
}

/** Con un pago confirmado de cualquiera de los dos, lo que ya hay no se toca: el nuevo va aparte y no se pregunta (`setOpeningBalance`). */
export function conPagoConfirmado(data: Pick<GrupoDetalle, "miembros" | "pagos">, claves: readonly string[]): boolean {
  const nombres = new Set(data.miembros.filter((m) => claves.includes(m.clave)).map((m) => m.nombre));
  return data.pagos.some((p) => p.confirmado && (nombres.has(p.de) || nombres.has(p.a)));
}

/** Qué abre «Saldo inicial» desde una persona: el suyo si tiene uno solo; si no, uno nuevo con ella debiendo. */
export function saldoDeMiembro(saldos: readonly SaldoInicial[], clave: string): { id: string } | { debe: string } {
  const suyos = saldos.filter((s) => s.debe === clave || s.aQuien === clave);
  return suyos.length === 1 ? { id: suyos[0]!.id } : { debe: clave };
}

/** Los saldos iniciales los pone y los cambia cualquier administrador, con el grupo sin archivar. */
export const gestionaSaldos = (data: Pick<GrupoDetalle, "puedeGestionar" | "soyAdmin" | "archivado">): boolean => !!data.puedeGestionar && !!data.soyAdmin && !data.archivado;

const nombreEn = (data: Pick<GrupoDetalle, "miembros" | "salieron">, clave: string) => who([...data.miembros, ...data.salieron].find((m) => m.clave === clave)?.nombre ?? "");

/** La tarjeta de la pestaña Saldos. Quien no administra la ve solo si hay alguno. */
export function SaldosIniciales({ data, onAbrir, onNuevo }: { data: GrupoDetalle; onAbrir: (id: string) => void; onNuevo: () => void }) {
  const saldos = saldosIniciales(data);
  const gestiona = gestionaSaldos(data);
  if (saldos.length === 0 && !gestiona) return null;
  return (
    <section className="cd gm-sec">
      <h2>{tx.saldosIniciales}</h2>
      {saldos.length === 0 ? <p className="gru-nota">{tx.sinSaldos}</p> : null}
      {saldos.map((s) => {
        const texto = (
          <>
            <span className="t">
              <b>{tx.saldoFila(nombreEn(data, s.debe), nombreEn(data, s.aQuien))}</b>
              <span>{dayLabel(diaDe(s.fecha))}</span>
            </span>
            <MontoCompleto importe={s.importe} divisa={s.divisa} className="amt" />
          </>
        );
        return (
          <button key={s.id} className="row gad-saldo" type="button" aria-haspopup="dialog" onClick={() => onAbrir(s.id)}>
            {texto}
          </button>
        );
      })}
      {gestiona ? (
        <div className="gad-pie">
          <button className="btn-s" type="button" aria-haspopup="dialog" onClick={onNuevo}>
            {tx.anadirSaldo}
          </button>
        </div>
      ) : null}
    </section>
  );
}

/** Tras aprobar a alguien, como en la app: si ya debía algo, se apunta ahora. */
export function YaDebia({ nombre, onSi, onNo }: { nombre: string; onSi: () => void; onNo: () => void }) {
  return (
    <div className="gm-conf gad-ya" role="group" aria-label={tx.yaDebiaTitulo(nombre)}>
      <p className="gm-conf-q" role="status">
        <b>{tx.yaDebiaTitulo(nombre)}</b>
        <span>{tx.yaDebiaCuerpo}</span>
      </p>
      <div className="gm-conf-b">
        <button className="btn-s" type="button" onClick={onNo}>
          {tx.yaDebiaNo}
        </button>
        <button className="btn-p" type="button" onClick={onSi}>
          {tx.yaDebiaSi}
        </button>
      </div>
    </div>
  );
}

/** Añadir o cambiar un saldo inicial: quién debe, a quién, cuánto y desde cuándo. `onViejo`: lo que se ve ya no es lo que hay. */
export function SaldoInicialHoja({ data, saldo, debe: deEntrada = "", onClose, onDone, onViejo }: { data: GrupoDetalle; saldo?: SaldoInicial; debe?: string; onClose: () => void; onDone: (msg: string) => void; onViejo: () => void }) {
  const nuevoId = useOnceId();
  const id = saldo?.id ?? nuevoId;
  const diaOriginal = diaDe(saldo?.fecha ?? null) ?? todayKey();
  const [debe, setDebe] = useState(saldo?.debe ?? deEntrada);
  const [aQuien, setAQuien] = useState(saldo?.aQuien ?? "");
  const [importe, setImporte] = useState(saldo ? saldo.importe.toFixed(2) : "");
  const [divisa, setDivisa] = useState(saldo?.divisa ?? data.divisa ?? data.divisas[0] ?? "PEN");
  const [fecha, setFecha] = useState(diaOriginal);
  const [reemplaza, setReemplaza] = useState<SaldoInicial[] | null>(null);
  /** El servidor dijo que ya hay otro: la próxima vez se pregunta siempre. */
  const [repetido, setRepetido] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const campo = useRef<HTMLInputElement>(null);
  const viva = useHojaViva();
  const n = importeValido(importe);
  const cambia = (f: () => void) => {
    f();
    setError(null);
    setReemplaza(null);
  };

  const enviar = async (reemplazados: readonly SaldoInicial[]) => {
    if (n === null) return;
    setSending(true);
    setError(null);
    const cuerpo = {
      grupo: data.id,
      id,
      debe,
      aQuien,
      importe: n,
      divisa,
      fecha: saldo?.fecha && fecha === diaOriginal ? saldo.fecha : instantFor(fecha),
      descripcion: saldo?.descripcion || tx.saldoInicial,
      ...(saldo ? { edita: true } : {}),
      ...(reemplazados.length > 0 ? { reemplaza: reemplazados.map((s) => s.id) } : {}),
    };
    await enviarDesdeHoja({
      viva,
      titulo: tx.saldoInicial,
      detalle: `${tx.saldoFila(nombreEn(data, debe), nombreEn(data, aQuien))} · ${moneyCompleto(n, divisa)}`,
      enviar: async () => {
        await postJson("/api/grupos/saldo-inicial", cuerpo);
        onDone(tx.saldoGuardado);
      },
      alFallar: (err) => {
        setReemplaza(null);
        setError(textoDeError(err));
        // Alguien puso otro entre los dos mientras tanto: se trae, y al guardar otra vez se pregunta.
        if (err instanceof ApiError && err.body.motivo === "saldo_repetido") {
          setRepetido(true);
          onViejo();
        }
      },
      textoDe: textoDeError,
      hecho: tx.saldoGuardado,
    });
    setSending(false);
  };

  const guardar = () => {
    if (!debe) return setError(tx.faltaDeudor);
    if (!aQuien) return setError(tx.faltaAcreedor);
    if (debe === aQuien) return setError(tx.dosPersonas);
    if (n === null) return setError(t.grp.errores.importe!);
    if (fecha > todayKey()) return setError(t.grp.errores.fecha ?? t.grp.errores.otro!);
    const otros = losQueReemplaza(saldosIniciales(data), { id, debe, aQuien, divisa });
    if (otros.length > 0 && (saldo || repetido || !conPagoConfirmado(data, [debe, aQuien]))) return setReemplaza(otros);
    void enviar([]);
  };

  const persona = (rotulo: string, valor: string, poner: (v: string) => void) => (
    <label className="fld">
      <span>{rotulo}</span>
      <select value={valor} onChange={(e) => cambia(() => poner(e.target.value))}>
        {valor === "" ? <option value="">—</option> : null}
        {data.miembros.map((m) => (
          <option key={m.clave} value={m.clave}>
            {m.esTu ? `${who(m.nombre)} (${t.grp.tu})` : who(m.nombre)}
          </option>
        ))}
        {/* Alguien que ya salió sigue en el saldo que se está cambiando. */}
        {valor !== "" && !data.miembros.some((m) => m.clave === valor) ? <option value={valor}>{nombreEn(data, valor)}</option> : null}
      </select>
    </label>
  );

  return (
    <Sheet title={tx.saldoInicial} onClose={onClose} onSubmit={guardar} inicial={campo}>
      <p className="gru-nota">{tx.saldoAyuda}</p>
      <AmountField divisa={divisa} divisas={monedasPara(data.divisas.includes(divisa) ? data.divisas : [...data.divisas, divisa])} setDivisa={(v) => cambia(() => setDivisa(v))} value={importe} onChange={(v) => cambia(() => setImporte(v))} inputRef={campo} />
      {persona(tx.quienDebe, debe, setDebe)}
      {persona(tx.aQuien, aQuien, setAQuien)}
      <label className="fld">
        <span>{t.app.fecha}</span>
        <input type="date" value={fecha} max={todayKey()} onChange={(e) => cambia(() => setFecha(e.target.value))} required />
      </label>
      <Fallo texto={error} />
      {reemplaza ? (
        <Confirmar
          pregunta={tx.reemplazarTitulo(nombreEn(data, debe), nombreEn(data, aQuien))}
          detalle={tx.reemplazarCuerpo(reemplaza.map((s) => `${tx.saldoFila(nombreEn(data, s.debe), nombreEn(data, s.aQuien))} · ${moneyCompleto(s.importe, s.divisa)}`).join("; "))}
          accion={tx.reemplazar}
          ocupado={sending}
          onCancel={() => setReemplaza(null)}
          onConfirm={() => void enviar(reemplaza)}
        />
      ) : (
        <button className="btn-p" type="submit" disabled={sending}>
          {sending ? t.grp.guardando : t.app.guardar}
        </button>
      )}
    </Sheet>
  );
}

/** Editar y Eliminar al pie del detalle de un saldo inicial. Quien no administra lee quién puede. */
export function AccionesDeSaldo({ data, id, onEditar, onEliminado }: { data: Pick<GrupoDetalle, "id"> & Partial<Pick<GrupoDetalle, "puedeGestionar" | "soyAdmin" | "archivado">>; id: string; onEditar: () => void; onEliminado: (msg: string) => void }) {
  const [pregunta, setPregunta] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const viva = useHojaViva();
  if (!data.puedeGestionar || data.archivado) return null;
  if (!data.soyAdmin) return <p className="note-y">{tx.saldoSoloAdmin}</p>;
  const eliminar = async () => {
    setSending(true);
    setError(null);
    await enviarDesdeHoja({
      viva,
      titulo: tx.eliminarSaldo,
      enviar: async () => {
        await postJson("/api/grupos/saldo-inicial-borrar", { grupo: data.id, id });
        onEliminado(tx.saldoEliminado);
      },
      alFallar: (err) => {
        setPregunta(false);
        setError(textoDeError(err));
      },
      textoDe: textoDeError,
      hecho: tx.saldoEliminado,
    });
    setSending(false);
  };
  return (
    <div className="gm-acciones">
      <Fallo texto={error} />
      {pregunta ? (
        <Confirmar pregunta={tx.eliminarSaldo} detalle={tge.eliminarGastoMensaje} accion={tge.eliminar} ocupado={sending} onCancel={() => setPregunta(false)} onConfirm={() => void eliminar()} />
      ) : (
        <div className="gm-conf-b">
          <button className="btn-s danger" type="button" onClick={() => setPregunta(true)}>
            <Trash2 size={15} aria-hidden={true} focusable={false} />
            {tge.eliminar}
          </button>
          <button className="btn-s" type="button" onClick={onEditar}>
            {tge.editar}
          </button>
        </div>
      )}
    </div>
  );
}
