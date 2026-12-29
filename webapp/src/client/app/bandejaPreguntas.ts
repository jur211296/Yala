/**
 * Las preguntas de la Bandeja (YAL-821): «¿Es el mismo gasto?» y «¿Es tu pago «Netflix»?». El Worker dice todas las parejas
 * posibles; aquí se quitan las que la persona ya contestó con «No» y se elige una por pendiente, con las reglas del iPhone
 * (`InboxSameExpensePairing`, `BandejaPlanificadoMatchLogic.questions`).
 *
 * El «No» se guarda en este navegador, como en la app, que lo guarda en cada teléfono: no viaja con la cuenta. La clave
 * lleva el importe y cuántas fuentes tiene unidas: si algo de eso cambia, se vuelve a preguntar.
 */
import type { Borrador } from "../../worker/lecturas/bandeja";
import type { PagoDePregunta, Preguntas } from "../../worker/lecturas/bandejaLazos";
import { importeDe } from "./bandejaMotor";

type Pareja = Preguntas["parejas"][number];
type PagoPosible = Preguntas["pagos"][number];

export type Pregunta =
  | { tipo: "mismo"; sostiene: Borrador; llega: Borrador }
  /** `suyo`: el pendiente que ese pago ya tenía, si se ve. */
  | { tipo: "pago"; llega: Borrador; pago: PagoDePregunta; suyo: Borrador | null };
/** Una línea de la lista: un pendiente o una pregunta con los suyos dentro. */
export type Elemento = { tipo: "fila"; b: Borrador } | { tipo: "pregunta"; id: string; p: Pregunta };

// ─── Lo ya contestado ─────────────────────────────────────────────────────────────────────────────────────────

const CLAVE = "yala.bandeja.distintos";
const MAXIMO = 300;
const almacen = () => (globalThis as unknown as { localStorage?: { getItem(k: string): string | null; setItem(k: string, v: string): void } }).localStorage;

export function claveDe(b: { sync_id: string; amount: number | string | null; unidoCon?: readonly unknown[] | null }): string {
  const n = importeDe(b.amount);
  const unidos = b.unidoCon?.length ?? 0;
  return `${b.sync_id.toLowerCase()}#${n == null ? "" : Math.round(n * 100)}${unidos > 1 ? `+${unidos}` : ""}`;
}
export const claveDePareja = (a: string, b: string) => [a, b].sort().join("|");
export const claveDePago = (llega: string, pago: string) => `${llega}|pago:${pago.toLowerCase()}`;

export function leerDistintos(): ReadonlySet<string> {
  try {
    const v: unknown = JSON.parse(almacen()?.getItem(CLAVE) ?? "[]");
    return new Set(Array.isArray(v) ? v.filter((x): x is string => typeof x === "string") : []);
  } catch {
    // Sin permiso para guardar datos del sitio, o algo que no es nuestro: se pregunta otra vez.
    return new Set();
  }
}
/** Añade y devuelve el conjunto nuevo. Si el navegador no deja guardar, vale para esta visita. */
export function apuntarDistintos(antes: ReadonlySet<string>, claves: readonly string[]): ReadonlySet<string> {
  const todas = [...new Set([...antes, ...claves])].slice(-MAXIMO);
  try {
    almacen()?.setItem(CLAVE, JSON.stringify(todas));
  } catch {
    /* lleno o bloqueado */
  }
  return new Set(todas);
}

// ─── Cuáles se preguntan ──────────────────────────────────────────────────────────────────────────────────────

/** Diferencias de importe más cercanas que esto cuentan como empate y deciden los días. */
const EMPATE = 0.005;

function mejorPago(a: PagoPosible, b: PagoPosible): number {
  if (a.nivel !== b.nivel) return b.nivel - a.nivel;
  if (Math.abs(a.importe - b.importe) > EMPATE) return a.importe - b.importe;
  return a.dias - b.dias || a.importe - b.importe;
}

/** ¿Cruzadas quedan mejor? Más parejas fuertes o, con las mismas, menos diferencia de importe en total. */
function cruzarMejora(a: PagoPosible, b: PagoPosible, ca: PagoPosible, cb: PagoPosible): boolean {
  const fuertes = (x: PagoPosible, y: PagoPosible) => Number(x.nivel === 2) + Number(y.nivel === 2);
  if (fuertes(ca, cb) !== fuertes(a, b)) return fuertes(ca, cb) > fuertes(a, b);
  return ca.importe + cb.importe < a.importe + b.importe - 1e-9;
}

/** Uno a uno: un pago recibe una sola pregunta y cada pendiente también, la mejor pareja primero. */
export function elegirPagos(posibles: readonly PagoPosible[]): PagoPosible[] {
  const elegidos: PagoPosible[] = [];
  for (const p of [...posibles].sort(mejorPago)) {
    if (!elegidos.some((x) => x.llega === p.llega || x.pago === p.pago)) elegidos.push(p);
  }
  const de = (llega: string, pago: string) => posibles.find((p) => p.llega === llega && p.pago === pago);
  // Ir primero por la mejor puede dejar a la otra muy lejos: se cruzan de dos en dos. Cada cruce mejora, así que termina.
  for (let i = 0; i < elegidos.length; i++) {
    for (let j = i + 1; j < elegidos.length; j++) {
      const [a, b] = [elegidos[i]!, elegidos[j]!];
      const [ca, cb] = [de(a.llega, b.pago), de(b.llega, a.pago)];
      if (ca && cb && cruzarMejora(a, b, ca, cb)) {
        elegidos[i] = ca;
        elegidos[j] = cb;
        i = -1;
        break;
      }
    }
  }
  return elegidos;
}

export function elegirParejas(posibles: readonly Pareja[]): Pareja[] {
  const usados = new Set<string>();
  const out: Pareja[] = [];
  for (const p of [...posibles].sort((a, b) => b.nivel - a.nivel || a.tiempo - b.tiempo || a.importe - b.importe || a.creado - b.creado)) {
    if (usados.has(p.sostiene) || usados.has(p.llega)) continue;
    usados.add(p.sostiene).add(p.llega);
    out.push(p);
  }
  return out;
}

export function preguntasAhora(lista: readonly Borrador[], preguntas: Preguntas | undefined, distintos: ReadonlySet<string>): Pregunta[] {
  if (!preguntas) return [];
  const porId = new Map(lista.map((b) => [b.sync_id.toLowerCase(), b]));
  const de = (id: string) => porId.get(id.toLowerCase());
  const out: Pregunta[] = [];
  const usados = new Set<string>();
  const parejas = preguntas.parejas.filter((p) => {
    const [a, b] = [de(p.sostiene), de(p.llega)];
    return a && b && !distintos.has(claveDePareja(claveDe(a), claveDe(b)));
  });
  for (const p of elegirParejas(parejas)) {
    const [sostiene, llega] = [de(p.sostiene)!, de(p.llega)!];
    usados.add(sostiene.sync_id).add(llega.sync_id);
    out.push({ tipo: "mismo", sostiene, llega });
  }
  const pagos = preguntas.pagos.filter((p) => {
    const b = de(p.llega);
    return b && !usados.has(b.sync_id) && !distintos.has(claveDePago(claveDe(b), p.pago));
  });
  for (const p of elegirPagos(pagos)) {
    const llega = de(p.llega)!;
    const pago = preguntas.planificados.find((x) => x.id === p.pago);
    if (!pago || usados.has(llega.sync_id)) continue;
    usados.add(llega.sync_id);
    const suyo = pago.borrador ? de(pago.borrador) : undefined;
    const libre = suyo && !usados.has(suyo.sync_id) ? suyo : null;
    if (libre) usados.add(libre.sync_id);
    out.push({ tipo: "pago", llega, pago, suyo: libre });
  }
  return out;
}

const suyos = (p: Pregunta): Borrador[] => (p.tipo === "mismo" ? [p.sostiene, p.llega] : p.suyo ? [p.suyo, p.llega] : [p.llega]);

/** La lista con cada pregunta en el sitio del primero de los suyos. */
export function conPreguntas(lista: readonly Borrador[], preguntas: readonly Pregunta[]): Elemento[] {
  const donde = new Map(preguntas.flatMap((p) => suyos(p).map((b) => [b.sync_id, p] as const)));
  const puestas = new Set<Pregunta>();
  const out: Elemento[] = [];
  for (const b of lista) {
    const p = donde.get(b.sync_id);
    if (!p) out.push({ tipo: "fila", b });
    else if (!puestas.has(p)) {
      puestas.add(p);
      out.push({ tipo: "pregunta", id: suyos(p).map((x) => x.sync_id).join("+"), p });
    }
  }
  return out;
}

/** «Son distintos» o «No es ese pago». */
export function clavesDelNo(p: Pregunta): string[] {
  return p.tipo === "mismo" ? [claveDePareja(claveDe(p.sostiene), claveDe(p.llega))] : [claveDePago(claveDe(p.llega), p.pago.id)];
}

/** Tras «Separar»: ni se vuelve a preguntar si son el mismo, ni si es ese pago. */
export function clavesAlSeparar(separados: readonly { id: string; importe: number | null }[], pago: string | null): string[] {
  const claves = separados.map((s) => claveDe({ sync_id: s.id, amount: s.importe }));
  return [...claves.flatMap((a, i) => claves.slice(i + 1).map((b) => claveDePareja(a, b))), ...(pago ? claves.map((c) => claveDePago(c, pago)) : [])];
}
