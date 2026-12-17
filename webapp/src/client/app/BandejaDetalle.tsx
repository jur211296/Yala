/**
 * Un pendiente (o un archivado) de la Bandeja, en lectura (lote 14 de la auditoría del 16-dic-2026). Se abre dentro de la
 * propia hoja de la Bandeja como un paso del historial («Atrás», el del navegador y Esc vuelven a la lista), y enseña lo que el iPhone sabe de él: de dónde llegó (y, si se unió, por dónde
 * más), qué le falta, lo que llegó tal cual (la evidencia), la confianza de lo que se leyó, sus etiquetas y, si es de un
 * grupo, el grupo y quién lo registró. Completarlo, guardarlo o descartarlo sigue en el iPhone, y lo dice.
 *
 * También exporta lo que la lista comparte con el detalle: el nombre del origen, lo que falta y el círculo de la fila.
 */
import { ChevronLeft } from "lucide-react";
import type { Borrador, Falta, Origen } from "../../worker/lecturas/bandeja";
import { deArea } from "../i18n/areas/comun";
import { MARCAS, TEXTOS, type TextosBandeja } from "../i18n/areas/bandeja";
import { texts } from "../i18n";
import { dayLabel, money, shortDate } from "./format";
import { Monto } from "./Monto";
import { Pildora } from "./FilaRegistro";
import { simboloPorNombre, type Simbolo } from "./categorias";
import type { Categoria } from "./api";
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

export function BandejaDetalle({ b, cats, onBack }: { b: Borrador; cats: readonly Categoria[] | null; onBack: () => void }) {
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

      {falta ? <p className="band-falta">{falta}</p> : null}
      {unido ? <p className="bd-linea">{unido}</p> : null}
      {ya ? (
        <p className="bd-ya" aria-label={ya.largo}>
          {ya.corto}
        </p>
      ) : null}

      <dl className="bd-datos">
        <Dato etiqueta={tb.origenLabel}>{nombreDeOrigen(b.origen)}</Dato>
        {b.cuenta ? <Dato etiqueta={tb.cuenta}>{b.cuenta}</Dato> : null}
        {b.categoria ? <Dato etiqueta={tb.categoria}>{b.categoria}</Dato> : null}
        {/* Sin fecha, `dia` es el de llegada: sirve para ordenar la lista, pero no es la fecha del gasto. */}
        {b.date && b.dia ? <Dato etiqueta={tb.fecha}>{dayLabel(b.dia)}</Dato> : null}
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

      {b.estado ? null : <p className="band-nota">{tb.soloLectura}</p>}
    </section>
  );
}
