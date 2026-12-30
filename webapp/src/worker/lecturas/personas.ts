/**
 * Personas (lote 7 de la auditoría del 16-dic-2026): quién te debe y a quién le debes, sumando todos tus grupos. Port de
 * `CompartidoPersonasLogic`, `CompartidoPersonDetailLogic` y `PrestamosLogic`, con los números de sus pruebas en
 * `test/personas.test.ts`.
 *
 * - Dos miembros de grupos distintos son la MISMA persona solo por su cuenta, nunca por el nombre.
 * - El neto suma las deudas que cada grupo ya enseña, con SUS opciones, archivados incluidos: archivar no salda.
 * - «Liquidada» es neto cero con algún gasto o pago contigo; quien solo comparte grupo no sale.
 * - En el detalle las cifras van en céntimos enteros: lo que se salda grupo a grupo suma exactamente el total.
 *
 * Sin red ni sesión: lo importan el servidor (`groups.ts`) y la página (`Personas.tsx`).
 */
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { round2, type Debt } from "../../../../shared-core/src/logic/groupBalances";

/** El nombre con el que llega quien borró su cuenta (`SplitMember.deletedUserSentinel`). */
const ELIMINADO = "__deleted_user__";

// ─── La lista ──────────────────────────────────────────────────────────────────────────────────────────────────

export interface Miembro {
  id: string;
  nombre: string;
  /** La cuenta que identifica a la persona entre grupos; `null` si no tiene (añadida a mano). */
  cuenta: string | null;
}

export interface GrupoConPersonas {
  id: string;
  nombre: string;
  /** El grupo es una persona (`is_person`): lo compartido fuera de un grupo. */
  esPersona: boolean;
  miembros: Miembro[];
  mios: ReadonlySet<string>;
  /** Las deudas como las enseña el grupo (simplificadas o no, convertidas o no). */
  deudas: Debt[];
  /** Con quién tuve algún gasto o pago aquí, aunque hoy estemos a mano. */
  tratados: ReadonlySet<string>;
}

export interface Persona {
  clave: string;
  nombre: string;
  /** Dónde compartes con ella, en el orden de los grupos. `null`: fuera de un grupo («Sin grupo»). */
  grupos: (string | null)[];
  /** Por divisa: positivo, te debe; negativo, le debes. Sin las divisas en cero. */
  neto: Record<string, number>;
  membresias: { grupo: string; miembro: string }[];
}

/** La cuenta de un miembro: la de Yala; sin ella, la de iCloud. Quien borró su cuenta no tiene nada que lo junte con nadie. */
export function cuentaDe(usuario: string | null, icloud: string | null, nombre: string): string | null {
  if (nombre === ELIMINADO) return null;
  return usuario ? `u:${usuario}` : icloud ? `ck:${icloud}` : null;
}

/** Con quién tuve algún gasto o pago en un grupo (`interactedMemberIDs`). */
export function tratadosDe(
  mios: ReadonlySet<string>,
  gastos: readonly { id: string; pago: string }[],
  partes: readonly { gasto: string; miembro: string }[],
  pagos: readonly { de: string; a: string }[],
): Set<string> {
  const out = new Set<string>();
  const porGasto = new Map<string, string[]>();
  for (const p of partes) {
    const entre = porGasto.get(p.gasto);
    if (entre) entre.push(p.miembro);
    else porGasto.set(p.gasto, [p.miembro]);
  }
  for (const g of gastos) {
    const entre = porGasto.get(g.id) ?? [];
    if (mios.has(g.pago)) for (const m of entre) out.add(m);
    else if (entre.some((m) => mios.has(m))) out.add(g.pago);
  }
  for (const p of pagos) {
    if (mios.has(p.de)) out.add(p.a);
    if (mios.has(p.a)) out.add(p.de);
  }
  for (const m of mios) out.delete(m);
  return out;
}

const porNombre = new Intl.Collator("es", { numeric: true });

/** Las personas con algo pendiente (de mayor a menor; al final, las recién añadidas) y las liquidadas, por nombre. */
export function personas(grupos: readonly GrupoConPersonas[]): { activas: Persona[]; liquidadas: Persona[] } {
  const todas = new Map<string, Persona>();
  const tratadas = new Set<string>();
  const nuevas = new Set<string>();
  for (const g of grupos) {
    const porId = new Map(g.miembros.map((m) => [m.id, m]));
    const persona = (id: string): Persona | null => {
      const m = porId.get(id);
      if (!m || g.mios.has(id)) return null;
      const clave = m.cuenta ? `cuenta:${m.cuenta}` : `grupo:${g.id}:${m.id}`;
      const p = todas.get(clave) ?? { clave, nombre: m.nombre, grupos: [], neto: {}, membresias: [] };
      todas.set(clave, p);
      if (!p.membresias.some((x) => x.grupo === g.id && x.miembro === id)) p.membresias.push({ grupo: g.id, miembro: id });
      const donde = g.esPersona ? null : g.nombre;
      if (!p.grupos.includes(donde)) p.grupos.push(donde);
      return p;
    };
    const sumar = (id: string, divisa: string, importe: number) => {
      const p = persona(id);
      if (!p) return;
      p.neto[divisa] = (p.neto[divisa] ?? 0) + importe;
      tratadas.add(p.clave);
    };
    for (const d of g.deudas) {
      if (g.mios.has(d.to)) sumar(d.from, d.currency, d.amount);
      else if (g.mios.has(d.from)) sumar(d.to, d.currency, -d.amount);
    }
    for (const id of g.tratados) {
      const p = persona(id);
      if (p) tratadas.add(p.clave);
    }
    // Una persona recién añadida, sin gastos todavía, también sale: se acaba de dar de alta y se busca ahí.
    if (g.esPersona) {
      for (const m of g.miembros) {
        const p = persona(m.id);
        if (p) nuevas.add(p.clave);
      }
    }
  }
  const activas: Persona[] = [];
  const recientes: Persona[] = [];
  const liquidadas: Persona[] = [];
  for (const p of todas.values()) {
    p.neto = Object.fromEntries(Object.entries(p.neto).map(([d, v]) => [d, round2(v)] as const).filter(([, v]) => v !== 0));
    if (tratadas.has(p.clave)) (Object.keys(p.neto).length > 0 ? activas : liquidadas).push(p);
    else if (nuevas.has(p.clave)) recientes.push(p);
  }
  const mayor = (p: Persona) => Math.max(...Object.values(p.neto).map(Math.abs));
  const alfabetico = (a: Persona, b: Persona) => porNombre.compare(a.nombre, b.nombre);
  activas.sort((a, b) => mayor(b) - mayor(a) || alfabetico(a, b));
  return { activas: [...activas, ...recientes.sort(alfabetico)], liquidadas: liquidadas.sort(alfabetico) };
}

/** Las líneas de la tarjeta, una por divisa: primero lo que debes. */
export function filasDe(p: Persona): { divisa: string; importe: number; sentido: "debes" | "teDebe" }[] {
  return Object.entries(p.neto)
    .map(([divisa, v]) => ({ divisa, importe: Math.abs(v), sentido: v < 0 ? ("debes" as const) : ("teDebe" as const) }))
    .sort((a, b) => (a.sentido === b.sentido ? (a.divisa < b.divisa ? -1 : 1) : a.sentido === "debes" ? -1 : 1));
}

// ─── El detalle ────────────────────────────────────────────────────────────────────────────────────────────────

/** Qué se mira: todo, un grupo (su id) o lo que no está en un grupo. */
export const TODOS = "todos";
export const SIN_GRUPO = "sin-grupo";

/** Un grupo que compartes con la persona, con sus deudas ya calculadas. */
export interface Corte {
  grupo: string;
  nombre: string;
  esPersona: boolean;
  /** Mi clave en este grupo; sin ella no hay nada mío que contar. */
  yo: string | null;
  /** Las claves de la persona en este grupo. */
  suyos: readonly string[];
  deudas: readonly Debt[];
  /** El grupo pasa sus deudas a una moneda: sus cifras son aproximadas. */
  convertido: boolean;
}

/** «Todos», cada grupo en su orden y «Sin grupo» al final. */
export function filtrosDe(cortes: readonly Corte[]): string[] {
  return [TODOS, ...cortes.filter((c) => !c.esPersona).map((c) => c.grupo), ...(cortes.some((c) => c.esPersona) ? [SIN_GRUPO] : [])];
}

/** Un filtro que ya no existe vuelve a «Todos». */
export function filtroValido(filtro: string | undefined, cortes: readonly Corte[]): string {
  return filtro && filtrosDe(cortes).includes(filtro) ? filtro : TODOS;
}

/** Los cortes de un filtro, con lo que no está en un grupo al final. */
export function enFiltro<T extends Corte>(cortes: readonly T[], filtro: string): T[] {
  const dentro = cortes.filter((c) => filtro === TODOS || (filtro === SIN_GRUPO ? c.esPersona : c.grupo === filtro && !c.esPersona));
  return [...dentro.filter((c) => !c.esPersona), ...dentro.filter((c) => c.esPersona)];
}

/** Las deudas entre tú y la persona, y de nadie más. */
export function deudasDelPar(c: Corte): Debt[] {
  if (c.yo === null) return [];
  return c.deudas.filter((d) => (d.from === c.yo && c.suyos.includes(d.to)) || (d.to === c.yo && c.suyos.includes(d.from)));
}

type Centimos = Record<string, number>;

export const centimos = (importe: number) => Math.round(round2(importe) * 100);
const sinCeros = (x: Centimos): Centimos => Object.fromEntries(Object.entries(x).filter(([, v]) => v !== 0));
const porDivisa = (x: Centimos) => Object.entries(x).sort(([a], [b]) => (a < b ? -1 : 1));

/** Céntimos por divisa entre los dos en UN grupo: positivo, te debe. */
export function netoDelPar(c: Corte): Centimos {
  const out: Centimos = {};
  for (const d of deudasDelPar(c)) out[d.currency] = (out[d.currency] ?? 0) + (d.to === c.yo ? 1 : -1) * centimos(d.amount);
  return sinCeros(out);
}

/** El desglose por grupo, sin los que están a cero. */
export function desglose<T extends Corte>(cortes: readonly T[], filtro: string): { corte: T; neto: Centimos }[] {
  return enFiltro(cortes, filtro)
    .map((corte) => ({ corte, neto: netoDelPar(corte) }))
    .filter((f) => Object.keys(f.neto).length > 0);
}

/** El neto del filtro: la suma de su desglose, divisa a divisa. */
export function neto(cortes: readonly Corte[], filtro: string): Centimos {
  const out: Centimos = {};
  for (const f of desglose(cortes, filtro)) for (const [d, v] of Object.entries(f.neto)) out[d] = (out[d] ?? 0) + v;
  return sinCeros(out);
}

export interface Cifra {
  teDebe: { divisa: string; importe: number }[];
  debes: { divisa: string; importe: number }[];
}

/** Lo que te falta cobrar de una venta en cuotas a esta persona. */
export interface VentaALaPersona {
  id: string;
  titulo: string;
  divisa: string;
  faltan: number;
}

/**
 * Las ventas que enseña un filtro (`VentasEnFicha`): viven en el grupo de ustedes dos, así que salen en «Todos» y en «Sin grupo».
 * Una venta no es un gasto de grupo ni un préstamo: no entra en los saldos de los grupos ni en lo que se salda.
 */
export const ventasEnFiltro = <V extends VentaALaPersona>(ventas: readonly V[] | undefined, filtro: string): V[] =>
  filtro === TODOS || filtro === SIN_GRUPO ? (ventas ?? []).filter((v) => centimos(v.faltan) > 0) : [];

/** La cifra grande: lo que te debe y lo que le debes, en positivo y por divisa. Con lo que falta cobrar de sus ventas. */
export function cifra(cortes: readonly Corte[], filtro: string, ventas: readonly VentaALaPersona[] = []): Cifra {
  const suma = neto(cortes, filtro);
  for (const v of ventasEnFiltro(ventas, filtro)) suma[v.divisa] = (suma[v.divisa] ?? 0) + centimos(v.faltan);
  const total = porDivisa(sinCeros(suma));
  const lado = (signo: 1 | -1) => total.filter(([, v]) => v * signo > 0).map(([divisa, v]) => ({ divisa, importe: (v * signo) / 100 }));
  return { teDebe: lado(1), debes: lado(-1) };
}

/** En un grupo te debe y en otro le debes: «Tú no le debes nada» sería falso. */
export function sentidosOpuestos(cortes: readonly Corte[], filtro: string): boolean {
  const v = desglose(cortes, filtro).flatMap((f) => Object.values(f.neto));
  return v.some((x) => x > 0) && v.some((x) => x < 0);
}

/** Las divisas de la cifra que llevan «≈»: lo que aportan los grupos que convierten, contra el neto que se enseña. */
export function divisasAproximadas(cortes: readonly Corte[], filtro: string): Set<string> {
  const aprox: Centimos = {};
  for (const f of desglose(cortes, filtro)) {
    if (f.corte.convertido) for (const [d, v] of Object.entries(f.neto)) aprox[d] = (aprox[d] ?? 0) + Math.abs(v);
  }
  const total = neto(cortes, filtro);
  return new Set(Object.keys(aprox).filter((d) => marksApproximate(aprox[d]! / 100, (total[d] ?? 0) / 100)));
}

export interface PagoPendiente<T extends Corte = Corte> {
  corte: T;
  divisa: string;
  importe: number;
  de: string;
  a: string;
  /** `true` si pagas tú. */
  pagasTu: boolean;
}

/** Los pagos que dejan a mano lo del filtro: uno por grupo y divisa, cada uno en su sentido. */
export function porSaldar<T extends Corte>(cortes: readonly T[], filtro: string): PagoPendiente<T>[] {
  return desglose(cortes, filtro).flatMap(({ corte, neto: n }) =>
    porDivisa(n).flatMap(([divisa, v]) => {
      const { yo } = corte;
      const pagasTu = v < 0;
      // Con cuál de sus claves: la que aparece en las deudas de esa divisa, si un grupo migrado le dejó dos.
      const deuda = deudasDelPar(corte).find((d) => d.currency === divisa && (pagasTu ? d.from : d.to) === yo);
      if (yo === null || !deuda) return [];
      return [{ corte, divisa, importe: Math.abs(v) / 100, de: deuda.from, a: deuda.to, pagasTu }];
    }),
  );
}

/** Un gasto es «con la persona» si están los dos: pagó uno y el otro tiene parte, o los dos la tienen. */
export function esGastoConElla(pago: string, entre: readonly string[], yo: string | null, suyos: readonly string[]): boolean {
  const todos = [...entre, pago];
  return yo !== null && todos.includes(yo) && todos.some((m) => suyos.includes(m));
}

/** Un pago es «con la persona» si va de uno al otro. */
export function esPagoConElla(de: string, a: string, yo: string | null, suyos: readonly string[]): boolean {
  return yo !== null && ((de === yo && suyos.includes(a)) || (a === yo && suyos.includes(de)));
}

// ─── Los préstamos ─────────────────────────────────────────────────────────────────────────────────────────────

/** Un pago confirmado entre tú y la persona. */
export interface PagoConElla {
  id: string;
  /** Lo pagaste tú. */
  deMi: boolean;
  importe: number;
  divisa: string;
  /** Instante ISO. */
  fecha: string;
  esPrestamo: boolean;
  fechaAcordada: string | null;
  nota: string | null;
}

export interface Prestamo {
  id: string;
  /** Le prestaste (te debe) o te prestó (le debes). */
  sentido: "lePreste" | "mePresto";
  importe: number;
  abonado: number;
  pendiente: number;
  divisa: string;
  fecha: string;
  fechaAcordada: string | null;
  nota: string | null;
  /** Los abonos que le tocaron, en orden: cuánto y cuándo. */
  abonos: { pago: string; importe: number; fecha: string }[];
}

/**
 * Los préstamos con lo que cada uno lleva abonado, del más viejo al más nuevo. Un abono es un pago normal en sentido
 * contrario: paga primero el más viejo, y uno anterior al préstamo no lo paga (pagaba otra cosa).
 */
export function prestamos(pagos: readonly PagoConElla[]): Prestamo[] {
  const ms = (p: PagoConElla) => Date.parse(p.fecha);
  const orden = [...pagos].sort((a, b) => ms(a) - ms(b) || (a.id < b.id ? -1 : 1));
  const abonos = orden.filter((p) => !p.esPrestamo).map((pago) => ({ pago, queda: centimos(pago.importe) }));
  return orden
    .filter((p) => p.esPrestamo)
    .map((p) => {
      const total = centimos(p.importe);
      let falta = total;
      const suyos: Prestamo["abonos"] = [];
      for (const a of abonos) {
        if (a.pago.deMi === p.deMi || a.pago.divisa !== p.divisa || ms(a.pago) < ms(p)) continue;
        const usa = Math.min(falta, a.queda);
        if (usa > 0) suyos.push({ pago: a.pago.id, importe: usa / 100, fecha: a.pago.fecha });
        a.queda -= usa;
        falta -= usa;
      }
      const { id, importe, divisa, fecha, fechaAcordada, nota } = p;
      return { id, sentido: p.deMi ? "lePreste" : "mePresto", importe, abonado: (total - falta) / 100, pendiente: falta / 100, divisa, fecha, fechaAcordada, nota, abonos: suyos };
    });
}

/**
 * Los pagos que no son gasto ni ingreso (`PrestamosEnEstadisticas.pagosDePrestamo`): los préstamos y los que devuelven uno
 * ENTERO. Un abono que sobra no: lo que sobra paga otra cosa.
 */
export function pagosDePrestamo(pagos: readonly PagoConElla[]): Set<string> {
  const lista = prestamos(pagos);
  const aplicado = new Map<string, number>();
  for (const a of lista.flatMap((p) => p.abonos)) aplicado.set(a.pago, (aplicado.get(a.pago) ?? 0) + centimos(a.importe));
  const enteros = pagos.filter((p) => !p.esPrestamo && aplicado.get(p.id) === centimos(p.importe));
  return new Set([...lista.map((p) => p.id), ...enteros.map((p) => p.id)]);
}

/**
 * Lo que queda del neto de una divisa (en céntimos) al quitarle los préstamos abiertos: con ellos suma exactamente el neto.
 * `null`: sin préstamos abiertos en esa divisa no hay nada que partir.
 */
export function restoSinPrestamos(netoCentimos: number, divisa: string, lista: readonly Prestamo[]): number | null {
  const abiertos = lista.filter((p) => p.divisa === divisa && p.pendiente > 0);
  if (abiertos.length === 0) return null;
  return abiertos.reduce((n, p) => n - (p.sentido === "lePreste" ? 1 : -1) * centimos(p.pendiente), netoCentimos);
}
