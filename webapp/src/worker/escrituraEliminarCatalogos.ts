/**
 * Eliminar categorías, subcategorías y etiquetas desde la web (paridad con el iPhone, YAL-848), por las funciones de web9_08.
 * Las reglas son las de la app:
 *
 * - Una categoría sin registros se confirma y ya. Con registros se oculta o se mueve todo a una subcategoría de otra
 *   categoría del mismo lado (`CategoryRecordsMoveService`): registros, pagos planificados, favoritos, pendientes,
 *   presupuestos, flujo de caja y lo aprendido de los comercios.
 * - Una subcategoría con registros (`SubcategoryTransferSheet`): sus registros pasan a otra o a «Sin asignar», o se eliminan.
 *   Lo demás se queda sin subcategoría. Los de Grupos y las transferencias solo se mueven.
 * - Una etiqueta se quita de todo lo que la lleva; los registros se quedan (`EntityDeletionService.deleteTag`).
 *
 * Las de sistema no se eliminan: «Grupos», y las que guardan los ajustes de saldo o las transferencias. Quien manda es la base:
 * aquí solo se lee lo que cuelga y se arma la lista de destinos.
 */
import type { DestinoDeCategoria, EliminacionDeCategoria } from "../client/app/api";
import { empaquetar } from "./escrituraPersonal";
import { alFinal, crearCategoria, leerCategorias, leerSubcategorias, type FilaCategoria, type FilaSub } from "./escrituraCatalogos";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";
import { deSistema } from "./subcategoriasDeSistema";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const HUELLA_RE = /^[0-9a-f]{32}$/;
const entrada = (campo: string) => ({ ok: false as const, error: "invalid" as const, campo });
const objeto = (v: unknown): Record<string, unknown> => (v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : {});
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);

/** `category.others` y `subcategory.unassigned` de la app: a dónde van los registros sin otra subcategoría. */
export const SIN_ASIGNAR: Readonly<Record<string, { categoria: string; subcategoria: string }>> = {
  es: { categoria: "Otros", subcategoria: "Sin asignar" },
  "es-419": { categoria: "Otros", subcategoria: "Sin asignar" },
  "es-AR": { categoria: "Otros", subcategoria: "Sin asignar" },
  "es-ES": { categoria: "Otros", subcategoria: "Sin asignar" },
  en: { categoria: "Others", subcategoria: "Unassigned" },
  "en-GB": { categoria: "Others", subcategoria: "Unassigned" },
  de: { categoria: "Sonstige", subcategoria: "Nicht zugewiesen" },
  fr: { categoria: "Autres", subcategoria: "Non attribué" },
  it: { categoria: "Altri", subcategoria: "Non assegnato" },
  ja: { categoria: "その他", subcategoria: "未割り当て" },
  nl: { categoria: "Overige", subcategoria: "Niet-toegewezen" },
  pl: { categoria: "Inne", subcategoria: "Nieprzypisane" },
  pt: { categoria: "Outros", subcategoria: "Não atribuído" },
  "pt-BR": { categoria: "Outros", subcategoria: "Não atribuído" },
  "pt-PT": { categoria: "Outros", subcategoria: "Não atribuído" },
  "zh-Hans": { categoria: "其他", subcategoria: "未分配" },
};
/** `AppConstants.othersColorHex`. */
const GRIS = "#8E8E93";

type Tipo = "categoria" | "subcategoria";
const KIND = { categoria: "category", subcategoria: "subcategory" } as const;

function leerQue(o: Record<string, unknown>): { tipo: Tipo; id: string } | null {
  const id = uuid(o.id);
  return id && (o.tipo === "categoria" || o.tipo === "subcategoria") ? { tipo: o.tipo, id } : null;
}

const porOrden = (a: { sort_order: number | null; name: string | null }, b: { sort_order: number | null; name: string | null }) =>
  (a.sort_order ?? 0) - (b.sort_order ?? 0) || (a.name ?? "").localeCompare(b.name ?? "", "es");

/** Las subcategorías que pueden recibir los registros: visibles, del mismo lado y que no sean de sistema. */
export function destinosDe(tipo: Tipo, id: string, esIngreso: boolean, cats: readonly FilaCategoria[], subs: readonly FilaSub[]): DestinoDeCategoria[] {
  return cats
    .filter((c) => c.is_system !== true && (c.is_income === true) === esIngreso && !(tipo === "categoria" && c.sync_id.toLowerCase() === id))
    .sort(porOrden)
    .map((c) => ({
      id: c.sync_id.toLowerCase(),
      nombre: c.name ?? "",
      subcategorias: subs
        .filter((s) => s.category_ref?.toLowerCase() === c.sync_id.toLowerCase() && s.is_visible !== false && !deSistema(s) && s.sync_id.toLowerCase() !== id)
        .sort(porOrden)
        .map((s) => ({ id: s.sync_id.toLowerCase(), nombre: s.name ?? "" })),
    }))
    .filter((c) => c.subcategorias.length > 0);
}

/** «Sin asignar» dentro de «Otros» del mismo lado: la que haya, primero con el nombre del idioma de la página. */
function buscarSinAsignar(esIngreso: boolean, idioma: string, cats: readonly FilaCategoria[], subs: readonly FilaSub[]): { otros: FilaCategoria | null; sub: FilaSub | null } {
  const propio = SIN_ASIGNAR[idioma]!;
  const todos = Object.values(SIN_ASIGNAR);
  // «Nao atribuido» y «Non attribue» son los nombres de antes (`SubcategoryTransferViewModel.legacyUnassignedNames`).
  const nombresSub = new Set([...todos.map((x) => x.subcategoria), "Nao atribuido", "Non attribue"]);
  const otros = cats.filter((c) => c.is_system !== true && (c.is_income === true) === esIngreso && todos.some((x) => x.categoria === c.name));
  const primero = otros.find((c) => c.name === propio.categoria) ?? otros[0] ?? null;
  const sub = subs.find((s) => nombresSub.has(s.name ?? "") && otros.some((c) => c.sync_id.toLowerCase() === s.category_ref?.toLowerCase())) ?? null;
  return { otros: primero, sub };
}

const idiomaDe = (v: unknown): string => (typeof v === "string" && Object.hasOwn(SIN_ASIGNAR, v) ? v : "es");

interface Contenido {
  name: string | null;
  is_income: boolean;
  protected: boolean;
  records: number;
  only_move: boolean;
  scheduled: number;
  favorites: number;
  drafts: number;
  budgets: number;
  budgets_only: number;
  huella: string;
}

async function verEliminacion(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const que = leerQue(objeto(p.cuerpo));
  if (!que) return entrada("id");
  const r = await p.rpc("web_category_contents", { p_kind: KIND[que.tipo], p_id: que.id });
  if (!r.ok) return r;
  const c = r.value as unknown as Contenido;
  const conRegistros = c.records > 0 && !c.protected;
  const [cats, subs] = conRegistros ? await Promise.all([leerCategorias(p.lector), leerSubcategorias(p.lector)]) : [[], []];
  const { sub } = buscarSinAsignar(c.is_income, idiomaDe(objeto(p.cuerpo).idioma), cats, subs);
  const body: EliminacionDeCategoria = {
    nombre: c.name ?? "",
    protegida: c.protected,
    registros: c.records,
    solo_mover: c.only_move,
    pagos: c.scheduled,
    favoritos: c.favorites,
    pendientes: c.drafts,
    presupuestos: c.budgets,
    presupuestos_solo: c.budgets_only,
    huella: c.huella,
    // No, si es ella la que se elimina o si está oculta.
    sin_asignar: conRegistros && que.tipo === "subcategoria" && (!sub || (sub.sync_id.toLowerCase() !== que.id && sub.is_visible !== false)),
    destinos: destinosDe(que.tipo, que.id, c.is_income, cats, subs),
  };
  return { ok: true, status: 200, body };
}

/** El id de «Sin asignar»; la crea si no la hay, y a «Otros» con ella (`getOrCreateUnassignedSubcategory`). */
async function sinAsignar(p: PeticionDeEscritura, deSub: string, idioma: string): Promise<{ ok: true; id: string } | Extract<RespuestaDeEscritura, { ok: false }>> {
  const [cats, subs] = await Promise.all([leerCategorias(p.lector), leerSubcategorias(p.lector)]);
  const origen = subs.find((s) => s.sync_id.toLowerCase() === deSub);
  const suya = cats.find((c) => c.sync_id.toLowerCase() === origen?.category_ref?.toLowerCase());
  if (!origen || !suya) return { ok: false, error: "not_found" };
  const esIngreso = suya.is_income === true;
  const { otros, sub } = buscarSinAsignar(esIngreso, idioma, cats, subs);
  if (sub) return { ok: true, id: sub.sync_id.toLowerCase() };
  const nombres = SIN_ASIGNAR[idioma]!;
  if (!otros) {
    const categoria = { name: nombres.categoria, is_income: esIngreso, is_visible: true, sort_order: alFinal(cats), color_hex: GRIS, icon_name: "questionmark.folder" };
    const r = await crearCategoria(p, crypto.randomUUID(), categoria, { nombre: nombres.subcategoria, icono: "questionmark", necesidad: "sin_clasificacion" });
    return r.ok ? { ok: true, id: (r.body as { subcategoria: string }).subcategoria } : r;
  }
  const id = crypto.randomUUID();
  const padre = otros.sync_id.toLowerCase();
  const e = empaquetar("subcategories", {
    name: nombres.subcategoria, category_ref: padre, color_hex: otros.color_hex ?? GRIS, icon_name: "questionmark", nature_raw_value: "sin_clasificacion",
    is_visible: true, sort_order: alFinal(subs.filter((s) => s.category_ref?.toLowerCase() === padre)),
  });
  if (!e.ok) return entrada(e.campo);
  const r = await p.rpc("web_upsert_subcategory", { p_sync_id: id, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? { ok: true, id } : r;
}

const MODOS = { vacia: "empty", mover: "move", borrar: "delete" } as const;

async function eliminar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  const que = leerQue(o);
  if (!que) return entrada("id");
  const modo = o.modo as keyof typeof MODOS;
  if (!Object.hasOwn(MODOS, modo) || (modo === "borrar" && que.tipo !== "subcategoria")) return entrada("modo");
  if (modo === "borrar" && !(typeof o.huella === "string" && HUELLA_RE.test(o.huella))) return entrada("huella");
  let a: string | null = null;
  if (modo === "mover") {
    if (o.a === "sin_asignar" && que.tipo === "subcategoria") {
      const r = await sinAsignar(p, que.id, idiomaDe(o.idioma));
      if (!r.ok) return r;
      a = r.id;
    } else a = uuid(o.a);
    if (!a) return entrada("a");
  }
  const r = await p.rpc("web_remove_category", {
    p_kind: KIND[que.tipo], p_id: que.id, p_mode: MODOS[modo], p_to: a, p_huella: modo === "borrar" ? o.huella : null, p_row_hlc: p.reloj.siguiente(),
  });
  return r.ok ? { ok: true, status: 200, body: { id: que.id } } : r;
}

async function verEtiqueta(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid(objeto(p.cuerpo).id);
  if (!id) return entrada("id");
  const r = await p.rpc("web_tag_contents", { p_id: id });
  return r.ok ? { ok: true, status: 200, body: { registros: r.value.records } } : r;
}

async function eliminarEtiqueta(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid(objeto(p.cuerpo).id);
  if (!id) return entrada("id");
  const r = await p.rpc("web_remove_tag", { p_id: id, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? { ok: true, status: 200, body: { id } } : r;
}

export const VER_ELIMINACION_CATEGORIA: RutaDeEscritura = { escribir: verEliminacion };
export const ELIMINAR_CATEGORIA: RutaDeEscritura = { escribir: eliminar };
export const VER_ELIMINACION_ETIQUETA: RutaDeEscritura = { escribir: verEtiqueta };
export const ELIMINAR_ETIQUETA: RutaDeEscritura = { escribir: eliminarEtiqueta };
