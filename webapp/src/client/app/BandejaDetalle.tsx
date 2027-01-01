/**
 * Un pendiente (o un archivado) de la Bandeja: de dónde llegó (y, si se unió, por dónde más), sus etiquetas y, si es de un
 * grupo, el grupo y quién lo registró. Lo que llegó tal cual (la evidencia) sale al tocar el origen, y la confianza, solo la que
 * baja del 70 %, como en la app. Por encima de 1.120 px va al costado de la lista; hasta ahí, en una hoja.
 *
 * Un pendiente se completa aquí mismo (`EditorBorrador`): Gasto o Ingreso, monto, fecha, cuenta, categoría y descripción.
 * «Guardar» lo pasa a tus registros al momento, «Dejar para después» lo deja corregido en la Bandeja de todos tus aparatos
 * y «Descartar» guarda lo corregido y lo manda a Archivados; la Bandeja ofrece «Deshacer». Mientras la nube no sepa devolverlo
 * (`web9_01`), pide un segundo toque. Al que llegó sin categoría o sin cuenta, la Gota le propone las que ya usaste con ese nombre.
 * Un gasto con tarjeta de crédito se puede pasar a cuotas (`BandejaCuotas.tsx`), y «Guardar y hacer recurrente» abre después el
 * pago planificado relleno. También se guarda como transferencia entre dos cuentas y se lleva a un
 * grupo con «Compartido» (`BandejaCompartir.tsx`). Los de un grupo se completan con su hoja (`BandejaGrupo.tsx`)
 * y el de un pago que se comparte se apunta en el grupo (`BandejaPagoDeGrupo.tsx`).
 *
 * Si ya hay un registro parecido a lo que se va a guardar, el Worker no lo guarda y aquí se pregunta. Un pendiente unido se
 * puede separar, y en Archivados: ver su registro, volver a pendientes y eliminar para siempre (YAL-821).
 *
 * También exporta lo que la lista comparte con el detalle: el nombre del origen, lo que falta y el círculo de la fila.
 */
import { NOTA_MAX } from "../../worker/topes";
import { useEffect, useState, type ReactNode } from "react";
import {
  AudioLines,
  CalendarClock,
  Camera,
  Check,
  ChevronDown,
  CreditCard,
  FileText,
  EyeOff,
  Globe,
  Image,
  Inbox,
  Landmark,
  Mail,
  Mic,
  PencilLine,
  Repeat,
  Sparkles,
  Users,
  Split,
  Zap,
  type LucideIcon,
} from "lucide-react";
import type { Borrador, Falta, Origen, YaRegistrado } from "../../worker/lecturas/bandeja";
import { deArea } from "../i18n/areas/comun";
import { MARCAS, TEXTOS, type TextosBandeja } from "../i18n/areas/bandeja";
import { tApuntar } from "../i18n/areas/apuntar";
import { tCompartido as tco } from "../i18n/areas/compartido";
import { tBandejaGrupos as tg } from "../i18n/areas/bandeja-grupos";
import { tAjustes } from "../i18n/areas/ajustes";
import { tCuentas } from "../i18n/areas/cuentas";
import { tRegistros } from "../i18n/areas/registros";
import { tDevolucion } from "../i18n/areas/devoluciones-e";
import { lang, texts } from "../i18n";
import { dayLabel, moneyCompleto, shortDate, todayKey } from "./format";
import { usePreferencias } from "./preferencias";
import { importeALaVista } from "./soloGastos";
import { MontoCompleto } from "./Monto";
import { simboloPorNombre, type Simbolo } from "./categorias";
import { alCerrarSesion, aprobarBorrador, otraParteDe, transferirBorrador, type OpcionesRegistros, type OtraParte, descartarBorrador, devolverBorrador, editarBorrador, eliminarBorrador, getJson, guardarDigitos, motivoDeEscritura, parecidoDe, separarBorrador, type AprobacionBorrador, type Categoria, type Cuenta, type Movimiento } from "./api";
import type { FilaParaSugerir } from "./apuntar/sugerencias";
import { useDevolucion } from "./apuntar/ElegirGasto";
import { aprobacionDe, busquedasPara, cambiosDe, confianzaBaja, cuentaHabitual, editableEnLaWeb, etiquetasCambiadas, gruposDe, hayCambios, importeDe, proponer, saleDeSuCuenta, seApuntaEnSuGrupo, sePuedeCompartir, sigueSugerido, subValida, transferenciaDe, valoresDe, type Edicion, type Valores } from "./bandejaMotor";
import { HojaCuotas, textoCuotas } from "./BandejaCuotas";
import { tituloDe } from "./BandejaPiezas";
import { CompletarDeGrupo } from "./BandejaGrupo";
import { ApuntarPendienteDeGrupo } from "./BandejaPagoDeGrupo";
import { BotonCompartido, CompartirPendiente } from "./BandejaCompartir";
import { esNecesidad, SelectorNecesidad } from "./apuntar/edicion";
import { SelectorEtiquetas } from "./apuntar/SelectorEtiquetas";
import { importeDeLaCuenta } from "./importe";
import { GotaDice } from "./mascota/GotaDice";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import "./apuntar/apuntar.css";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide } from "./simbolos";

export { importeDe } from "./bandejaMotor";

const t = texts();
const tb = deArea(TEXTOS);

/** El nombre del origen, como la fila de la Bandeja del iPhone (`InboxDraft.sourceDisplayName`). */
export function nombreDeOrigen(o: Origen, textos: TextosBandeja = tb): string {
  switch (o.tipo) {
    case "web":
      return t.app.origen.web ?? "Yala web";
    case "ia":
      return o.nombre ?? textos.origen.aiConnector;
    case "aviso":
      if (!o.entendido) return textos.avisoNoEntendido;
      return o.banco ? textos.avisoBanco(o.banco) : textos.avisoBancoOtro;
    case "desconocido":
      // Un origen que esta web aún no conoce: el nombre genérico de la app, nunca «Manual».
      return textos.origen.automation;
    case "applePay":
    case "siri":
      return MARCAS[o.tipo];
    default:
      return textos.origen[o.tipo];
  }
}

/** «Falta: Cuenta, Categoría», o `null` si no falta nada. */
export function textoFalta(falta: readonly Falta[], textos: TextosBandeja = tb): string | null {
  if (!falta.length) return null;
  const nombre: Record<Falta, string> = { cuenta: textos.cuenta, categoria: textos.categoria, monto: textos.monto };
  return `${textos.faltaLabel} ${falta.map((f) => nombre[f]).join(", ")}`;
}

/** «Llegó por Apple Pay, Correo», para un pendiente unido. */
export function textoUnido(b: Borrador): string | null {
  return b.unidoCon ? tb.llegoPor(b.unidoCon.map((f) => nombreDeOrigen(f.origen)).join(", ")) : null;
}

/** El nombre de la categoría elegida aquí y sin guardar, o la que trae el borrador. */
export function categoriaDe(b: Borrador, cats: readonly Categoria[] | null, ed?: Edicion): string | null {
  if (ed?.sub === undefined) return b.categoria;
  for (const c of cats ?? []) for (const s of c.subcategorias) if (s.id.toLowerCase() === ed.sub) return s.nombre;
  return null;
}

/** El ícono y el color de la fila: los de su subcategoría si la nube deja leerlos; si no, por el nombre. */
export function simboloDe(b: Borrador, cats: readonly Categoria[] | null, ed?: Edicion): Simbolo {
  if (ed?.sub !== undefined) return simboloPorNombre(cats, categoriaDe(b, cats, ed), { primero: "subcategoria" });
  const porNombre = simboloPorNombre(cats, b.categoria, { primero: "subcategoria" });
  if (!b.icono && !b.color) return porNombre;
  const sf = b.icono ?? porNombre.sf;
  return {
    sf,
    Icono: b.icono ? iconoLucide(sf) : porNombre.Icono,
    color: colorSeguro(b.color, porNombre.color ?? COLOR_POR_DEFECTO),
  };
}

export function Circulo({ sim }: { sim: Simbolo }) {
  return (
    <span className="circ" style={{ background: sim.color }} aria-hidden="true">
      <sim.Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
    </span>
  );
}

/** «Ya registrado el 15 dic» y su resumen para lectores de pantalla («Wong · S/ 89.90 · 15 dic»), como la fila del iPhone. */
export function textoYaRegistrado(b: Borrador): { corto: string; largo: string } | null {
  const y = b.yaRegistrado;
  if (!y) return null;
  return { corto: tb.yaRegistrado(diaDe(y)), largo: tb.yaRegistradoA11y(resumenDe(y)) };
}
// Mediodía local: el día de calendario tal cual, sin que la zona lo corra al día anterior.
const diaDe = (y: YaRegistrado) => shortDate(`${y.dia}T12:00:00`);
const resumenDe = (y: YaRegistrado) => [y.nota, moneyCompleto(Math.abs(y.importe), y.divisa), diaDe(y)].filter(Boolean).join(" · ");

/** «Antes S/ 42.00 estimado», en el pendiente de un pago que ya trae el cargo de verdad. */
export function textoAntes(b: Borrador): string | null {
  return b.pago?.antes == null ? null : tb.antesEstimado(moneyCompleto(Math.abs(b.pago.antes), b.divisa));
}

export function porcentaje(v: number | null): string | null {
  if (v == null) return null;
  // La app guarda la confianza de 0 a 1 (`confidenceAmount`); se enseña como en su fila, en entero.
  const p = v <= 1 ? Math.round(v * 100) : Math.round(v);
  return `${Math.max(0, Math.min(100, p))} %`;
}

function Dato({ etiqueta, children }: { etiqueta: string; children: React.ReactNode }) {
  return (
    <div className="bd-dato">
      <dt>{etiqueta}</dt>
      <dd>{children}</dd>
    </div>
  );
}

/** El texto de por qué no se guardó, con los casos propios de la Bandeja. */
export function textoDeFallo(err: unknown): string {
  const m = motivoDeEscritura(err);
  if (m === "conflicto") return tb.yaResuelto;
  if (m === "no_existe") return tb.yaNoEsta;
  if (m === "cambio") return tAjustes.eliminar.cambio;
  if (m === "campo:fecha") return tb.fechaHasta;
  if (m === "campo:devolucion_de") return tDevolucion.fallo;
  const clave = (m.startsWith("campo:") ? m.slice(6) : m) as keyof typeof tApuntar.noGuardado;
  return tApuntar.noGuardado[clave] ?? tApuntar.noGuardado.otro;
}

/** El que ya no está pendiente (lo resolvió otro aparato o ya no existe): la lista se recarga y el detalle se cierra. */
function yaNoPendiente(err: unknown): boolean {
  const m = motivoDeEscritura(err);
  return m === "conflicto" || m === "no_existe";
}

/** Lo que se ve de un origen, en la cabecera del detalle y en el vacío. */
export const ICONO_DE_ORIGEN: Record<Origen["tipo"], LucideIcon> = {
  voice: Mic,
  receiptPhoto: Camera,
  screenshotList: Image,
  screenshotSingle: Image,
  emailAlert: Mail,
  scheduledPayment: CalendarClock,
  subscription: CalendarClock,
  applePay: CreditCard,
  automation: Zap,
  siri: AudioLines,
  groupExpense: Users,
  groupSettlement: Users,
  manual: PencilLine,
  groupScheduledExpense: Users,
  aiConnector: Sparkles,
  bankStatement: FileText,
  web: Globe,
  ia: Sparkles,
  aviso: Landmark,
  desconocido: Inbox,
};

/** Lo que la Bandeja necesita saber de lo que se acaba de hacer. */
export interface Hecho {
  /** Guardado: su registro, para «Ver registro». */
  registro?: string;
  /** Se pidió «Guardar y hacer recurrente». */
  recurrente?: boolean;
  /** Se descartó: se ofrece «Deshacer». */
  descartado?: boolean;
}

export function BandejaDetalle({
  b,
  cats,
  cuentas = null,
  conGrupos = false,
  sePuedeDevolver = false,
  sinNumero,
  edicion,
  onEdicion,
  onHecho,
  onSeparado,
  onArchivo,
  onVerRegistro,
  onQuitar,
  cerrar,
}: {
  b: Borrador;
  cats: readonly Categoria[] | null;
  /** Las cuentas para elegir; `null`: aún no llegaron. */
  cuentas?: readonly Cuenta[] | null;
  /** La nube ya sabe guardar transferencias y llevar un pendiente a un grupo (`web9_11`). */
  conGrupos?: boolean;
  /** La nube ya sabe devolver uno descartado: descartar no pregunta. */
  sePuedeDevolver?: boolean;
  /** ¿Esa cuenta no tiene número? Sin saberlo no se ofrece guardar los dígitos del aviso. */
  sinNumero?: (cuenta: string) => boolean;
  /** Lo corregido y sin guardar. Lo guarda la Bandeja: pasar a otro borrador no lo pierde. */
  edicion?: Edicion;
  onEdicion?: (cambio: Edicion) => void;
  /** Tras escribir: el aviso y si ya no está pendiente. Sin él, el detalle es solo de lectura. */
  onHecho?: (mensaje: string, resuelto: boolean, hecho?: Hecho) => void;
  /** Tras separar uno unido: los que quedan. Sin él, no se ofrece. */
  onSeparado?: (separados: readonly { id: string; importe: number | null }[]) => void;
  /** Tras devolver o eliminar uno de Archivados. Sin él, no se ofrecen. */
  onArchivo?: (mensaje: string) => void;
  onVerRegistro?: (id: string) => void;
  /** «Quitar de aquí», solo si su grupo no te llega a la web. */
  onQuitar?: () => void;
  /** El botón de cerrar, cuando el detalle va en una hoja. */
  cerrar?: ReactNode;
}) {
  const { soloGastos } = usePreferencias();
  const editable = !!onHecho && !!onEdicion && editableEnLaWeb(b);
  const catalogo = useEtiquetas(editable);
  const hoy = todayKey();
  const v = { ...valoresDe(b, hoy), ...(editable ? edicion : undefined) };
  // El importe de arriba es el que se guardará: sigue a lo escrito.
  const escrito = editable ? importeDeLaCuenta(v.importe) : null;
  const n = escrito == null ? importeDe(b.amount) : (v.tipo === "transferencia" ? !saleDeSuCuenta(b) : v.tipo === "ingreso") ? escrito : -escrito;
  const completar = !!onHecho && !b.estado && !!b.completar;
  const apuntar = !!onHecho && seApuntaEnSuGrupo(b);
  const unido = textoUnido(b);
  const ya = textoYaRegistrado(b);
  const antes = textoAntes(b);
  const confianzas = (
    [
      [tb.monto, b.confianza.monto],
      [tb.fecha, b.confianza.fecha],
      [tb.comercio, b.confianza.comercio],
      [tb.categoria, b.confianza.categoria],
    ] as const
  )
    // Como la app: solo se avisa de lo poco seguro, y mientras se pueda corregir.
    .filter(([, x]) => !b.estado && confianzaBaja(x))
    .map(([k, x]) => [k, porcentaje(x)] as const)
    .filter(([, x]) => x != null);
  const grupo = b.grupo;
  // «Lo registró Lucía en Viaje a Cusco» si llegó de otro miembro (`InboxDraft.originReason`); si no, el nombre del grupo.
  const lineaGrupo =
    grupo?.quien && grupo.nombre && grupo.motivo === "groups.bridge.draftReasonRemoteCreate" ? tb.registroDe(grupo.quien, grupo.nombre) : (grupo?.nombre ?? null);
  const titulo = tituloDe(b, v.nota.trim());
  // La evidencia de la web, de tu IA y de un aviso es solo el nombre del origen, que ya está arriba.
  const evidencia = b.origen.tipo !== "web" && b.origen.tipo !== "ia" && b.origen.tipo !== "aviso" ? b.evidence : null;
  const [verEvidencia, setVerEvidencia] = useState<string | null>(null);
  const abierta = verEvidencia === b.sync_id;
  const IconoOrigen = ICONO_DE_ORIGEN[b.origen.tipo];
  const datos = [
    !editable && b.cuenta ? <Dato key="cuenta" etiqueta={tb.cuenta}>{b.cuenta}</Dato> : null,
    !editable && b.categoria ? <Dato key="categoria" etiqueta={tb.categoria}>{b.categoria}</Dato> : null,
    // Sin fecha, `dia` es el de llegada: sirve para ordenar la lista, pero no es la fecha del gasto.
    !editable && b.date && b.dia ? <Dato key="fecha" etiqueta={tb.fecha}>{dayLabel(b.dia)}</Dato> : null,
    !editable && b.etiquetas.length ? <Dato key="etiquetas" etiqueta={tb.etiquetas}>{b.etiquetas.join(", ")}</Dato> : null,
    lineaGrupo ? <Dato key="grupo" etiqueta={tb.grupo}>{lineaGrupo}</Dato> : null,
  ].filter(Boolean);

  return (
    <section className="bd" aria-labelledby="bd-titulo">
      <header className="bd-h">
        {evidencia ? (
          <h2>
            <button className="bd-origen-b" type="button" aria-expanded={abierta} aria-controls={`bd-llego-${b.sync_id}`} title={tb.loQueLlego} onClick={() => setVerEvidencia(abierta ? null : b.sync_id)}>
              {nombreDeOrigen(b.origen)}
              <ChevronDown aria-hidden={true} focusable={false} />
            </button>
          </h2>
        ) : (
          <h2>{nombreDeOrigen(b.origen)}</h2>
        )}
        {b.estado ? <span className="bd-estado">{b.estado === "guardado" ? tb.guardado : tb.descartado}</span> : null}
        {cerrar ?? <IconoOrigen className="bd-origen" aria-hidden={true} focusable={false} />}
      </header>
      {evidencia && abierta ? (
        <div className="bd-bloque" id={`bd-llego-${b.sync_id}`}>
          <h4>{tb.loQueLlego}</h4>
          <p className="bd-evidencia">{evidencia}</p>
        </div>
      ) : null}
      <div className="bd-cab">
        <Circulo sim={simboloDe(b, cats, editable ? edicion : undefined)} />
        <h3 id="bd-titulo">{titulo}</h3>
        {n == null ? <span className="bd-sinmonto">{tb.sinMonto}</span> : <MontoCompleto {...importeALaVista(n, soloGastos)} divisa={b.divisa} className={`amt monto grande${n > 0 ? " in" : ""}`} />}
        {sigueSugerido(b, edicion, hoy) ? (
          <p className="bd-linea band-suger">
            <Sparkles aria-hidden={true} focusable={false} />
            {tb.sugeridoIA}
          </p>
        ) : null}
        {b.cuotas && !editable ? <p className="bd-linea">{tb.enCuotas(b.cuotas)}</p> : null}
        {antes ? <p className="bd-linea">{antes}</p> : null}
        {unido ? <p className="bd-linea">{unido}</p> : null}
        {ya ? (
          <p className="bd-ya" aria-label={ya.largo}>
            {ya.corto}
          </p>
        ) : null}
      </div>

      {editable ? (
        <EditorBorrador key={b.sync_id} b={b} v={v} edicion={edicion} cats={cats} cuentas={cuentas} catalogo={catalogo} conGrupos={conGrupos} sePuedeDevolver={sePuedeDevolver} sinNumero={sinNumero} onEdicion={onEdicion} onHecho={onHecho} />
      ) : null}
      {completar ? <CompletarDeGrupo key={b.sync_id} b={b} cats={cats} cuentas={cuentas} textoDeFallo={textoDeFallo} onHecho={onHecho} /> : null}

      {datos.length ? <dl className="bd-datos">{datos}</dl> : null}

      {confianzas.length ? (
        <div className="bd-bloque">
          <h4>{tb.confianza}</h4>
          <dl className="bd-datos">
            {confianzas.map(([k, x]) => (
              <Dato key={k} etiqueta={k}>
                {x}
              </Dato>
            ))}
          </dl>
        </div>
      ) : null}

      {editable && b.unidoCon && b.enlazado && onSeparado ? <Separar key={b.sync_id} b={b} onSeparado={onSeparado} /> : null}
      {b.archivo && onArchivo ? <Archivado key={b.sync_id} b={b} archivo={b.archivo} onArchivo={onArchivo} onVerRegistro={onVerRegistro} /> : null}

      {apuntar ? <ApuntarPendienteDeGrupo key={b.sync_id} b={b} onHecho={onHecho!} /> : null}
      {b.estado || editable || completar || apuntar ? null : <p className="bd-pista">{tb.soloLectura}</p>}
      {onQuitar ? (
        <div className="bd-quitar">
          <button className="btn-s" type="button" onClick={onQuitar} aria-describedby={`bd-quitar-${b.sync_id}`}>
            <EyeOff aria-hidden={true} focusable={false} />
            {tco.quitar}
          </button>
          <p className="bd-pista" id={`bd-quitar-${b.sync_id}`}>
            {tco.quitarNota}
          </p>
        </div>
      ) : null}
    </section>
  );
}

function Fallo({ texto }: { texto: string | null }) {
  return texto ? (
    <p className="err" role="alert">
      {texto}
    </p>
  ) : null;
}

/** «Separar»: cada fuente vuelve como un pendiente aparte. */
function Separar({ b, onSeparado }: { b: Borrador; onSeparado: (separados: readonly { id: string; importe: number | null }[]) => void }) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const separar = async () => {
    setOcupado(true);
    setError(null);
    try {
      onSeparado((await separarBorrador(b.sync_id)).separados);
    } catch (err) {
      setError(textoDeFallo(err));
      setOcupado(false);
    }
  };
  return (
    <div className="bd-bloque">
      <Fallo texto={error} />
      <div className="bd-separar">
        <p className="bd-pista">{tb.separarNota}</p>
        <button className="btn-s" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void separar()}>
          <Split aria-hidden={true} focusable={false} />
          {tb.separar}
        </button>
      </div>
    </div>
  );
}

/** Lo que se puede hacer con uno archivado, como en la app: ver su registro, devolverlo o eliminarlo para siempre. */
function Archivado({
  b,
  archivo,
  onArchivo,
  onVerRegistro,
}: {
  b: Borrador;
  archivo: NonNullable<Borrador["archivo"]>;
  onArchivo: (mensaje: string) => void;
  onVerRegistro?: (id: string) => void;
}) {
  const [ocupado, setOcupado] = useState(false);
  const [confirmando, setConfirmando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const { registro } = archivo;
  const correr = async (fn: (id: string) => Promise<unknown>, mensaje: string) => {
    setOcupado(true);
    setError(null);
    try {
      await fn(b.sync_id);
      onArchivo(mensaje);
    } catch (err) {
      if (yaNoPendiente(err)) onArchivo(textoDeFallo(err));
      else setError(textoDeFallo(err));
    } finally {
      setOcupado(false);
      setConfirmando(false);
    }
  };
  if (!registro && !archivo.devolver && !archivo.eliminar) return null;
  return (
    <div className="bd-bloque">
      <Fallo texto={error} />
      {confirmando ? (
        <div className="bd-acciones bd-largas" role="group" aria-label={tb.eliminarSiempre}>
          <span className="confirm-q">{tb.sinVuelta}</span>
          <button className="btn-s" type="button" autoFocus onClick={() => setConfirmando(false)}>
            {t.app.cancelar}
          </button>
          <button className="btn-s danger" type="button" disabled={ocupado} onClick={() => void correr(eliminarBorrador, tb.eliminados(1))}>
            {tb.eliminarSiempre}
          </button>
        </div>
      ) : (
        <div className="bd-acciones bd-largas">
          {registro && onVerRegistro ? (
            <button className="btn-p" type="button" onClick={() => onVerRegistro(registro)}>
              {tb.verRegistro}
            </button>
          ) : null}
          {archivo.devolver ? (
            <button className="btn-p" type="button" disabled={ocupado} onClick={() => void correr(devolverBorrador, tb.devueltos(1))}>
              {tb.volverAPendientes}
            </button>
          ) : null}
          {archivo.eliminar ? (
            <button className="btn-s danger" type="button" disabled={ocupado} onClick={() => setConfirmando(true)}>
              {tb.eliminarSiempre}
            </button>
          ) : null}
        </div>
      )}
    </div>
  );
}

/** Lo ya propuesto, por nombre y lado: volver a un borrador no lo pide otra vez. */
const propuestas = new Map<string, FilaParaSugerir[][]>();

interface Propuesta {
  categorias: { id: string; nombre: string }[];
  cuenta: { id: string; nombre: string } | null;
}
const NADA: Propuesta = { categorias: [], cuenta: null };

/** Las categorías y la cuenta que esta persona ya usó con ese nombre. Son una ayuda: si no llegan, se elige a mano. */
function usePropuestas(b: Borrador, v: Valores, cats: readonly Categoria[] | null, cuentas: readonly Cuenta[] | null, pedir: boolean): Propuesta {
  const textos = busquedasPara(b.note);
  const clave = textos.join("\n");
  const [, repintar] = useState(0);
  useEffect(() => {
    if (!pedir || !clave || propuestas.has(clave)) return;
    let vivo = true;
    void (async () => {
      const halladas: FilaParaSugerir[][] = [];
      try {
        for (const x of clave.split("\n")) {
          const { movimientos } = await getJson<{ movimientos: Movimiento[] }>(`/api/registros?nota=${encodeURIComponent(x)}&limite=200`);
          halladas.push(movimientos);
          if (movimientos.some((m) => m.subcategoria_id)) break;
        }
      } catch {
        return;
      }
      propuestas.set(clave, halladas);
      if (vivo) repintar((x) => x + 1);
    })();
    return () => {
      vivo = false;
    };
  }, [clave, pedir]);
  if (!pedir) return NADA;
  const halladas = propuestas.get(clave) ?? [];
  // La cuenta, solo con el nombre entero: la primera búsqueda.
  const cuenta = halladas[0] ? cuentaHabitual(halladas[0], b.note, cuentas) : null;
  for (const [i, filas] of halladas.entries()) {
    const categorias = proponer(filas, textos[i]!, v.tipo, cats);
    if (categorias.length) return { categorias, cuenta };
  }
  return { categorias: [], cuenta };
}

/** Lo guardado cambió: lo propuesto se vuelve a leer. */
export function olvidarPropuestas(): void {
  propuestas.clear();
}

/**
 * El formulario de un pendiente. Enseña lo que el borrador trae y lo corregido; «Guardar» manda lo que se ve y «Dejar para
 * después», solo lo que cambió. El importe va en positivo: el signo lo pone Gasto o Ingreso.
 */
/**
 * El gasto al que devuelve cada pendiente (YAL-930). Un pendiente no tiene dónde guardarlo: se recuerda aquí al pasar de uno a otro, y
 * se guarda al aprobarlo.
 */
const ELEGIDOS = new Map<string, string>();
alCerrarSesion(() => ELEGIDOS.clear());

/** Lo que se manda para guardarlo como devolución de `gasto`, que le pone la categoría; `null` si le falta algo. */
export function devolucionDe(b: Borrador, ed: Edicion | undefined, gasto: string, hoy: string): AprobacionBorrador | null {
  const ini = valoresDe(b, hoy);
  const v = { ...ini, ...ed };
  const importe = importeDeLaCuenta(v.importe);
  if (v.tipo !== "ingreso" || importe == null || !v.cuenta) return null;
  const nota = v.nota.trim();
  return {
    tipo: "ingreso",
    importe,
    cuenta: v.cuenta,
    devolucion_de: gasto,
    idioma: lang(),
    fecha: v.fecha || ini.fecha,
    ...(nota !== ini.nota ? { nota } : {}),
    ...(etiquetasCambiadas(v, ini) ? { etiquetas: [...v.etiquetas] } : {}),
  };
}

function EditorBorrador({
  b,
  v,
  edicion,
  cats,
  cuentas,
  catalogo,
  conGrupos,
  sePuedeDevolver,
  sinNumero,
  onEdicion,
  onHecho,
}: {
  b: Borrador;
  v: Valores;
  edicion: Edicion | undefined;
  cats: readonly Categoria[] | null;
  cuentas: readonly Cuenta[] | null;
  /** Tus etiquetas; `null`: aún no llegaron. */
  catalogo: OpcionesRegistros["etiquetas"] | null;
  conGrupos: boolean;
  sePuedeDevolver: boolean;
  sinNumero?: (cuenta: string) => boolean;
  onEdicion: (cambio: Edicion) => void;
  onHecho: (mensaje: string, resuelto: boolean, hecho?: Hecho) => void;
}) {
  const hoy = todayKey();
  const ini = valoresDe(b, hoy);
  const [ocupado, setOcupado] = useState<null | "aprobar" | "guardar" | "descartar">(null);
  const [error, setError] = useState<string | null>(null);
  const [confirmando, setConfirmando] = useState(false);
  /** Ya hay uno parecido a lo que se iba a guardar: se pregunta antes. */
  const [parecido, setParecido] = useState<YaRegistrado | null>(null);
  /** La otra parte de la transferencia también está en la Bandeja: se pregunta antes. */
  const [otraParte, setOtraParte] = useState<OtraParte | null>(null);
  /** Lo contestado a esa pregunta: el id de la otra parte o «distinta». */
  const [pareja, setPareja] = useState<string | undefined>(undefined);
  const [compartiendo, setCompartiendo] = useState(false);
  /** Se pidió «Guardar y hacer recurrente»: sigue valiendo si antes hay que contestar por un parecido. */
  const [yRecurrente, setYRecurrente] = useState(false);
  const [enCuotas, setEnCuotas] = useState(false);
  const { soloGastos } = usePreferencias();

  const [gastoElegido, ponerGasto] = useState<string | null>(ELEGIDOS.get(b.sync_id) ?? null);
  const setGastoElegido = (id: string | null) => {
    if (id) ELEGIDOS.set(b.sync_id, id);
    else ELEGIDOS.delete(b.sync_id);
    ponerGasto(id);
  };
  const gasto = v.tipo === "ingreso" ? gastoElegido : null;

  const pasa = v.tipo === "transferencia";
  const valor = importeDeLaCuenta(v.importe);
  const grupos = gruposDe(cats, v.tipo);
  const conCategoria = subValida(v, cats);
  // Las visibles, más la del borrador si se archivó después (se conserva y se enseña como archivada).
  const opcionesCuenta = (cuentas ?? []).filter((c) => !c.archivada || c.id.toLowerCase() === ini.cuenta);
  const sinCuenta = cuentas !== null && !v.cuenta;
  const propuesta = usePropuestas(b, v, cats, cuentas, cats !== null && ((!conCategoria && !gasto) || sinCuenta) && !pasa);
  const sugeridas = conCategoria || gasto ? [] : propuesta.categorias;
  const cuentaSugerida = sinCuenta ? propuesta.cuenta : null;
  const cuentaElegida = cuentas?.find((c) => c.id.toLowerCase() === v.cuenta);
  const archivada = cuentaElegida?.archivada === true;
  const conCuotas = v.tipo === "gasto" && !archivada && cuentaElegida?.tipo === TARJETA_DE_CREDITO;
  const deCategoria = grupos.flatMap((c) => c.subcategorias).find((s) => s.id.toLowerCase() === v.sub)?.naturaleza;

  const cambios = cambiosDe(b, edicion, hoy);
  const sucio = hayCambios(cambios);
  // El día lo valida el Worker con la zona de la persona: el «hoy» del navegador puede ser otro.
  const datos = gasto ? devolucionDe(b, edicion, gasto, hoy) : aprobacionDe(b, edicion, cats, hoy);
  const transferencia = transferenciaDe(b, edicion, hoy);
  const listo = archivada ? null : pasa ? transferencia : datos;

  const correr = async <R,>(que: "aprobar" | "guardar" | "descartar", fn: () => Promise<R>, mensaje: string, resuelto = true, hecho?: (r: R) => Hecho) => {
    setOcupado(que);
    setError(null);
    try {
      const r = await fn();
      onHecho(mensaje, resuelto, hecho?.(r));
    } catch (err) {
      const gemelo = parecidoDe(err);
      const otra = otraParteDe(err);
      if (gemelo) setParecido(gemelo);
      else if (otra) setOtraParte(otra);
      else if (motivoDeEscritura(err) === "cambio") {
        // La otra parte ya no es la que se enseñó: el pendiente sigue, y se pregunta otra vez con lo de ahora.
        setPareja(undefined);
        onHecho(textoDeFallo(err), false);
      } else if (yaNoPendiente(err)) onHecho(textoDeFallo(err), true);
      else setError(textoDeFallo(err));
    } finally {
      setOcupado(null);
      setConfirmando(false);
    }
  };
  // Lo que se corrige puede dejar de parecerse: la pregunta se retira y «Guardar» vuelve a mirar.
  const corregir = (cambio: Edicion) => {
    setParecido(null);
    setOtraParte(null);
    setPareja(undefined);
    onEdicion(cambio);
  };
  const divisa = cuentaElegida?.divisa ?? b.divisa ?? "";
  const devolucion = useDevolucion({
    gasto,
    onGasto: (id) => {
      setError(null);
      setParecido(null);
      setGastoElegido(id);
    },
    para: { nombre: v.nota, importe: valor, divisa, enPreferida: null },
    dia: v.fecha || ini.fecha,
    deshabilitado: ocupado !== null,
  });
  const nombre = (c: string) => cuentas?.find((x) => x.id.toLowerCase() === c)?.nombre ?? "";
  const aprobar = (aunqueSeParezca: boolean, contestada = pareja, recurrente = yRecurrente) => {
    if (!listo || ocupado) return;
    setYRecurrente(recurrente);
    setParecido(null);
    setOtraParte(null);
    if (transferencia) {
      const conNotas = { ...transferencia, nota_salida: tApuntar.transferenciaA(nombre(transferencia.cuenta_destino)), nota_entrada: tApuntar.transferenciaDe(nombre(transferencia.cuenta)) };
      setPareja(contestada);
      void correr("aprobar", () => transferirBorrador(b.sync_id, conNotas, contestada, aunqueSeParezca), tb.aprobado);
      return;
    }
    if (!datos) return;
    void correr("aprobar", () => aprobarBorrador(b.sync_id, datos, aunqueSeParezca), tb.aprobado, true, (r) => ({ registro: r.registro, recurrente }));
  };
  const guardar = () => correr("guardar", () => editarBorrador(b.sync_id, cambios), tb.cambiosGuardados, false);
  const descartar = () =>
    correr(
      "descartar",
      async () => {
        // Lo corregido se guarda antes: al devolverlo, sigue ahí. Si no se puede guardar, tampoco se descarta.
        if (sucio) await editarBorrador(b.sync_id, cambios);
        await descartarBorrador(b.sync_id);
      },
      sePuedeDevolver ? tb.movido : t.app.descartadoToast,
      true,
      () => ({ descartado: true }),
    );

  const id = `bd-${b.sync_id}`;
  const campoCuenta = (clave: "cuenta" | "enfrente", rotulo: string) => (
    <label className="bd-campo" htmlFor={`${id}-${clave}`} key={clave}>
      <span>{rotulo}</span>
      <select
        id={`${id}-${clave}`}
        value={v[clave]}
        // Con otra cuenta, las cuotas elegidas para la de antes se sueltan.
        onChange={(e) => corregir({ [clave]: e.target.value, ...(clave === "cuenta" ? { cuotas: undefined } : {}) })}
        disabled={cuentas === null}
      >
        <option value="">{cuentas === null ? "…" : "—"}</option>
        {opcionesCuenta
          .filter((c) => !pasa || (c.id.toLowerCase() !== (clave === "cuenta" ? v.enfrente : v.cuenta) && (clave === "cuenta" || !c.archivada)))
          .map((c) => (
            <option key={c.id} value={c.id.toLowerCase()}>
              {c.archivada ? `${c.nombre} · ${tCuentas.archivada}` : c.nombre}
            </option>
          ))}
      </select>
    </label>
  );
  const sale = saleDeSuCuenta(b);
  return (
    <>
    <form
      className="bd-form"
      // Sin la validación del navegador: con el tope de la fecha bloqueaba el envío sin decir nada. La fecha la valida el
      // Worker con la zona de la persona y su texto (`fechaHasta`).
      noValidate
      aria-labelledby="bd-titulo"
      onSubmit={(e) => {
        e.preventDefault();
        aprobar(false, pareja, false);
      }}
    >
      {sugeridas.length || cuentaSugerida ? (
        <GotaDice
          estado="propone"
          acciones={
            <>
              {sugeridas.map((s) => (
                <button key={s.id} className="btn-s" type="button" onClick={() => corregir({ sub: s.id })}>
                  {s.nombre}
                </button>
              ))}
              {cuentaSugerida ? (
                <button className="btn-s bd-cta" type="button" aria-label={`${tb.cuenta}: ${cuentaSugerida.nombre}`} onClick={() => corregir({ cuenta: cuentaSugerida.id })}>
                  <CreditCard aria-hidden={true} focusable={false} />
                  {cuentaSugerida.nombre}
                </button>
              ) : null}
            </>
          }
        >
          {sugeridas.length ? <b>{v.tipo === "ingreso" ? tb.dondeIngreso : tb.dondeGasto}</b> : null} {tb.propongo}
        </GotaDice>
      ) : null}
      <div className="bd-campos">
        {/* Con «Solo gastos» no se elige, y un ingreso que ya llegó sigue siéndolo: pasarlo a gasto contaría un sueldo como gasto. */}
        {soloGastos ? null : (
          <div className={conGrupos ? "bd-campo bd-campo-chips" : "bd-campo"}>
            <span>{t.app.tipo}</span>
            <span className="seg" role="group" aria-label={t.app.tipo}>
              {(conGrupos ? (["gasto", "ingreso", "transferencia"] as const) : (["gasto", "ingreso"] as const)).map((x) => (
                <button key={x} type="button" aria-pressed={v.tipo === x} onClick={() => {
                    if (x === v.tipo) return;
                    setGastoElegido(null);
                    corregir({ tipo: x, sub: "", necesidad: null });
                  }}>
                  {x === "gasto" ? t.app.gasto : x === "ingreso" ? t.app.ingreso : tApuntar.transferencia}
                </button>
              ))}
            </span>
          </div>
        )}
        <label className="bd-campo" htmlFor={`${id}-monto`}>
          <span>{tb.monto}</span>
          <input
            id={`${id}-monto`}
            className="amt-campo"
            inputMode="decimal"
            autoComplete="off"
            value={v.importe}
            placeholder="0.00"
            aria-invalid={v.importe !== "" && valor == null}
            onChange={(e) => corregir({ importe: e.target.value })}
          />
        </label>
        <label className="bd-campo" htmlFor={`${id}-fecha`}>
          <span>{tb.fecha}</span>
          <input id={`${id}-fecha`} type="date" value={v.fecha} max={hoy} onChange={(e) => corregir({ fecha: e.target.value })} />
        </label>
        {pasa ? [campoCuenta(sale ? "cuenta" : "enfrente", tApuntar.desde), campoCuenta(sale ? "enfrente" : "cuenta", tApuntar.hacia)] : campoCuenta("cuenta", tb.cuenta)}
        {conCuotas ? (
          <div className="bd-campo">
            <span>{tb.cuotas}</span>
            <button className="bd-cuotas" type="button" aria-haspopup="dialog" title={tb.cuotasPista} onClick={() => setEnCuotas(true)}>
              {textoCuotas(v.cuotas === undefined ? b.cuotas : (v.cuotas?.cuotas ?? null))}
              <ChevronDown aria-hidden={true} focusable={false} />
            </button>
          </div>
        ) : null}
        {pasa ? null : (
          <div className="bd-campo bd-campo-cat">
            <span>{tb.categoria}</span>
            {gasto ? null : <SelectorCategoria grupos={grupos} valor={conCategoria ? v.sub : ""} onCambio={(sub) => corregir({ sub, necesidad: null })} deshabilitado={cats === null} ninguna={t.app.sinCategoria} />}
            {v.tipo === "ingreso" ? devolucion.campo : null}
          </div>
        )}
        {v.tipo === "gasto" && conCategoria ? (
          <div className="bd-campo bd-campo-chips">
            <span>{tRegistros.necesidad}</span>
            <SelectorNecesidad valor={v.necesidad} deCategoria={esNecesidad(deCategoria) ? deCategoria : "sin_clasificacion"} nombre={tRegistros.necesidad} onCambio={(necesidad) => corregir({ necesidad })} />
          </div>
        ) : null}
        <label className="bd-campo" htmlFor={`${id}-nota`}>
          <span>{tb.descripcion}</span>
          <input id={`${id}-nota`} value={v.nota} maxLength={NOTA_MAX} autoComplete="off" onChange={(e) => corregir({ nota: e.target.value })} />
        </label>
        <div className="bd-campo bd-campo-chips">
          <span>{tb.etiquetas}</span>
          <SelectorEtiquetas catalogo={catalogo} elegidas={v.etiquetas} onCambio={(etiquetas) => corregir({ etiquetas })} />
        </div>
      </div>
      {b.digitos && cuentaElegida && !archivada && !pasa && sinNumero?.(v.cuenta) ? <Digitos key={v.cuenta} id={b.sync_id} digitos={b.digitos} cuenta={cuentaElegida} /> : null}
      {conGrupos && sePuedeCompartir(b, v.tipo) ? <BotonCompartido onAbrir={() => setCompartiendo(true)} /> : null}

      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : !listo ? (
        <p className="bd-pista">{archivada ? tb.cuentaArchivada : pasa && valor != null ? tg.faltaLaOtra : tb.faltaAprobar}</p>
      ) : null}

      {otraParte ? (
        <div className="bd-acciones bd-largas" role="group" aria-label={tg.otraParte}>
          <span className="confirm-q" role="alert">
            <b>{tg.otraParte}</b> {tg.otraParteNota(moneyCompleto(Math.abs(otraParte.importe), otraParte.divisa), otraParte.cuenta)}
          </span>
          <button className="btn-s" type="button" onClick={() => aprobar(false, "distinta")}>
            {tg.otraParteNo}
          </button>
          <button className="btn-p" type="button" autoFocus onClick={() => aprobar(false, otraParte.id)}>
            {tg.otraParteSi}
          </button>
        </div>
      ) : parecido ? (
        <div className="bd-acciones bd-largas" role="group" aria-label={tb.posibleDuplicado}>
          <span className="confirm-q" role="alert">
            <b>{tb.posibleDuplicado}</b> {tb.parecido(resumenDe(parecido))}
          </span>
          <button className="btn-s" type="button" autoFocus onClick={() => setParecido(null)}>
            {t.app.cancelar}
          </button>
          <button className="btn-p" type="button" onClick={() => aprobar(true)}>
            {tb.guardarIgual}
          </button>
        </div>
      ) : confirmando ? (
        <div className="bd-acciones" role="group" aria-label={tb.descartarAviso}>
          <span className="confirm-q">{tb.descartarAviso}</span>
          <button className="btn-s" type="button" onClick={() => setConfirmando(false)}>
            {t.app.cancelar}
          </button>
          <button className="btn-s danger" type="button" disabled={!!ocupado} onClick={() => void descartar()}>
            {t.app.descartarSeguro}
          </button>
        </div>
      ) : (
        <div className="bd-acciones">
          <button className="btn-s" type="button" disabled={!!ocupado} onClick={() => (sePuedeDevolver ? void descartar() : setConfirmando(true))}>
            {t.app.descartar}
          </button>
          <button className="btn-p" type="submit" disabled={!listo || !!ocupado} aria-busy={ocupado === "aprobar"}>
            <Check aria-hidden={true} focusable={false} />
            {tb.aprobar}
          </button>
          {sucio ? (
            <button className="btn-s bd-luego" type="button" disabled={!!ocupado || (cambios.importe === undefined && v.importe !== ini.importe)} onClick={() => void guardar()}>
              {tb.guardarCambios}
            </button>
          ) : null}
          {datos && !gasto && !archivada && !b.pago && !DE_UN_PAGO.has(b.source_type_raw ?? "") ? (
            <button className="btn-s bd-luego" type="button" disabled={!!ocupado} onClick={() => aprobar(false, pareja, true)}>
              <Repeat aria-hidden={true} focusable={false} />
              {tb.guardarYRecurrente}
            </button>
          ) : null}
        </div>
      )}
    </form>
    {v.tipo === "ingreso" ? devolucion.buscador : null}
    {enCuotas ? (
      <HojaCuotas
        elegidas={v.cuotas ?? null}
        traidas={v.cuotas === undefined ? b.cuotas : null}
        tarjeta={v.cuenta}
        fecha={v.fecha || ini.fecha}
        monto={valor ?? 0}
        divisa={cuentaElegida?.divisa ?? b.divisa ?? ""}
        onElegir={(cuotas) => {
          setEnCuotas(false);
          corregir({ cuotas });
        }}
        onCerrar={() => setEnCuotas(false)}
      />
    ) : null}
    {compartiendo ? (
      <CompartirPendiente
        id={b.sync_id}
        inicial={{ importe: v.importe, divisa: cuentas?.find((c) => c.id.toLowerCase() === v.cuenta)?.divisa ?? b.divisa, descripcion: v.nota.trim(), fecha: v.fecha }}
        antes={async () => (sucio ? editarBorrador(b.sync_id, cambios) : undefined)}
        textoDeFallo={textoDeFallo}
        onClose={() => setCompartiendo(false)}
        onHecho={(mensaje, resuelto) => {
          setCompartiendo(false);
          onHecho(mensaje, resuelto);
        }}
      />
    ) : null}
    </>
  );
}

/** El tipo de cuenta con el que se puede pagar en cuotas (`CuotasChipLogic.muestraChip`). */
const TARJETA_DE_CREDITO = "Tarjeta de crédito";
/** Los que ya salen de un pago planificado: no se hacen recurrentes otra vez (`offersApproveAndMakeRecurring`). */
const DE_UN_PAGO = new Set(["scheduledPayment", "subscription"]);

/** «¿Guardar la terminación ••4821 en Interbank?»: la próxima vez, el aviso de esa tarjeta elige la cuenta solo. */
function Digitos({ id, digitos, cuenta }: { id: string; digitos: string; cuenta: Cuenta }) {
  const [estado, setEstado] = useState<"ofrece" | "guardando" | "hecho" | "ya">("ofrece");
  const [error, setError] = useState<string | null>(null);
  const guardar = async () => {
    setEstado("guardando");
    setError(null);
    try {
      await guardarDigitos(id, cuenta.id.toLowerCase());
      setEstado("hecho");
    } catch (err) {
      // Mientras tanto otro aparato le puso su número: ya no hay nada que ofrecer.
      if (motivoDeEscritura(err) === "no_permitido") return setEstado("ya");
      setError(textoDeFallo(err));
      setEstado("ofrece");
    }
  };
  if (estado === "ya") return null;
  if (estado === "hecho") {
    return (
      <p className="bd-pista" role="status">
        {tb.digitosGuardado}
      </p>
    );
  }
  return (
    <div className="bd-digitos">
      <p>
        <b>{tb.digitosTitulo(digitos, cuenta.nombre)}</b> {tb.digitosDetalle}
      </p>
      <Fallo texto={error} />
      <button className="btn-s" type="button" disabled={estado === "guardando"} aria-busy={estado === "guardando"} onClick={() => void guardar()}>
        {tb.aprobar}
      </button>
    </div>
  );
}

/** Tus etiquetas, para elegir. Se piden una vez, no con cada pendiente. */
function useEtiquetas(hacenFalta: boolean): OpcionesRegistros["etiquetas"] | null {
  const [catalogo, setCatalogo] = useState<OpcionesRegistros["etiquetas"] | null>(null);
  const pedir = hacenFalta && catalogo === null;
  useEffect(() => {
    if (!pedir) return;
    let vigente = true;
    getJson<OpcionesRegistros>("/api/registros/filtros").then(
      (r) => vigente && setCatalogo(r.etiquetas.map((e) => ({ ...e, id: e.id.toLowerCase() }))),
      () => vigente && setCatalogo([]),
    );
    return () => {
      vigente = false;
    };
  }, [pedir]);
  return catalogo;
}
