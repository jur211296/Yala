/**
 * Un pendiente (o un archivado) de la Bandeja, en lectura (lote 14 de la auditoría del 16-dic-2026). Se abre dentro de la
 * propia hoja de la Bandeja como un paso del historial («Atrás», el del navegador y Esc vuelven a la lista), y enseña lo que el iPhone sabe de él: de dónde llegó (y, si se unió, por dónde
 * más), qué le falta, lo que llegó tal cual (la evidencia), la confianza de lo que se leyó, sus etiquetas y, si es de un
 * grupo, el grupo y quién lo registró.
 *
 * Escritura directa, parte 3: un pendiente se completa aquí mismo (`EditorBorrador`): Gasto o Ingreso, monto, cuenta,
 * categoría (el selector de «Nuevo registro»), fecha y descripción. «Aprobar» lo pasa a tus registros al momento,
 * «Guardar cambios» lo deja corregido en la Bandeja de todos tus aparatos y «Descartar» (con un segundo toque, sin
 * diálogos del navegador) lo manda a Archivados. Los de un grupo siguen en el iPhone: se completan desde el grupo.
 *
 * También exporta lo que la lista comparte con el detalle: el nombre del origen, lo que falta y el círculo de la fila.
 */
import { useState } from "react";
import { Check, ChevronLeft, Trash2 } from "lucide-react";
import type { Borrador, Falta, Origen } from "../../worker/lecturas/bandeja";
import { deArea } from "../i18n/areas/comun";
import { MARCAS, TEXTOS, type TextosBandeja } from "../i18n/areas/bandeja";
import { tApuntar } from "../i18n/areas/apuntar";
import { tCuentas } from "../i18n/areas/cuentas";
import { texts } from "../i18n";
import { dayLabel, money, shortDate, todayKey } from "./format";
import { Monto } from "./Monto";
import { Pildora } from "./FilaRegistro";
import { simboloPorNombre, type Simbolo } from "./categorias";
import {
  aprobarBorrador,
  descartarBorrador,
  editarBorrador,
  motivoDeEscritura,
  type CambiosBorrador,
  type Categoria,
  type Cuenta,
} from "./api";
import { importeDeLaCuenta } from "./importe";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import "./apuntar/apuntar.css";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide } from "./simbolos";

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

/** El ícono y el color de la fila: los de su subcategoría si la nube deja leerlos; si no, por el nombre. */
export function simboloDe(b: Borrador, cats: readonly Categoria[] | null): Simbolo {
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

export function importeDe(raw: number | string | null): number | null {
  const n = typeof raw === "string" ? Number(raw) : raw;
  return n == null || !Number.isFinite(n) ? null : n;
}

/** «Ya registrado el 15 dic» y su resumen para lectores de pantalla («Wong · S/ 89.90 · 15 dic»), como la fila del iPhone. */
export function textoYaRegistrado(b: Borrador): { corto: string; largo: string } | null {
  const y = b.yaRegistrado;
  if (!y) return null;
  // Mediodía local: el día de calendario tal cual, sin que la zona lo corra al día anterior.
  const fecha = shortDate(`${y.dia}T12:00:00`);
  return { corto: tb.yaRegistrado(fecha), largo: tb.yaRegistradoA11y([y.nota, money(Math.abs(y.importe), y.divisa), fecha].filter(Boolean).join(" · ")) };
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

/** Se puede completar desde la web: pendiente y no de un grupo (esos se completan desde el grupo, en el iPhone). */
export function editableEnLaWeb(b: Borrador): boolean {
  return !b.estado && !b.esDeGrupo;
}

/** El texto de por qué no se guardó, con los casos propios de la Bandeja. */
export function textoDeFallo(err: unknown): string {
  const m = motivoDeEscritura(err);
  if (m === "conflicto") return tb.yaResuelto;
  if (m === "no_existe") return tb.yaNoEsta;
  if (m === "campo:fecha") return tb.fechaHasta;
  const clave = (m.startsWith("campo:") ? m.slice(6) : m) as keyof typeof tApuntar.noGuardado;
  return tApuntar.noGuardado[clave] ?? tApuntar.noGuardado.otro;
}

/** El que ya no está pendiente (lo resolvió otro aparato o ya no existe): la lista se recarga y el detalle se cierra. */
function yaNoPendiente(err: unknown): boolean {
  const m = motivoDeEscritura(err);
  return m === "conflicto" || m === "no_existe";
}

type Hecho = (mensaje: string, opciones?: { cerrar?: boolean }) => void;

export function BandejaDetalle({
  b,
  cats,
  cuentas = null,
  onBack,
  onHecho,
}: {
  b: Borrador;
  cats: readonly Categoria[] | null;
  /** Las cuentas para elegir; `null`: aún no llegaron. */
  cuentas?: readonly Cuenta[] | null;
  onBack: () => void;
  /** Tras escribir: el aviso y, salvo `cerrar: false`, volver a la lista. Sin él, el detalle es solo de lectura. */
  onHecho?: Hecho;
}) {
  const editable = !!onHecho && editableEnLaWeb(b);
  const n = importeDe(b.amount);
  const falta = textoFalta(b.falta);
  const unido = textoUnido(b);
  const ya = textoYaRegistrado(b);
  const confianzas = (
    [
      [tb.monto, b.confianza.monto],
      [tb.fecha, b.confianza.fecha],
      [tb.comercio, b.confianza.comercio],
      [tb.categoria, b.confianza.categoria],
    ] as const
  )
    .map(([k, v]) => [k, porcentaje(v)] as const)
    .filter(([, v]) => v != null);
  const grupo = b.grupo;
  // «Lo registró Lucía en Viaje a Cusco» si llegó de otro miembro (`InboxDraft.originReason`); si no, el nombre del grupo.
  const lineaGrupo =
    grupo?.quien && grupo.nombre && grupo.motivo === "groups.bridge.draftReasonRemoteCreate" ? tb.registroDe(grupo.quien, grupo.nombre) : (grupo?.nombre ?? null);
  const titulo = b.note?.trim() || b.categoria || tb.sinDescripcion;

  return (
    <section className="bd" aria-labelledby="bd-titulo">
      <button type="button" className="btn-s bd-atras" onClick={onBack}>
        <ChevronLeft size={16} aria-hidden={true} focusable={false} />
        {tb.atras}
      </button>
      <div className="bd-cab">
        <Circulo sim={simboloDe(b, cats)} />
        <div className="bd-cab-t">
          <h3 id="bd-titulo">{titulo}</h3>
          <span className="bd-origen">
            <Pildora color="var(--acc)">{nombreDeOrigen(b.origen)}</Pildora>
            {b.estado ? <span className="bd-estado">{b.estado === "guardado" ? tb.guardado : tb.descartado}</span> : null}
          </span>
        </div>
        {n == null ? (
          <span className="bd-sinmonto">{tb.sinMonto}</span>
        ) : (
          <Monto importe={n} divisa={b.divisa} signo className={`amt bd-monto${n > 0 ? " in" : ""}`} />
        )}
      </div>

      {b.cuotas ? <p className="bd-linea">{tb.enCuotas(b.cuotas)}</p> : null}
      {falta ? <p className="band-falta">{falta}</p> : null}
      {unido ? <p className="bd-linea">{unido}</p> : null}
      {ya ? (
        <p className="bd-ya" aria-label={ya.largo}>
          {ya.corto}
        </p>
      ) : null}

      {editable && onHecho ? <EditorBorrador key={b.sync_id} b={b} cats={cats} cuentas={cuentas} onHecho={onHecho} /> : null}

      <dl className="bd-datos">
        <Dato etiqueta={tb.origenLabel}>{nombreDeOrigen(b.origen)}</Dato>
        {!editable && b.cuenta ? <Dato etiqueta={tb.cuenta}>{b.cuenta}</Dato> : null}
        {!editable && b.categoria ? <Dato etiqueta={tb.categoria}>{b.categoria}</Dato> : null}
        {/* Sin fecha, `dia` es el de llegada: sirve para ordenar la lista, pero no es la fecha del gasto. */}
        {!editable && b.date && b.dia ? <Dato etiqueta={tb.fecha}>{dayLabel(b.dia)}</Dato> : null}
        {b.etiquetas.length ? <Dato etiqueta={tb.etiquetas}>{b.etiquetas.join(", ")}</Dato> : null}
        {lineaGrupo ? <Dato etiqueta={tb.grupo}>{lineaGrupo}</Dato> : null}
      </dl>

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
            {confianzas.map(([k, v]) => (
              <Dato key={k} etiqueta={k}>
                {v}
              </Dato>
            ))}
          </dl>
        </div>
      ) : null}

      {b.estado || editable ? null : <p className="band-nota">{tb.soloLectura}</p>}
    </section>
  );
}

/**
 * El formulario de un pendiente. Arranca con lo que el borrador trae; «Aprobar» manda lo que se ve, y «Guardar cambios»
 * solo lo que cambió. El importe va en positivo: el signo lo pone Gasto o Ingreso.
 */
function EditorBorrador({ b, cats, cuentas, onHecho }: { b: Borrador; cats: readonly Categoria[] | null; cuentas: readonly Cuenta[] | null; onHecho: Hecho }) {
  const n = importeDe(b.amount);
  const ini = {
    tipo: n != null && n > 0 ? ("ingreso" as const) : ("gasto" as const),
    importe: n == null ? "" : Math.abs(n).toFixed(2),
    cuenta: b.account_ref?.toLowerCase() ?? "",
    sub: b.subcategory_ref?.toLowerCase() ?? "",
    // Sin fecha propia, la de llegada: la que usa el iPhone al aprobar (`effectiveDate`).
    fecha: b.dia ?? todayKey(),
    nota: b.note?.trim() ?? "",
  };
  const [tipo, setTipo] = useState<"gasto" | "ingreso">(ini.tipo);
  const [importe, setImporte] = useState(ini.importe);
  const [cuenta, setCuenta] = useState(ini.cuenta);
  const [sub, setSub] = useState(ini.sub);
  const [fecha, setFecha] = useState(ini.fecha);
  const [nota, setNota] = useState(ini.nota);
  const [ocupado, setOcupado] = useState<null | "aprobar" | "guardar" | "descartar">(null);
  const [error, setError] = useState<string | null>(null);
  const [confirmando, setConfirmando] = useState(false);

  const valor = importeDeLaCuenta(importe);
  const grupos = (cats ?? []).filter((c) => !c.oculta && c.es_ingreso === (tipo === "ingreso"));
  // Una categoría del otro lado no vale: al cambiar Gasto/Ingreso se vacía.
  const subValida = !!sub && grupos.some((c) => c.subcategorias.some((x) => x.id.toLowerCase() === sub));
  // Las visibles, más la del borrador si se archivó después (se conserva y se enseña como archivada).
  const opcionesCuenta = (cuentas ?? []).filter((c) => !c.archivada || c.id.toLowerCase() === ini.cuenta);
  const hoy = todayKey();

  const cambios: CambiosBorrador = {};
  if (tipo !== ini.tipo) cambios.tipo = tipo;
  if (valor != null && importe !== ini.importe) cambios.importe = valor;
  if (cuenta !== ini.cuenta) cambios.cuenta = cuenta || null;
  if (sub !== ini.sub) cambios.subcategoria = sub || null;
  if (fecha !== ini.fecha) cambios.fecha = fecha;
  if (nota.trim() !== ini.nota) cambios.nota = nota.trim();
  const sucio = Object.keys(cambios).length > 0;
  // El día lo valida el Worker con la zona de la persona: el «hoy» del navegador puede ser otro.
  const listo = valor != null && !!cuenta && subValida && !!fecha;

  const correr = async (que: "aprobar" | "guardar" | "descartar", fn: () => Promise<unknown>, mensaje: string, cerrar = true) => {
    setOcupado(que);
    setError(null);
    try {
      await fn();
      onHecho(mensaje, { cerrar });
    } catch (err) {
      if (yaNoPendiente(err)) onHecho(textoDeFallo(err));
      else setError(textoDeFallo(err));
    } finally {
      setOcupado(null);
      setConfirmando(false);
    }
  };
  const aprobar = () =>
    correr(
      "aprobar",
      () =>
        aprobarBorrador(b.sync_id, {
          tipo,
          importe: valor!,
          cuenta,
          subcategoria: sub,
          fecha,
          ...(cambios.nota !== undefined ? { nota: cambios.nota } : {}),
        }),
      tb.aprobado,
    );
  const guardar = () => correr("guardar", () => editarBorrador(b.sync_id, cambios), tb.cambiosGuardados, false);
  const descartar = () => correr("descartar", () => descartarBorrador(b.sync_id), t.app.descartadoToast);

  const id = `bd-${b.sync_id}`;
  return (
    <form
      className="bd-form"
      // Sin la validación del navegador: con el tope de la fecha bloqueaba el envío sin decir nada. La fecha la valida el
      // Worker con la zona de la persona y su texto (`fechaHasta`).
      noValidate
      aria-labelledby="bd-titulo"
      onSubmit={(e) => {
        e.preventDefault();
        if (listo && !ocupado) void aprobar();
      }}
    >
      <div className="bd-campos">
        <div className="bd-campo">
          <span>{t.app.tipo}</span>
          <span className="seg" role="group" aria-label={t.app.tipo}>
            {(["gasto", "ingreso"] as const).map((x) => (
              <button
                key={x}
                type="button"
                aria-pressed={tipo === x}
                onClick={() => {
                  setTipo(x);
                  if (x !== tipo) setSub("");
                }}
              >
                {x === "gasto" ? t.app.gasto : t.app.ingreso}
              </button>
            ))}
          </span>
        </div>
        <label className="bd-campo" htmlFor={`${id}-monto`}>
          <span>{tb.monto}</span>
          <input
            id={`${id}-monto`}
            inputMode="decimal"
            autoComplete="off"
            value={importe}
            placeholder="0.00"
            aria-invalid={importe !== "" && valor == null}
            onChange={(e) => setImporte(e.target.value)}
          />
        </label>
        <label className="bd-campo" htmlFor={`${id}-cuenta`}>
          <span>{tb.cuenta}</span>
          <select id={`${id}-cuenta`} value={cuenta} onChange={(e) => setCuenta(e.target.value)} disabled={cuentas === null}>
            <option value="">{cuentas === null ? "…" : "—"}</option>
            {opcionesCuenta.map((c) => (
              <option key={c.id} value={c.id.toLowerCase()}>
                {c.archivada ? `${c.nombre} · ${tCuentas.archivada}` : c.nombre}
              </option>
            ))}
          </select>
        </label>
        <div className="bd-campo bd-campo-cat">
          <span>{tb.categoria}</span>
          <SelectorCategoria grupos={grupos} valor={subValida ? sub : ""} onCambio={setSub} deshabilitado={cats === null} />
        </div>
        <label className="bd-campo" htmlFor={`${id}-fecha`}>
          <span>{tb.fecha}</span>
          <input id={`${id}-fecha`} type="date" value={fecha} max={hoy} onChange={(e) => setFecha(e.target.value)} />
        </label>
        <label className="bd-campo" htmlFor={`${id}-nota`}>
          <span>{tb.descripcion}</span>
          <input id={`${id}-nota`} value={nota} maxLength={120} autoComplete="off" onChange={(e) => setNota(e.target.value)} />
        </label>
      </div>

      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : !listo ? (
        <p className="bd-pista">{tb.faltaAprobar}</p>
      ) : null}

      {confirmando ? (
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
          <button className="btn-s bd-descartar" type="button" disabled={!!ocupado} onClick={() => setConfirmando(true)}>
            <Trash2 size={15} aria-hidden={true} focusable={false} />
            {t.app.descartar}
          </button>
          {sucio ? (
            <button className="btn-s" type="button" disabled={!!ocupado || (cambios.importe === undefined && importe !== ini.importe)} onClick={() => void guardar()}>
              {tb.guardarCambios}
            </button>
          ) : null}
          <button className="btn-p bd-aprobar" type="submit" disabled={!listo || !!ocupado} aria-busy={ocupado === "aprobar"}>
            <Check size={16} aria-hidden={true} focusable={false} />
            {tb.aprobar}
          </button>
        </div>
      )}
    </form>
  );
}
