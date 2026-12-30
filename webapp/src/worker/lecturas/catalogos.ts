/**
 * Categorías y Etiquetas en Ajustes (lote 17 de la auditoría del 16-dic-2026), en lectura, como
 * `CategoriesSettingsListView` y `TagsSettingsListView` de la app: activas y ocultas (o inactivas), cada una con su color.
 *
 * Las categorías salen del núcleo (`listar_categorias` con las ocultas). Las etiquetas se leen aquí porque el núcleo solo
 * pide `sync_id,name`, y la lista de la app enseña el color y separa las inactivas.
 *
 * Las etiquetas salen en el orden que la persona les dio en la app (`tagsSortOrderNames`); las que no están en él, detrás y por nombre.
 *
 * Si las etiquetas fallan, salen `null` y las categorías llegan igual. Si la nube no deja leer el color o
 * `is_active` de las etiquetas (una columna que falte o un permiso por columnas), se vuelven a pedir con el nombre solo.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { hexColor, loadPrefs, sfSymbol, TOOL_CORES, type ToolContext } from "../../../../shared-core/src/toolCore";
import { leerOrden } from "./cuentas";

export interface SubcategoriaDeCatalogo {
  id: string;
  nombre: string;
  /** `nature_raw_value` (`SubcategoryNeed`): la necesidad que la hoja de edición enseña. */
  naturaleza?: string | null;
  oculta: boolean;
  icono?: string | null;
  color?: string | null;
}

export interface CategoriaDeCatalogo {
  id: string;
  nombre: string;
  es_ingreso: boolean;
  oculta: boolean;
  /** La usa Yala para tus grupos (`is_system`): va aparte y no se edita. */
  de_sistema?: boolean;
  icono?: string | null;
  color?: string | null;
  subcategorias: SubcategoriaDeCatalogo[];
}

export interface EtiquetaDeCatalogo {
  id: string;
  nombre: string;
  color: string | null;
  icono: string | null;
  /** `false` solo si la app la marcó inactiva; sin el dato, activa. */
  activa: boolean;
}

export interface Catalogos {
  categorias: CategoriaDeCatalogo[];
  etiquetas: EtiquetaDeCatalogo[] | null;
}

interface FilaEtiqueta {
  sync_id: string;
  name: string | null;
  color_hex?: unknown;
  icon_name?: unknown;
  is_active?: boolean | null;
}

const ORDEN = "tagsSortOrderNames";

async function leerEtiquetas(ctx: ToolContext): Promise<EtiquetaDeCatalogo[]> {
  const pedir = (columnas: string) => ctx.reader.all<FilaEtiqueta>("tags", [["select", columnas], NOT_DELETED, ["order", "sync_id.asc"]]);
  const [{ rows }, orden] = await Promise.all([
    pedir("sync_id,name,color_hex,icon_name,is_active").catch(() => pedir("sync_id,name")),
    // Sin la preferencia, por nombre: el orden nunca deja sin etiquetas.
    loadPrefs(ctx, [ORDEN]).then((p) => leerOrden(p.get(ORDEN) ?? null), () => new Map<string, number>()),
  ]);
  const lugar = (e: { nombre: string }) => orden.get(e.nombre.trim()) ?? orden.size;
  return rows
    .map((t) => ({ id: t.sync_id, nombre: t.name ?? "", color: hexColor(t.color_hex), icono: sfSymbol(t.icon_name), activa: t.is_active !== false }))
    .sort((a, b) => lugar(a) - lugar(b) || a.nombre.localeCompare(b.nombre));
}

async function leerCategorias(ctx: ToolContext): Promise<CategoriaDeCatalogo[]> {
  const core = TOOL_CORES.find((t) => t.name === "listar_categorias")!;
  const r = (await core.run(ctx, { incluir_ocultas: true })) as { categorias: CategoriaDeCatalogo[] };
  return r.categorias;
}

/**
 * Un fallo de las categorías se deja subir: es la lectura principal y su error (sesión caducada, nube caída) lo contesta
 * `app.ts` como a cualquier ruta. Las etiquetas, con las categorías ya leídas, caen a `null` y la pantalla lo dice.
 */
export async function catalogos(ctx: ToolContext): Promise<Catalogos> {
  const [categorias, etiquetas] = await Promise.all([leerCategorias(ctx), leerEtiquetas(ctx).catch(() => null)]);
  return { categorias, etiquetas };
}
