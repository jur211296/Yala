/**
 * Una nube sin `meta_ref` (metas 2.4 sin migrar) sigue respondiendo: el lector quita la columna del `select`, relee y no
 * vuelve a pedirla. Cualquier otro error se propaga igual que antes.
 */
import { describe, expect, it } from "vitest";
import { COLUMNS, optionalColumnsToDrop, UpstreamError, YalaReader, type Fetcher } from "../../shared-core/src/data";
import { isGoalUse } from "../../shared-core/src/logic/budgets";

const ENV = { SUPABASE_URL: "https://opcionales.supabase.co", SUPABASE_ANON_KEY: "anon", DEFAULT_TIMEZONE: "America/Lima" };

/** PostgREST falso: 400/42703 si el `select` pide una columna que la tabla no tiene. Apunta cada `select`. */
function nube(columnas: Set<string>, filas: Record<string, unknown>[], log: string[], otroError?: number): Fetcher {
  return async (input) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const select = url.searchParams.get("select") ?? "";
    log.push(select);
    if (otroError) return new Response(JSON.stringify({ code: "XX000", message: "otro" }), { status: otroError });
    const falta = select.split(",").find((c) => !columnas.has(c));
    if (falta) return new Response(JSON.stringify({ code: "42703", message: `column tx_items.${falta} does not exist` }), { status: 400 });
    const offset = Number(url.searchParams.get("offset") ?? 0);
    return Response.json(filas.slice(offset));
  };
}

describe("columnas opcionales del lector", () => {
  const sinMeta = new Set(COLUMNS.tx.split(",").filter((c) => c !== "meta_ref"));

  it("COLUMNS.tx pide meta_ref (control: sin esto el caso de abajo no mide nada)", () => {
    expect(COLUMNS.tx.split(",")).toContain("meta_ref");
  });

  it("sin la columna en la nube, relee sin ella una sola vez y devuelve las filas", async () => {
    const log: string[] = [];
    const reader = new YalaReader(ENV, "t", nube(sinMeta, [{ sync_id: "a" }], log));
    const { rows } = await reader.all("tx_items", [["select", COLUMNS.tx]]);
    expect(rows).toEqual([{ sync_id: "a" }]);
    await reader.all("tx_items", [["select", COLUMNS.tx]]);
    // 1.ª página: con meta_ref (falla) y sin ella; página vacía; 2.ª lectura: ya sin pedirla.
    expect(log.filter((s) => s.includes("meta_ref"))).toHaveLength(1);
    expect(log.length).toBe(5);
  });

  it("con la columna, la pide y no relee", async () => {
    const log: string[] = [];
    const reader = new YalaReader(ENV, "t", nube(new Set([...sinMeta, "meta_ref"]), [{ sync_id: "a", meta_ref: "uso:x" }], log));
    const { rows } = await reader.all("tx_items", [["select", COLUMNS.tx]]);
    expect(rows).toEqual([{ sync_id: "a", meta_ref: "uso:x" }]);
    expect(log.every((s) => s.includes("meta_ref"))).toBe(true);
  });

  it("otro error no se toma por una columna que falta", async () => {
    const reader = new YalaReader(ENV, "t", nube(sinMeta, [], [], 401));
    await expect(reader.all("tx_items", [["select", COLUMNS.tx]])).rejects.toBeInstanceOf(UpstreamError);
    expect(optionalColumnsToDrop('PostgREST tx_items 400: {"code":"42703","message":"column tx_items.note does not exist"}', COLUMNS.tx)).toEqual([]);
    expect(optionalColumnsToDrop('PostgREST tx_items 403: {"code":"42501"}', "sync_id,amount")).toEqual([]);
  });
});

describe("columnas opcionales: permiso por columnas (42501)", () => {
  it("relee sin meta_ref si la nube no deja leerla, y lo recuerda", async () => {
    const log: string[] = [];
    let n = 0;
    const fetcher: Fetcher = async (input) => {
      const select = new URL(input instanceof Request ? input.url : String(input)).searchParams.get("select") ?? "";
      log.push(select);
      if (select.includes("meta_ref")) return new Response(JSON.stringify({ code: "42501", message: "permission denied for table tx_items" }), { status: 403 });
      return Response.json(n++ === 0 ? [{ sync_id: "a" }] : []);
    };
    const reader = new YalaReader(ENV, "t", fetcher);
    expect((await reader.all("tx_items", [["select", COLUMNS.tx]])).rows).toEqual([{ sync_id: "a" }]);
    expect(log.filter((s) => s.includes("meta_ref"))).toHaveLength(1);
  });

  it("si sin meta_ref tampoco deja leer, sale el error y no se recuerda nada", async () => {
    const log: string[] = [];
    const fetcher: Fetcher = async (input) => {
      log.push(new URL(input instanceof Request ? input.url : String(input)).searchParams.get("select") ?? "");
      return new Response(JSON.stringify({ code: "42501", message: "permission denied for table tx_items" }), { status: 403 });
    };
    const reader = new YalaReader(ENV, "t", fetcher);
    await expect(reader.all("tx_items", [["select", COLUMNS.tx]])).rejects.toBeInstanceOf(UpstreamError);
    await expect(reader.all("tx_items", [["select", COLUMNS.tx]])).rejects.toBeInstanceOf(UpstreamError);
    expect(log.filter((s) => s.includes("meta_ref"))).toHaveLength(2);
  });
});

describe("gasto pagado con «Usar» de una meta", () => {
  it("es el prefijo exacto «uso:», como `MetaRef.esUso`", () => {
    expect(isGoalUse({ meta_ref: "uso:3F2B8C1E-5A4D-4E6F-9B7A-1C2D3E4F5A6B" })).toBe(true);
    expect(isGoalUse({ meta_ref: "interes" })).toBe(false);
    expect(isGoalUse({ meta_ref: "USO:x" })).toBe(false);
    expect(isGoalUse({ meta_ref: null })).toBe(false);
    expect(isGoalUse({})).toBe(false);
  });
});
