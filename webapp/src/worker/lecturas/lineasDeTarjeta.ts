/**
 * «Otras divisas» de una tarjeta (CTA-22, CTA-26), sin nada del servidor: qué se puede añadir o vincular, y cómo se llama una línea.
 * Port de `AccountCardLogic` (`Yala/App/Logic/AccountCardLogic.swift`) y de `AccountLineLogic.linkRejection`. Qué es cada cuenta lo decide
 * `shared-core/src/logic/accountLines.ts`.
 */
import { resolveLines, type AccountLineNode } from "../../../../shared-core/src/logic/accountLines";

export interface CuentaConNombre {
  nodo: AccountLineNode;
  nombre: string;
}

/** Por qué una cuenta no se puede vincular (`AccountLinkRejection`, con los que se dicen aparte). */
export type NoSeVincula = "misma_divisa" | "tiene_lineas" | "divisa_ocupada" | "otro";

/** Ni de Grupos, ni archivada, ni línea de otra. */
export const puedeTenerLineas = (n: AccountLineNode): boolean => !n.isSystem && !n.isArchived && n.parentId === null;

/** Las líneas de esa tarjeta, también las archivadas y aunque ella lo esté: archivada, sus líneas se leen sueltas. */
export function lineasDe(id: string, nodos: readonly AccountLineNode[]): AccountLineNode[] {
  const conElla = nodos.map((n) => (n.id === id ? { ...n, isArchived: false } : n));
  const roles = resolveLines(conElla);
  return conElla.filter((n) => {
    const r = roles.get(n.id);
    return r?.kind === "line" && r.principalId === id;
  });
}

/** Las divisas en las que ya no cabe otra línea: la suya y la de cada línea, archivadas incluidas. */
export function divisasOcupadas(id: string, nodos: readonly AccountLineNode[]): Set<string> {
  const suya = nodos.find((n) => n.id === id);
  return new Set([...(suya ? [suya.currencyCode] : []), ...lineasDe(id, nodos).map((n) => n.currencyCode)]);
}

export function porQueNoSeVincula(linea: string, tarjeta: string, nodos: readonly AccountLineNode[]): NoSeVincula | null {
  const [l, t] = [nodos.filter((n) => n.id === linea), nodos.filter((n) => n.id === tarjeta)];
  if (linea === tarjeta || l.length !== 1 || t.length !== 1) return "otro";
  const [suya, de] = [l[0]!, t[0]!];
  if (de.parentId === linea || suya.isSystem || de.isSystem || suya.isArchived || de.isArchived || de.parentId !== null) return "otro";
  if (nodos.some((n) => n.parentId === linea && n.id !== linea)) return "tiene_lineas";
  if (suya.currencyCode === de.currencyCode) return "misma_divisa";
  const roles = resolveLines([...nodos]);
  const ocupada = nodos.some((n) => {
    const r = roles.get(n.id);
    return n.id !== linea && !n.isArchived && n.currencyCode === suya.currencyCode && r?.kind === "line" && r.principalId === tarjeta;
  });
  return ocupada ? "divisa_ocupada" : null;
}

const plegado = (s: string) => s.trim().toLowerCase();

/** «Visa · USD»; si ya hay una, «Visa · USD 2». */
export function nombreDeLinea(tarjeta: string, divisa: string, usados: readonly string[]): string {
  const hay = new Set(usados.map(plegado));
  const base = `${tarjeta} · ${divisa}`;
  if (!hay.has(plegado(base))) return base;
  let n = 2;
  while (hay.has(plegado(`${base} ${n}`))) n += 1;
  return `${base} ${n}`;
}

/** El nombre nuevo de una línea al renombrar su tarjeta, o `null` si no cambia: uno que la persona escribió a mano se respeta. */
export function lineaRenombrada(actual: string, antes: string, ahora: string, divisa: string, usados: readonly string[]): string | null {
  const [vieja, nueva] = [antes.trim(), ahora.trim()];
  if (!vieja || !nueva || vieja === nueva || !actual.startsWith(`${vieja} · `)) return null;
  const nombre = nombreDeLinea(nueva, divisa, usados);
  return nombre === actual ? null : nombre;
}
