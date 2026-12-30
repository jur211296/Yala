/**
 * Lo que decide la pantalla de una persona (YAL-880), sin interfaz: su color, qué pagos saldan todo, en qué grupo cae un gasto nuevo y
 * qué cuentan sus estadísticas. Son los de la app: `CompartidoPersonaAltaLogic`, `CompartidoPersonDetailLogic` y
 * `CompartidoPersonDetailView`.
 */
import type { CorteDePersona, PersonaDetalle, PersonaTarjeta } from "../../worker/groups";
import type { GastoParaEstadisticas } from "../../worker/lecturas/grupoEstadisticas";
import { desglose, enFiltro, porSaldar, SIN_GRUPO, TODOS, type PagoPendiente } from "../../worker/lecturas/personas";
import { diaDe } from "./api";

const PALETA = ["#14B8A6", "#8B5CF6", "#EC4899", "#F59E0B", "#3B82F6", "#10B981", "#EF4444", "#6366F1"];

/** El mismo color que le da el iPhone a ese nombre. */
export function colorDePersona(nombre: string): string {
  let n = 0;
  for (const c of nombre.toLowerCase()) n = (n * 31 + c.codePointAt(0)!) & 0x7fffffff;
  return PALETA[n % PALETA.length]!;
}

const plano = (s: string) => s.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase().trim();

/** La persona que ya tienes con ese nombre, para no crear otra. Un grupo que se llame igual no cuenta. */
export function personaConNombre(nombre: string, personas: readonly PersonaTarjeta[]): PersonaTarjeta | undefined {
  return personas.find((p) => p.propio !== null && plano(p.nombre) === plano(nombre));
}

/** El pago se puede apuntar: el grupo admite escribir y los dos siguen en él. */
export const sePuedeSaldar = (p: PagoPendiente<CorteDePersona>): boolean =>
  p.corte.puedeEscribir && [p.de, p.a].every((k) => p.corte.miembros.some((m) => m.clave === k));

/** Los pagos de «Saldar todo»: dos o más, y solo si se pueden apuntar todos (con uno basta su «Saldar»). */
export function planDeSaldarTodo(cortes: readonly CorteDePersona[], filtro: string): PagoPendiente<CorteDePersona>[] {
  const plan = porSaldar(cortes, filtro);
  return plan.length > 1 && plan.every(sePuedeSaldar) ? plan : [];
}

/** Dónde se puede apuntar un gasto nuevo con ella, y en cuál nace: el del filtro; si no, lo de ustedes dos; si no, el primero. */
export function gruposParaGasto(cortes: readonly CorteDePersona[], filtro: string): { grupos: CorteDePersona[]; inicial: CorteDePersona | undefined } {
  const grupos = cortes.filter((c) => c.puedeEscribir && c.miembros.length > 1);
  const elegido = filtro === TODOS || filtro === SIN_GRUPO ? undefined : grupos.find((c) => c.grupo === filtro);
  return { grupos, inicial: elegido ?? grupos.find((c) => c.esPersona) ?? grupos[0] };
}

/** Tú y la persona, una sola vez aunque estén en varios grupos (`memberAliases`). */
export const YO = "yo";
export const ELLA = "ella";

/** Los gastos con ella para Estadísticas: los del filtro, con las claves de cada grupo juntas en una por persona. */
export function gastosJuntos(data: Pick<PersonaDetalle, "cortes" | "gastos">, filtro: string): GastoParaEstadisticas[] {
  const cortes = new Map(enFiltro(data.cortes, filtro).map((c) => [c.grupo, c]));
  return data.gastos.flatMap((g) => {
    const c = cortes.get(g.grupo);
    if (!c) return [];
    const k = g.pagadoPorClave;
    return [
      {
        id: `${g.grupo}|${g.id}`,
        importe: g.importe,
        divisa: g.divisa,
        dia: diaDe(g.fecha),
        pagadoPor: k === c.yo ? YO : c.suyos.includes(k) ? ELLA : `${g.grupo}|${k}`,
        categoria: g.categoria,
        saldoInicial: g.saldoInicial,
        miParte: g.miParte,
      },
    ];
  });
}

export interface BarraDeGrupo {
  corte: CorteDePersona;
  neto: { divisa: string; centimos: number }[];
  /** De 0 a 1. */
  parte: number;
}

/** «Por grupo»: lo que se deben en cada uno, con dos o más grupos pendientes. La barra compara en la moneda que más se repite. */
export function barrasPorGrupo(cortes: readonly CorteDePersona[]): BarraDeGrupo[] {
  const filas = desglose(cortes, TODOS);
  if (filas.length < 2) return [];
  const veces = new Map<string, number>();
  for (const f of filas) for (const d of Object.keys(f.neto)) veces.set(d, (veces.get(d) ?? 0) + 1);
  const divisa = [...veces].sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1))[0]![0];
  const valor = (f: (typeof filas)[number]) => Math.abs(f.neto[divisa] ?? 0);
  const mayor = Math.max(...filas.map(valor));
  return filas.map((f) => ({
    corte: f.corte,
    neto: Object.entries(f.neto).sort(([a], [b]) => (a < b ? -1 : 1)).map(([d, centimos]) => ({ divisa: d, centimos })),
    parte: mayor > 0 ? valor(f) / mayor : 0,
  }));
}
