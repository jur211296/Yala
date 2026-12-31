/**
 * Cómo se reparte un gasto de grupo (YAL-902): los cuatro modos de la app, las opciones rápidas de un grupo de dos y la
 * categoría. Lo usan «Nuevo gasto» y «Editar gasto», para que las dos hojas repartan igual.
 *
 * Las cuentas son las del iPhone (`shared-core/src/logic/groupSplitModes.ts`); aquí solo está lo que se elige y se escribe.
 * Como en la app: en partes iguales participan los marcados; en los demás modos, quien tiene un valor escrito. Al cambiar el
 * importe se conserva el modo, y en «Monto exacto» lo escrito no se toca: la insignia dice lo que falta o sobra.
 */
import { useId, type ReactNode } from "react";
import { texts } from "../i18n";
import { tReparto as tr } from "../i18n/areas/grupos-reparto";
import { equalSplit, enOrden } from "../../../../shared-core/src/logic/groupSplit";
import {
  cambiarDeModo, esModoDeReparto, importesDe, loQueFalta, MODOS_DE_REPARTO, numeroEscrito, pistaDe, quienesParticipan, repartir, valoresGuardados,
  type ModoDeReparto, type Parte, type Valores,
} from "../../../../shared-core/src/logic/groupSplitModes";
import type { GrupoDetalle } from "./api";
import { moneyCompleto } from "./format";
import { gruposDe } from "./bandejaMotor";
import { useCategorias, type Cats } from "./categorias";
import { opcionesDe, SelectorCategoria } from "./apuntar/SelectorCategoria";
import { normalizar } from "./apuntar/sugerencias";
import "./apuntar/apuntar.css";
import "./grupos-detalle.css";

const t = texts();

export interface Reparto {
  modo: ModoDeReparto;
  /** Quiénes participan en partes iguales. */
  marcados: readonly string[];
  /** Lo escrito en los demás modos, por persona. */
  valores: Valores;
}

/** Un gasto nuevo, en el reparto por defecto del grupo y entre todos. */
export function repartoNuevo(porDefecto: string | undefined, claves: readonly string[]): Reparto {
  const modo = esModoDeReparto(porDefecto) ? porDefecto : "equal";
  return { modo, marcados: claves, valores: cambiarDeModo("equal", modo, 0, claves, {}, "") };
}

/** Un gasto guardado, en su modo y con sus porcentajes, proporciones o montos. */
export function repartoGuardado(g: Pick<GrupoDetalle["gastos"][number], "tipoGuardado" | "reparto" | "partes" | "importe" | "pagadoPorClave">, orden: readonly string[]): Reparto {
  const con = new Map(g.partes.filter((p) => p.clave && p.importe > 0.0049).map((p) => [p.clave!, p.importe]));
  const marcados = enOrden([...con.keys()], orden);
  const modo = esModoDeReparto(g.tipoGuardado) ? g.tipoGuardado : g.reparto.tipo === "equal" ? "equal" : "exact";
  return { modo, marcados, valores: valoresGuardados(modo, marcados.map((member) => ({ member, amount: con.get(member)! })), g.importe, g.pagadoPorClave ?? "") };
}

/** Quiénes participan, en el orden en que la app reparte los céntimos. */
export function participan(r: Reparto, orden: readonly string[]): string[] {
  return enOrden(quienesParticipan(r.modo, r.modo === "equal" ? r.marcados : orden, r.valores), orden);
}

/** La parte de cada uno, o `null` si falta el importe o el reparto no cuadra. */
export function partesDelReparto(r: Reparto, total: number | null, orden: readonly string[]): Parte[] | null {
  return total === null ? null : repartir(r.modo, total, participan(r, orden), r.valores);
}

/** Pasar a otro modo sin perder lo repartido: 70 y 30 de 100 son 70 % y 30 %. */
export function conModo(r: Reparto, modo: ModoDeReparto, total: number | null, orden: readonly string[], paga: string): Reparto {
  if (r.modo === modo) return r;
  const claves = participan(r, orden);
  return { modo, marcados: claves.length > 0 ? claves : orden, valores: cambiarDeModo(r.modo, modo, total ?? 0, claves, r.valores, paga) };
}

/** ¿Es el mismo reparto? Con el mismo importe, un gasto guardado conserva entonces sus partes al céntimo (GRU-03). */
export function mismoReparto(a: Reparto, b: Reparto, orden: readonly string[]): boolean {
  if (a.modo !== b.modo) return false;
  const [x, y] = [participan(a, orden), participan(b, orden)];
  return x.length === y.length && x.every((k, i) => k === y[i] && (a.modo === "equal" || numeroEscrito(a.valores[k]) === numeroEscrito(b.valores[k])));
}

export type Insignia = { caso: "cuadra" } | { caso: "falta" | "sobra"; cuanto: number };
/** Lo que dice la insignia. `null`: en partes iguales no hace falta, y sin importe o con algo ilegible no se sabe. */
export function insigniaDe(r: Reparto, total: number | null, orden: readonly string[]): Insignia | null {
  if (r.modo === "equal" || (r.modo === "exact" && total === null)) return null;
  const claves = participan(r, orden);
  if (repartir(r.modo, total ?? 100, claves, r.valores)) return { caso: "cuadra" };
  const falta = loQueFalta(r.modo, total ?? 100, claves, r.valores);
  return falta ? { caso: falta > 0 ? "falta" : "sobra", cuanto: Math.abs(falta) } : null;
}

/** Lo que va en el envío: en partes iguales, quiénes; en los demás, cuánto le toca a cada uno y el modo. */
export function cuerpoDelReparto(r: Reparto, partes: readonly Parte[]): { participantes: string[] } | { partes: { clave: string; importe: number }[]; reparto: ModoDeReparto } {
  if (r.modo === "equal") return { participantes: partes.map((p) => p.member) };
  return { reparto: r.modo, partes: partes.map((p) => ({ clave: p.member, importe: p.amount })) };
}

/** Por qué no se puede guardar el reparto, con la pista de su modo. */
export function errorDelReparto(r: Reparto): string {
  return r.modo === "exact" ? tr.pistaExact : r.modo === "percentage" ? tr.pistaPercentage : r.modo === "shares" ? tr.pistaShares : t.grp.errores.participantes!;
}

// ─── Grupo de dos: las opciones rápidas (`TwoPersonSplitOptions`) ───────────────────────────────────────────────

export interface Rapida {
  id: "tuMitad" | "tuTodo" | "otroMitad" | "otroTodo";
  paga: string;
  marcados: string[];
}

/** Las cuatro: quién pagó, por si es a partes iguales o todo del otro. Todas son partes iguales entre quienes participan. */
export function opcionesRapidas(yo: string, otra: string): Rapida[] {
  return [
    { id: "tuMitad", paga: yo, marcados: [yo, otra] },
    { id: "tuTodo", paga: yo, marcados: [otra] },
    { id: "otroMitad", paga: otra, marcados: [yo, otra] },
    { id: "otroTodo", paga: otra, marcados: [yo] },
  ];
}

/** La opción rápida que corresponde a lo elegido, o `null` si es un reparto propio. */
export function rapidaDe(r: Reparto, paga: string, yo: string, otra: string): Rapida | null {
  if (r.modo !== "equal") return null;
  return opcionesRapidas(yo, otra).find((o) => o.paga === paga && o.marcados.length === r.marcados.length && o.marcados.every((k) => r.marcados.includes(k))) ?? null;
}

export interface PersonaDeReparto {
  clave: string;
  /** «Tú», o su nombre. */
  etiqueta: string;
  esTu: boolean;
}

/** Las dos personas de un grupo de dos, contigo; `null` en cualquier otro. */
export function pareja(personas: readonly PersonaDeReparto[]): { yo: PersonaDeReparto; otra: PersonaDeReparto } | null {
  const yo = personas.find((p) => p.esTu);
  const otra = personas.find((p) => !p.esTu);
  return personas.length === 2 && yo && otra ? { yo, otra } : null;
}

export function OpcionesRapidas({ yo, otra, reparto, paga, total, divisa, orden, onElegir, onMas }: {
  yo: PersonaDeReparto;
  otra: PersonaDeReparto;
  reparto: Reparto;
  paga: string;
  total: number | null;
  divisa: string;
  orden: readonly string[];
  onElegir: (r: Reparto, paga: string) => void;
  onMas: () => void;
}) {
  const id = useId();
  const elegida = rapidaDe(reparto, paga, yo.clave, otra.clave);
  const opciones = opcionesRapidas(yo.clave, otra.clave);
  const debe = (o: Rapida) => {
    const deudor = o.paga === yo.clave ? otra.clave : yo.clave;
    const parte = total === null ? null : equalSplit(total, enOrden(o.marcados, orden))?.find((p) => p.member === deudor);
    if (!parte) return null;
    const monto = moneyCompleto(parte.amount, divisa);
    return o.paga === yo.clave ? tr.teDebe(otra.etiqueta, monto) : tr.leDebes(otra.etiqueta, monto);
  };
  return (
    <div className="fld rgs-rapidas" role="group" aria-labelledby={id}>
      <span id={id}>{tr.comoSeDividio}</span>
      {[yo, otra].map((quien) => (
        <div className="rgs-par" key={quien.clave}>
          <p>{quien.esTu ? tr.pagasteTu : tr.pago(quien.etiqueta)}</p>
          {opciones.filter((o) => o.paga === quien.clave).map((o) => (
            <button
              key={o.id}
              type="button"
              className="rgs-rapida"
              aria-pressed={elegida?.id === o.id}
              aria-label={[quien.esTu ? tr.pagasteTu : tr.pago(quien.etiqueta), tituloDe(o, otra.etiqueta), debe(o)].filter(Boolean).join(". ")}
              onClick={() => onElegir({ modo: "equal", marcados: o.marcados, valores: {} }, o.paga)}
            >
              <b>{tituloDe(o, otra.etiqueta)}</b>
              <span>{debe(o)}</span>
            </button>
          ))}
        </div>
      ))}
      <button type="button" className="btn-s btn-xs" onClick={onMas}>
        {elegida ? tr.masOpciones : `${tr.personalizado} · ${tr.masOpciones}`}
      </button>
    </div>
  );
}

function tituloDe(o: Rapida, otra: string): string {
  return o.id === "tuTodo" ? tr.todoDe(otra) : o.id === "otroTodo" ? tr.todoTuyo : tr.equal;
}

// ─── El reparto completo ─────────────────────────────────────────────────────────────────────────────────────────

/** Solo lo que puede ser un número; las proporciones son enteras. */
export const soloNumero = (modo: ModoDeReparto, texto: string) => texto.replace(modo === "shares" ? /\D/g : /[^\d.,]/g, "").slice(0, 16);

export function RepartoGasto({ personas, orden, reparto, paga, total, divisa, guardadas, onCambio, onRapidas }: {
  personas: readonly PersonaDeReparto[];
  orden: readonly string[];
  reparto: Reparto;
  paga: string;
  total: number | null;
  divisa: string;
  /** Las partes que ya tenía el gasto, mientras no se toque nada: se enseñan esas y no las recalculadas. */
  guardadas?: ReadonlyMap<string, number> | null;
  onCambio: (r: Reparto) => void;
  /** En un grupo de dos: volver a las opciones rápidas. */
  onRapidas?: () => void;
}) {
  const id = useId();
  const { modo, marcados, valores } = reparto;
  const enElOrden = enOrden(personas.map((p) => p.clave), orden);
  const dentro = participan(reparto, enElOrden);
  const toca = guardadas ? new Map(guardadas) : new Map((partesDelReparto(reparto, total, enElOrden) ?? []).map((p) => [p.member, p.amount]));
  const insignia = insigniaDe(reparto, total, enElOrden);
  const todos = marcados.length === personas.length;
  // Mientras no cuadra, los porcentajes ya dicen cuánto sería.
  if (toca.size === 0 && modo === "percentage" && total !== null) for (const p of importesDe(modo, total, dentro, valores)) toca.set(p.member, p.amount);
  const cuanto = (x: number) => (modo === "percentage" ? `${Number(x.toFixed(2))}%` : moneyCompleto(x, divisa));
  const monto = (k: string): ReactNode => (toca.has(k) ? moneyCompleto(toca.get(k)!, divisa) : "");
  return (
    <fieldset className="fld who-list rgs">
      <legend>{tr.tipo}</legend>
      <div className="seg rgs-modos" role="group" aria-label={tr.tipo}>
        {MODOS_DE_REPARTO.map((m) => (
          <button key={m} type="button" aria-pressed={modo === m} onClick={() => onCambio(conModo(reparto, m, total, enElOrden, paga))}>
            {tr[m]}
          </button>
        ))}
      </div>
      {modo === "equal" ? (
        <div className="rgs-cab">
          <span>{t.grp.entre}</span>
          <button type="button" className="btn-s btn-xs" onClick={() => onCambio({ ...reparto, marcados: todos ? [] : enElOrden })}>
            {todos ? tr.ninguno : tr.todos}
          </button>
        </div>
      ) : (
        <p className="rgs-pista" id={`${id}-pista`}>
          {errorDelReparto(reparto)}
        </p>
      )}
      {personas.map((p) => {
        const k = p.clave;
        if (modo === "equal") {
          const on = marcados.includes(k);
          return (
            <label className="who" key={k}>
              <input type="checkbox" checked={on} onChange={() => onCambio({ ...reparto, marcados: on ? marcados.filter((x) => x !== k) : [...marcados, k] })} />
              <span className="t">{p.etiqueta}</span>
              <span className="amt">{on ? monto(k) : ""}</span>
            </label>
          );
        }
        const escrito = valores[k] ?? "";
        const pista = pistaDe(modo, k, enElOrden, valores, total ?? 0);
        // En monto exacto lo que le toca es lo escrito: solo se dice si, por ser la única persona, le toca todo.
        const debajo = modo !== "exact" || (dentro.length === 1 && toca.has(k) && numeroEscrito(escrito) !== toca.get(k)) ? monto(k) : "";
        return (
          <label className="who rgs-fila" key={k}>
            <span className="t">
              {p.etiqueta}
              {debajo ? <small>{debajo}</small> : null}
            </span>
            <span className="rgs-valor">
              <input
                inputMode={modo === "shares" ? "numeric" : "decimal"}
                autoComplete="off"
                aria-label={`${tr[modo]}: ${p.etiqueta}`}
                aria-describedby={`${id}-pista`}
                placeholder={pista}
                value={escrito}
                onChange={(e) => onCambio({ ...reparto, valores: { ...valores, [k]: soloNumero(modo, e.target.value) } })}
              />
              <span aria-hidden="true">{modo === "percentage" ? "%" : modo === "exact" ? divisa : (numeroEscrito(escrito) ?? 1) === 1 ? tr.parte : tr.partes}</span>
            </span>
          </label>
        );
      })}
      <div className="rgs-pie">
        {onRapidas ? (
          <button type="button" className="btn-s btn-xs" onClick={onRapidas}>
            {tr.opcionesRapidas}
          </button>
        ) : null}
        <span className={insignia ? `rgs-insignia ${insignia.caso}` : "rgs-insignia"} role="status">
          {insignia ? (insignia.caso === "cuadra" ? tr.cuadra : insignia.caso === "falta" ? tr.restante(cuanto(insignia.cuanto)) : tr.sobra(cuanto(insignia.cuanto))) : ""}
        </span>
      </div>
    </fieldset>
  );
}

// ─── La categoría ────────────────────────────────────────────────────────────────────────────────────────────────

/** El id de la subcategoría tuya con ese nombre, o «» si no tienes ninguna. */
export function idDeCategoria(cats: Cats, nombre: string | null): string {
  const n = normalizar(nombre ?? "");
  return n ? (opcionesDe(gruposDe(cats, "gasto")).find((o) => normalizar(o.nombre) === n)?.id ?? "") : "";
}

/**
 * La categoría del gasto. El grupo guarda su NOMBRE, no su id: las categorías son de cada persona. Si la guardada no es una de
 * las tuyas, se enseña igual. Sin categorías (una cuenta solo de Grupos) el campo no sale.
 */
export function CampoCategoria({ nombre, onCambio, deshabilitado }: { nombre: string | null; onCambio: (nombre: string | null) => void; deshabilitado: boolean }) {
  const cats = useCategorias();
  const grupos = gruposDe(cats, "gasto");
  const opciones = opcionesDe(grupos);
  if (opciones.length === 0) return null;
  return (
    <div className="fld rgs-categoria">
      <span>{t.app.categoria}</span>
      <SelectorCategoria
        grupos={grupos}
        valor={idDeCategoria(cats, nombre)}
        onCambio={(id) => onCambio(opciones.find((o) => o.id === id)?.nombre ?? null)}
        deshabilitado={deshabilitado}
        ninguna={tr.sinCategoria}
        vacio={nombre ?? tr.sinCategoria}
      />
    </div>
  );
}
