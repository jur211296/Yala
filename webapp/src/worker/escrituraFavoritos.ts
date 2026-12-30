/**
 * Paridad de Yala web con iOS, parte 3 de 9: los favoritos (`FavoritePayment` de la app), las plantillas de los gastos,
 * ingresos y transferencias de siempre. Directo en la nube por las tres funciones cerradas de
 * `webapp/supabase/web7_01_favoritos_escritura.sql`:
 *
 * - `POST /api/favoritos/listar` `{}` → `{favoritos}`, en el orden de la app (`display_order`, luego creación). Es un
 *   POST porque la web no puede leer `favorite_payments` con su token de lectura (el conector no tiene SELECT ahí): lee
 *   por `web_list_favorite_payments()`, que pide el mismo guard que escribir.
 * - `POST /api/favoritos/guardar` `{id?, nombre?, tipo?, importe?, nota?, cuenta?, destino?, subcategoria?, etiquetas?,
 *   naturaleza?, divisa?, orden?}`. Sin `id` crea (nombre y tipo obligatorios; la fecha de creación la pone el Worker);
 *   con `id` cambia SOLO lo que llega. Reordenar es esto mismo con `{id, orden}`. `null` quita el valor.
 * - `POST /api/favoritos/borrar` `{id}`: tombstone. Los registros hechos con él no cambian.
 *
 * Mientras Dan no aplique web7_01, las tres responden 409 `escritura_apagada` (la función no existe) y la hoja lo dice.
 */
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { num } from "../../../shared-core/src/logic/types";
import type { Favorito } from "../client/app/api";
import { empaquetar } from "./escrituraPersonal";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";
import { IMPORTE_MAX, NOTA_MAX } from "./topes";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const KNOWN_CURRENCIES = new Set(Object.keys(STATIC_RATES_PER_USD));

export const NOMBRE_MAX = 120;
export const ORDEN_MAX = 100_000;
const MONTO_MAX = IMPORTE_MAX;
const ETIQUETAS_MAX = 200;

/** Tipo de la web ↔ `transaction_type` de la app. */
export const TIPOS = {
  gasto: "expense",
  ingreso: "income",
  transferencia: "transfer",
} as const;
export type TipoFavorito = Favorito["tipo"];
export type { Favorito };
const TIPO_DE: Record<string, TipoFavorito> = {
  expense: "gasto",
  income: "ingreso",
  transfer: "transferencia",
};

/** Las naturalezas de la app (`SubcategoryNeed`). */
export const NATURALEZAS = ["esencial", "prioritaria", "opcional", "sin_clasificacion"] as const;

type Fallo = { ok: false; error: "invalid" | "not_found"; campo?: string };
const entrada = (campo: string): Fallo => ({
  ok: false,
  error: "invalid",
  campo,
});

const objeto = (v: unknown): Record<string, unknown> | null => (v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : null);
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);

function texto(v: unknown, max: number): string | null {
  if (typeof v !== "string") return null;
  const s = v.replace(UNSAFE_CHARS, " ").replace(/\s+/g, " ").trim();
  return [...s].length <= max ? s : null;
}

// ─── Leer ──────────────────────────────────────────────────────────────────────────────────────────────────────

/** Una fila de `web_list_favorite_payments()` → lo que ve la página. Una fila sin id o de un tipo desconocido se salta. */
export function favoritoDeFila(f: Record<string, unknown>, i: number): Favorito | null {
  const id = uuid(f.sync_id);
  if (!id) return null;
  const tipo = TIPO_DE[String(f.transaction_type ?? "expense")] ?? "gasto";
  const importe = f.amount === null || f.amount === undefined ? null : num(f.amount as string | number);
  const etiquetas = Array.isArray(f.tag_refs) ? f.tag_refs.map(uuid).filter((x): x is string => x !== null) : [];
  const orden = typeof f.display_order === "number" && Number.isFinite(f.display_order) ? f.display_order : i;
  return {
    id,
    nombre: typeof f.name === "string" ? f.name : "",
    tipo,
    importe: importe !== null && Number.isFinite(importe) && importe > 0 ? importe : null,
    nota: typeof f.note === "string" && f.note.trim() ? f.note : null,
    cuenta: uuid(f.account_ref),
    destino: tipo === "transferencia" ? uuid(f.destination_account_ref) : null,
    subcategoria: uuid(f.subcategory_ref),
    etiquetas,
    naturaleza: typeof f.need_override === "string" && (NATURALEZAS as readonly string[]).includes(f.need_override) ? f.need_override : null,
    divisa: typeof f.currency_code === "string" && /^[A-Z]{3}$/.test(f.currency_code) ? f.currency_code : null,
    orden,
  };
}

async function listar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const r = await p.rpc("web_list_favorite_payments", {});
  if (!r.ok) return r;
  const filas = Array.isArray(r.value) ? (r.value as unknown[]) : [];
  const favoritos = filas.map((f, i) => (objeto(f) ? favoritoDeFila(objeto(f)!, i) : null)).filter((x): x is Favorito => x !== null);
  return { ok: true, status: 200, body: { favoritos } };
}

// ─── Guardar ───────────────────────────────────────────────────────────────────────────────────────────────────

type Leido = { ok: true; plano: Record<string, unknown> } | Fallo;

/**
 * Del cuerpo de la página a las columnas de `favorite_payments`, solo con lo que llega. `nueva`: nombre y tipo
 * obligatorios. Valida lo mismo que la base (que lo vuelve a validar) para responder con el campo que falla.
 */
export function columnasDeFavorito(o: Record<string, unknown>, nueva: boolean): Leido {
  const plano: Record<string, unknown> = {};
  const hay = (k: string) => k in o && o[k] !== undefined;

  if (hay("nombre") || nueva) {
    const n = texto(o.nombre, NOMBRE_MAX);
    if (!n) return entrada("nombre");
    plano.name = n;
  }
  if (hay("tipo") || nueva) {
    const t = typeof o.tipo === "string" && o.tipo in TIPOS ? TIPOS[o.tipo as TipoFavorito] : null;
    if (!t) return entrada("tipo");
    plano.transaction_type = t;
  }
  if (hay("importe")) {
    if (o.importe === null) plano.amount = null;
    else if (typeof o.importe === "number" && Number.isFinite(o.importe) && o.importe > 0 && o.importe <= MONTO_MAX)
      plano.amount = Math.round(o.importe * 100) / 100;
    else return entrada("importe");
    if (plano.amount === 0) return entrada("importe");
  }
  if (hay("nota")) {
    if (o.nota === null) plano.note = null;
    else {
      const n = texto(o.nota, NOTA_MAX);
      if (n === null) return entrada("nota");
      plano.note = n || null;
    }
  }
  for (const [k, col] of [
    ["cuenta", "account_ref"],
    ["destino", "destination_account_ref"],
    ["subcategoria", "subcategory_ref"],
  ] as const) {
    if (!hay(k)) continue;
    if (o[k] === null) plano[col] = null;
    else {
      const id = uuid(o[k]);
      if (!id) return entrada(k);
      plano[col] = id;
    }
  }
  if (plano.account_ref && plano.destination_account_ref && plano.account_ref === plano.destination_account_ref) return entrada("destino");
  if (hay("etiquetas")) {
    if (!Array.isArray(o.etiquetas) || o.etiquetas.length > ETIQUETAS_MAX) return entrada("etiquetas");
    const ids = o.etiquetas.map(uuid);
    if (ids.some((x) => x === null)) return entrada("etiquetas");
    plano.tag_refs = [...new Set(ids as string[])];
  }
  if (hay("naturaleza")) {
    if (o.naturaleza === null) plano.need_override = null;
    else if (typeof o.naturaleza === "string" && (NATURALEZAS as readonly string[]).includes(o.naturaleza)) plano.need_override = o.naturaleza;
    else return entrada("naturaleza");
  }
  if (hay("divisa")) {
    if (o.divisa === null) plano.currency_code = null;
    else if (typeof o.divisa === "string" && KNOWN_CURRENCIES.has(o.divisa.toUpperCase())) plano.currency_code = o.divisa.toUpperCase();
    else return entrada("divisa");
  }
  if (hay("orden")) {
    if (typeof o.orden !== "number" || !Number.isInteger(o.orden) || o.orden < 0 || o.orden > ORDEN_MAX) return entrada("orden");
    plano.display_order = o.orden;
  }
  return { ok: true, plano };
}

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  if (!o) return entrada("cuerpo");
  let id: string | null = null;
  if (o.id !== undefined && o.id !== null) {
    id = uuid(o.id);
    if (!id) return entrada("id");
  }
  const nueva = id === null;
  const leido = columnasDeFavorito(o, nueva);
  if (!leido.ok) return leido;
  const plano = leido.plano;
  if (nueva) {
    // Como el `init` de la app: la fecha de creación ordena los que empatan en `display_order`.
    plano.created_at = new Date(p.nowMs).toISOString();
    if (!("display_order" in plano)) plano.display_order = 0;
  }
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const sync = id ?? crypto.randomUUID();
  const paquete = empaquetar("favorite_payments", plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_favorite_payment", {
    p_sync_id: sync,
    p_fields: paquete.campos,
    p_row_hlc: p.reloj.siguiente(),
  });
  if (!r.ok) return r;
  return {
    ok: true,
    status: nueva ? 201 : 200,
    body: { id: sync, creado: nueva },
  };
}

// ─── Borrar ────────────────────────────────────────────────────────────────────────────────────────────────────

async function borrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid(objeto(p.cuerpo)?.id);
  if (!id) return entrada("id");
  const r = await p.rpc("web_delete_favorite_payment", {
    p_sync_id: id,
    p_row_hlc: p.reloj.siguiente(),
  });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, borrado: true } };
}

export const LISTAR_FAVORITOS: RutaDeEscritura = { escribir: listar };
export const GUARDAR_FAVORITO: RutaDeEscritura = { escribir: guardar };
export const BORRAR_FAVORITO: RutaDeEscritura = { escribir: borrar };
