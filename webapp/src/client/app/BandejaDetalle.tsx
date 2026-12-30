/**
 * Un pendiente (o un archivado) de la Bandeja: de dónde llegó (y, si se unió, por dónde más), lo que llegó tal cual (la
 * evidencia), la confianza de lo que se leyó, sus etiquetas y, si es de un grupo, el grupo y quién lo registró. Por encima
 * de 1.120 px va al costado de la lista; hasta ahí, en una hoja.
 *
 * Un pendiente se completa aquí mismo (`EditorBorrador`): Gasto o Ingreso, monto, fecha, cuenta, categoría y descripción.
 * «Guardar» lo pasa a tus registros al momento, «Dejar para después» lo deja corregido en la Bandeja de todos tus aparatos
 * y «Descartar» (con un segundo toque, sin diálogos del navegador) lo manda a Archivados. Al que llegó sin categoría, la
 * Gota le propone las que ya usaste con ese nombre. También se guarda como transferencia entre dos cuentas y se lleva a un
 * grupo con «Compartido» (`BandejaCompartir.tsx`). Los de un grupo se completan con su hoja (`BandejaGrupo.tsx`).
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
import { texts } from "../i18n";
import { dayLabel, moneyCompleto, shortDate, todayKey } from "./format";
import { usePreferencias } from "./preferencias";
import { importeALaVista } from "./soloGastos";
import { MontoCompleto } from "./Monto";
import { simboloPorNombre, type Simbolo } from "./categorias";
import { aprobarBorrador, otraParteDe, transferirBorrador, type OpcionesRegistros, type OtraParte, descartarBorrador, devolverBorrador, editarBorrador, eliminarBorrador, getJson, motivoDeEscritura, parecidoDe, separarBorrador, type CambiosBorrador, type Categoria, type Cuenta, type Movimiento } from "./api";
import type { FilaParaSugerir } from "./apuntar/sugerencias";
import { aprobacionDe, busquedasPara, editableEnLaWeb, etiquetasCambiadas, gruposDe, importeDe, proponer, saleDeSuCuenta, sePuedeCompartir, subValida, transferenciaDe, valoresDe, type Edicion, type Valores } from "./bandejaMotor";
import { CompletarDeGrupo } from "./BandejaGrupo";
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
  const nombre: Record<Falta, string> = { cuenta: textos.cuenta, categoria: textos.categoria, monto: textos.monto, fecha: textos.fecha };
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

function porcentaje(v: number | null): string | null {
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

export function BandejaDetalle({
  b,
  cats,
  cuentas = null,
  conGrupos = false,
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
  /** Lo corregido y sin guardar. Lo guarda la Bandeja: pasar a otro borrador no lo pierde. */
  edicion?: Edicion;
  onEdicion?: (cambio: Edicion) => void;
  /** Tras escribir: el aviso y si ya no está pendiente. Sin él, el detalle es solo de lectura. */
  onHecho?: (mensaje: string, resuelto: boolean) => void;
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
    .map(([k, x]) => [k, porcentaje(x)] as const)
    .filter(([, x]) => x != null);
  const grupo = b.grupo;
  // «Lo registró Lucía en Viaje a Cusco» si llegó de otro miembro (`InboxDraft.originReason`); si no, el nombre del grupo.
  const lineaGrupo =
    grupo?.quien && grupo.nombre && grupo.motivo === "groups.bridge.draftReasonRemoteCreate" ? tb.registroDe(grupo.quien, grupo.nombre) : (grupo?.nombre ?? null);
  const titulo = v.nota.trim() || b.categoria || tb.sinDescripcion;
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
        <h2>{nombreDeOrigen(b.origen)}</h2>
        {b.estado ? <span className="bd-estado">{b.estado === "guardado" ? tb.guardado : tb.descartado}</span> : null}
        {cerrar ?? <IconoOrigen className="bd-origen" aria-hidden={true} focusable={false} />}
      </header>
      <div className="bd-cab">
        <Circulo sim={simboloDe(b, cats, editable ? edicion : undefined)} />
        <h3 id="bd-titulo">{titulo}</h3>
        {n == null ? <span className="bd-sinmonto">{tb.sinMonto}</span> : <MontoCompleto {...importeALaVista(n, soloGastos)} divisa={b.divisa} className={`amt monto grande${n > 0 ? " in" : ""}`} />}
        {b.cuotas ? <p className="bd-linea">{tb.enCuotas(b.cuotas)}</p> : null}
        {antes ? <p className="bd-linea">{antes}</p> : null}
        {unido ? <p className="bd-linea">{unido}</p> : null}
        {ya ? (
          <p className="bd-ya" aria-label={ya.largo}>
            {ya.corto}
          </p>
        ) : null}
      </div>

      {editable ? (
        <EditorBorrador key={b.sync_id} b={b} v={v} edicion={edicion} cats={cats} cuentas={cuentas} catalogo={catalogo} conGrupos={conGrupos} onEdicion={onEdicion} onHecho={onHecho} />
      ) : null}
      {completar ? <CompletarDeGrupo key={b.sync_id} b={b} cats={cats} cuentas={cuentas} textoDeFallo={textoDeFallo} onHecho={onHecho} /> : null}

      {datos.length ? <dl className="bd-datos">{datos}</dl> : null}

      {/* La evidencia de la web, de tu IA y de un aviso es solo el nombre del origen, que ya está arriba. */}
      {b.evidence && b.origen.tipo !== "web" && b.origen.tipo !== "ia" && b.origen.tipo !== "aviso" ? (
        <div className="bd-bloque">
          <h4>{tb.loQueLlego}</h4>
          <p className="bd-evidencia">{b.evidence}</p>
        </div>
      ) : null}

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

      {b.estado || editable || completar ? null : <p className="bd-pista">{tb.soloLectura}</p>}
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

/** Las categorías que esta persona ya usó con ese nombre. Son una ayuda: si no llegan, se elige a mano. */
function usePropuestas(b: Borrador, v: Valores, cats: readonly Categoria[] | null, pedir: boolean): { id: string; nombre: string }[] {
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
  if (!pedir) return [];
  for (const [i, filas] of (propuestas.get(clave) ?? []).entries()) {
    const p = proponer(filas, textos[i]!, v.tipo, cats);
    if (p.length) return p;
  }
  return [];
}

/** Lo guardado cambió: lo propuesto se vuelve a leer. */
export function olvidarPropuestas(): void {
  propuestas.clear();
}

/**
 * El formulario de un pendiente. Enseña lo que el borrador trae y lo corregido; «Guardar» manda lo que se ve y «Dejar para
 * después», solo lo que cambió. El importe va en positivo: el signo lo pone Gasto o Ingreso.
 */
function EditorBorrador({
  b,
  v,
  edicion,
  cats,
  cuentas,
  catalogo,
  conGrupos,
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
  onEdicion: (cambio: Edicion) => void;
  onHecho: (mensaje: string, resuelto: boolean) => void;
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
  const { soloGastos } = usePreferencias();

  const pasa = v.tipo === "transferencia";
  const valor = importeDeLaCuenta(v.importe);
  const grupos = gruposDe(cats, v.tipo);
  const conCategoria = subValida(v, cats);
  // Las visibles, más la del borrador si se archivó después (se conserva y se enseña como archivada).
  const opcionesCuenta = (cuentas ?? []).filter((c) => !c.archivada || c.id.toLowerCase() === ini.cuenta);
  const sugeridas = usePropuestas(b, v, cats, cats !== null && !conCategoria && !pasa);
  const deCategoria = grupos.flatMap((c) => c.subcategorias).find((s) => s.id.toLowerCase() === v.sub)?.naturaleza;

  const cambios: CambiosBorrador = {};
  // «Transferencia» no se deja a medias, como en la app: solo se corrige lo demás.
  if (v.tipo !== ini.tipo && v.tipo !== "transferencia") cambios.tipo = v.tipo;
  if (valor != null && v.importe !== ini.importe) cambios.importe = valor;
  if (v.cuenta !== ini.cuenta) cambios.cuenta = v.cuenta || null;
  if (v.sub !== ini.sub && !pasa) cambios.subcategoria = v.sub || null;
  if (v.fecha !== ini.fecha) cambios.fecha = v.fecha;
  if (v.nota.trim() !== ini.nota) cambios.nota = v.nota.trim();
  if (etiquetasCambiadas(v, ini)) cambios.etiquetas = [...v.etiquetas];
  const sucio = Object.keys(cambios).length > 0;
  // El día lo valida el Worker con la zona de la persona: el «hoy» del navegador puede ser otro.
  const datos = aprobacionDe(b, edicion, cats, hoy);
  const transferencia = transferenciaDe(b, edicion, hoy);
  const listo = pasa ? transferencia : datos;

  const correr = async (que: "aprobar" | "guardar" | "descartar", fn: () => Promise<unknown>, mensaje: string, resuelto = true) => {
    setOcupado(que);
    setError(null);
    try {
      await fn();
      onHecho(mensaje, resuelto);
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
  const nombre = (c: string) => cuentas?.find((x) => x.id.toLowerCase() === c)?.nombre ?? "";
  const aprobar = (aunqueSeParezca: boolean, contestada = pareja) => {
    if (!listo || ocupado) return;
    setParecido(null);
    setOtraParte(null);
    if (transferencia) {
      const conNotas = { ...transferencia, nota_salida: tApuntar.transferenciaA(nombre(transferencia.cuenta_destino)), nota_entrada: tApuntar.transferenciaDe(nombre(transferencia.cuenta)) };
      setPareja(contestada);
      void correr("aprobar", () => transferirBorrador(b.sync_id, conNotas, contestada, aunqueSeParezca), tb.aprobado);
      return;
    }
    if (!datos) return;
    void correr("aprobar", () => aprobarBorrador(b.sync_id, datos, aunqueSeParezca), tb.aprobado);
  };
  const guardar = () => correr("guardar", () => editarBorrador(b.sync_id, cambios), tb.cambiosGuardados, false);
  const descartar = () => correr("descartar", () => descartarBorrador(b.sync_id), t.app.descartadoToast);

  const id = `bd-${b.sync_id}`;
  const campoCuenta = (clave: "cuenta" | "enfrente", rotulo: string) => (
    <label className="bd-campo" htmlFor={`${id}-${clave}`} key={clave}>
      <span>{rotulo}</span>
      <select id={`${id}-${clave}`} value={v[clave]} onChange={(e) => corregir({ [clave]: e.target.value })} disabled={cuentas === null}>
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
        aprobar(false);
      }}
    >
      {sugeridas.length ? (
        <GotaDice
          estado="propone"
          acciones={sugeridas.map((s) => (
            <button key={s.id} className="btn-s" type="button" onClick={() => corregir({ sub: s.id })}>
              {s.nombre}
            </button>
          ))}
        >
          <b>{v.tipo === "ingreso" ? tb.dondeIngreso : tb.dondeGasto}</b> {tb.propongo}
        </GotaDice>
      ) : null}
      <div className="bd-campos">
        {/* Con «Solo gastos» no se elige, y un ingreso que ya llegó sigue siéndolo: pasarlo a gasto contaría un sueldo como gasto. */}
        {soloGastos ? null : (
          <div className={conGrupos ? "bd-campo bd-campo-chips" : "bd-campo"}>
            <span>{t.app.tipo}</span>
            <span className="seg" role="group" aria-label={t.app.tipo}>
              {(conGrupos ? (["gasto", "ingreso", "transferencia"] as const) : (["gasto", "ingreso"] as const)).map((x) => (
                <button key={x} type="button" aria-pressed={v.tipo === x} onClick={() => (x === v.tipo ? undefined : corregir({ tipo: x, sub: "", necesidad: null }))}>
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
        {pasa ? null : (
          <div className="bd-campo bd-campo-cat">
            <span>{tb.categoria}</span>
            <SelectorCategoria grupos={grupos} valor={conCategoria ? v.sub : ""} onCambio={(sub) => corregir({ sub, necesidad: null })} deshabilitado={cats === null} ninguna={t.app.sinCategoria} />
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
      {conGrupos && sePuedeCompartir(b, v.tipo) ? <BotonCompartido onAbrir={() => setCompartiendo(true)} /> : null}

      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : !listo ? (
        <p className="bd-pista">{pasa && valor != null ? tg.faltaLaOtra : tb.faltaAprobar}</p>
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
          <button className="btn-s" type="button" disabled={!!ocupado} onClick={() => setConfirmando(true)}>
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
        </div>
      )}
    </form>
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
