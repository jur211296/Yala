/**
 * Cambiar tus monedas desde la web (YAL-859): lo que hace «Moneda y tipo de cambio» del iPhone (`CurrencySettingsView`).
 *
 *   POST /api/divisas/guardar  {principal: "EUR"}            la moneda principal
 *                              {secundarias: ["USD", …]}     hasta dos, con las que se comparan las tasas
 *
 * **La principal** es la preferencia `defaultCurrencyCode`, por `web_apply_pref`. No se reescribe ningún registro: la app y la
 * web convierten cada uno desde su importe original, con la tasa de su día, cuando lo guardado está en otra moneda. Si la nueva
 * estaba entre las secundarias, sale de ahí, como en la app; si ese segundo paso falla no se deshace el cambio, porque todas las
 * lecturas ya quitan la principal de las secundarias.
 *
 * **Las secundarias** van por `web_set_secondary_currencies` (web9_18). Sin ella aplicada, 409 `escritura_apagada` y no se
 * guarda nada.
 */
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

/** Las que se pueden elegir de secundarias (`SecondaryCurrencyPickerSheet.maxSelections`). */
export const MAX_SECUNDARIAS = 2;

const codigo = (v: unknown): string | null => (typeof v === "string" && Object.hasOwn(STATIC_RATES_PER_USD, v) ? v : null);

/** Lo guardado de tus monedas, sin interpretar: la principal puede faltar y las secundarias traer la principal. */
async function guardadas(lector: ToolContext): Promise<{ principal: string | null; secundarias: string[] }> {
  const { rows } = await lector.reader.all<{ key: string; value: string | null }>("user_preferences", [
    ["select", "key,value"],
    ["key", "in.(defaultCurrencyCode,secondaryCurrencies)"],
    ["order", "key.asc"],
  ]);
  const de = (k: string) => rows.find((r) => r.key === k)?.value ?? "";
  return { principal: codigo(de("defaultCurrencyCode").toUpperCase()), secundarias: de("secondaryCurrencies").split(",").map((c) => c.trim().toUpperCase()).filter(Boolean) };
}

const guardarSecundarias = (p: PeticionDeEscritura, lista: string[]) =>
  p.rpc("web_set_secondary_currencies", { p_value: lista.join(","), p_hlc: p.reloj.siguiente() });

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = p.cuerpo && typeof p.cuerpo === "object" && !Array.isArray(p.cuerpo) ? (p.cuerpo as Record<string, unknown>) : {};
  if (o.principal !== undefined) {
    const nueva = codigo(o.principal);
    if (!nueva || o.secundarias !== undefined) return { ok: false, error: "invalid", campo: "divisa" };
    const antes = await guardadas(p.lector);
    const r = await p.rpc("web_apply_pref", { p_key: "defaultCurrencyCode", p_value: nueva, p_hlc: p.reloj.siguiente() });
    if (!r.ok) return r;
    if (antes.secundarias.includes(nueva)) await guardarSecundarias(p, antes.secundarias.filter((c) => c !== nueva));
    return { ok: true, body: { principal: nueva } };
  }
  if (!Array.isArray(o.secundarias) || o.secundarias.length > MAX_SECUNDARIAS) return { ok: false, error: "invalid", campo: "secundarias" };
  const lista = o.secundarias.map(codigo);
  if (lista.some((c) => c === null) || new Set(lista).size !== lista.length) return { ok: false, error: "invalid", campo: "secundarias" };
  if (lista.includes((await guardadas(p.lector)).principal)) return { ok: false, error: "invalid", campo: "secundarias" };
  const r = await guardarSecundarias(p, lista as string[]);
  return r.ok ? { ok: true, body: { secundarias: lista } } : r;
}

export const GUARDAR_DIVISAS: RutaDeEscritura = { escribir: guardar };
