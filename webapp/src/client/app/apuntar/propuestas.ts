/**
 * Lo que la hoja de «Apuntar con IA» decide sin pintar nada: cómo nace cada tarjeta, qué se hace con lo pendiente al cerrar
 * (NUEVO-41) y cómo se añade una regla recordada (NUEVO-47). Aparte de `CapturaIA.tsx` para probarlo sin la interfaz.
 */
import { mismaCondicion, REGLAS_MAX, type CuentaConReglas, type Regla } from "../../../worker/lecturas/reglasCaptura";
import { sinRepetidos } from "../../../worker/lecturas/repetidosDeCaptura";
import type { DatosRegla, Propuesta } from "../api";
import { todayKey } from "../format";
import { importeDeLaCuenta } from "../importe";

/** Una propuesta mientras se revisa: los campos como los edita la persona, y su estado de guardado. */
export interface Borrador {
  clave: number;
  tipo: "gasto" | "ingreso";
  importe: string;
  divisa: string | null;
  fecha: string;
  descripcion: string;
  /** Vacía: no se supo cuál es y falta elegirla. */
  cuenta: string;
  /** Por qué se eligió esa cuenta. `null` si no se eligió o la cambió la persona. */
  cuentaPor: Propuesta["cuentaPor"];
  /** Las palabras del medio de pago, para ofrecer recordarlas. */
  pago: string | null;
  subcategoria: string;
  etiquetas: string[];
  /** Dichas y que no existen: se crean al guardar. */
  etiquetasNuevas: string[];
  /** La puesta a mano; `null`: la de la categoría. */
  necesidad: string | null;
  estado: "editando" | "guardando" | "guardado" | "bandeja";
  error: string | null;
  /** Desmarcada: al guardar las marcadas, va a la Bandeja (NUEVO-46). */
  fuera?: boolean;
}

/** De la propuesta de la IA a la tarjeta. Sin cuenta reconocida nace vacía: nunca se pone la primera de la lista. */
export function borradorDe(p: Propuesta, clave: number, visibles: { cuentas: ReadonlySet<string>; subcategorias: ReadonlySet<string> }, hoy = todayKey()): Borrador {
  const cuenta = p.cuenta && visibles.cuentas.has(p.cuenta) ? p.cuenta : "";
  return {
    clave,
    tipo: p.tipo,
    importe: p.importe === null ? "" : p.importe.toFixed(2),
    divisa: p.divisa,
    fecha: p.fecha > hoy ? hoy : p.fecha,
    descripcion: p.descripcion,
    cuenta,
    cuentaPor: cuenta ? p.cuentaPor : null,
    pago: p.pago,
    subcategoria: p.subcategoria && visibles.subcategorias.has(p.subcategoria) ? p.subcategoria : "",
    etiquetas: p.etiquetas,
    etiquetasNuevas: p.etiquetasNuevas,
    necesidad: null,
    estado: "editando",
    error: null,
  };
}

export const sinGuardar = (b: Borrador): boolean => b.estado === "editando" || b.estado === "guardando";

/** Lo pendiente al cerrar: a la Bandeja va lo que tiene monto; lo demás no cabe ahí (un borrador exige monto). */
export function alCerrar(borradores: readonly Borrador[]): { aBandeja: Borrador[]; sinMonto: Borrador[] } {
  const quedan = borradores.filter((b) => b.estado === "editando");
  return {
    aBandeja: quedan.filter((b) => importeDeLaCuenta(b.importe) !== null),
    sinMonto: quedan.filter((b) => importeDeLaCuenta(b.importe) === null),
  };
}

/** El borrador de la Bandeja (`/api/borradores`). `null` sin monto. Las etiquetas y la necesidad no caben en él. */
export function cuerpoDeBandeja(b: Borrador, divisa: string): Record<string, unknown> | null {
  const importe = importeDeLaCuenta(b.importe);
  if (importe === null) return null;
  return { tipo: b.tipo, importe, divisa, descripcion: b.descripcion.trim(), fecha: b.fecha, cuenta: b.cuenta || null, subcategoria: b.subcategoria || null };
}

// ─── Revisar varios (NUEVO-46), como `MultiDraftReviewLogic` de la app ──────────────────────────────────────────

/** Las que guarda el botón: marcadas y aún por guardar. */
export const marcadas = (bs: readonly Borrador[]): Borrador[] => bs.filter((b) => sinGuardar(b) && !b.fuera);
export const estaCompleta = (b: Borrador): boolean => importeDeLaCuenta(b.importe) !== null && b.cuenta !== "" && b.subcategoria !== "";

/** Lo que suman, sin signo como el monto de cada tarjeta. `null` si mezclan monedas: soles con dólares no es un total. */
export function sumaDe(bs: readonly Borrador[], divisaDe: (b: Borrador) => string): { total: number; divisa: string } | null {
  const divisas = [...new Set(bs.map(divisaDe))];
  if (divisas.length !== 1) return null;
  return { total: Math.round(bs.reduce((s, b) => s + (importeDeLaCuenta(b.importe) ?? 0), 0) * 100) / 100, divisa: divisas[0]! };
}

/** Un bloque por día, del más reciente al más antiguo; dentro, en el orden en que llegaron. */
export function porDia(bs: readonly Borrador[]): { fecha: string; suyas: Borrador[] }[] {
  const dias = [...new Set(bs.map((b) => b.fecha))].sort((a, b) => (a < b ? 1 : -1));
  return dias.map((fecha) => ({ fecha, suyas: bs.filter((b) => b.fecha === fecha) }));
}

/** Suma otra lectura a lo que ya se ve, sin repetir lo que ya estaba (`DraftDeduplicationService`). */
export function sumarLectura(ya: readonly Borrador[], nuevos: readonly Borrador[]): { borradores: Borrador[]; repetidos: number } {
  const comparable = (b: Borrador) => ({ b, tipo: b.tipo, importe: importeDeLaCuenta(b.importe), divisa: b.divisa, fecha: b.fecha, descripcion: b.descripcion });
  const { unicos, repetidos } = sinRepetidos(nuevos.map(comparable), ya.map(comparable));
  return { borradores: [...ya, ...unicos.map((u) => u.b)], repetidos: repetidos.lectura + repetidos.bandeja };
}

const comoDatos = (rs: readonly Regla[]): DatosRegla[] => rs.map((r) => ({ id: r.id, tipo: r.tipo, valor: r.valor, modo: r.modo }));

export type Recuerdo =
  | { que: "ya" }
  | { que: "llena" }
  /** La misma regla apunta a otra cuenta: se pregunta antes de pasarla. */
  | { que: "enOtra"; otra: string; guardar: { cuenta: string; reglas: DatosRegla[] }[] }
  | { que: "nueva"; guardar: { cuenta: string; reglas: DatosRegla[] }[] };

/** Qué hay que guardar para recordar `regla` en `cuenta` (la tarjeta, si es una de sus líneas). */
export function recordarEn(cuentas: readonly CuentaConReglas[], cuenta: string, regla: Pick<Regla, "tipo" | "valor" | "modo">): Recuerdo {
  const suya = cuentas.find((c) => c.id === cuenta);
  if (suya?.reglas.some((r) => mismaCondicion(r, regla))) return { que: "ya" };
  if ((suya?.reglas.length ?? 0) >= REGLAS_MAX) return { que: "llena" };
  const anadir = { cuenta, reglas: [...comoDatos(suya?.reglas ?? []), { ...regla }] };
  const otra = cuentas.find((c) => c.id !== cuenta && c.reglas.some((r) => mismaCondicion(r, regla)));
  if (!otra) return { que: "nueva", guardar: [anadir] };
  // Primero se quita de la otra: con la regla en las dos, ninguna decide.
  return { que: "enOtra", otra: otra.nombre, guardar: [{ cuenta: otra.id, reglas: comoDatos(otra.reglas.filter((r) => !mismaCondicion(r, regla))) }, anadir] };
}
