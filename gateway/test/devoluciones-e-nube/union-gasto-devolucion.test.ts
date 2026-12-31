/**
 * La unión entre un gasto y sus devoluciones (`tx_items.refund_bag_id`, manifest v20) por las rutas REALES del Worker, con
 * una app anterior (v19) y una nueva (v20) sobre la misma cuenta. OFFLINE: PostgREST y `apply_delta` son de mentira, con
 * LWW por unidad; la base de verdad la prueba `sql/correr.sh`.
 *
 * Lo que fija: cada app verifica la cuenta con su propio Merkle y le cuadra, la anterior no ve la columna, y editar desde
 * la anterior no borra la unión. Mutantes que mata: quitar `since: 20` (el v19 recibe la columna y su Merkle diverge) y
 * meter la columna en el grupo `money` (la edición de importe del v19 se rechaza por grupo incompleto).
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import { canonRowC1 } from "../../src/sync/canon";
import { MANIFEST_VERSION, SYNCABLE_ENTITIES, manifest, validateUpsertShape } from "../../src/sync/manifest";
import { entityHash, hex, leafChannel1, merkleRoot } from "../../src/sync/merkle";

const SUB = "11111111-2222-3333-4444-555555555555";
const VALID = "valid-user-jwt";

vi.mock("../../src/sync/userauth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../../src/sync/userauth")>();
  return {
    ...actual,
    verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === VALID ? { sub: SUB, token } : null)),
  };
});

const { default: app } = await import("../../src/index");

const GASTO = "5a1b2c3d-1111-4222-8333-944455556666";
const DEVOLUCION = "6b2c3d4e-2222-4333-8444-a55566667777";
/** Con mayúsculas, como `UUID().uuidString` en Swift: la columna es texto y no se normaliza. */
const UNION = "9A0B1C2D-3E4F-4A5B-8C6D-7E8F9A0B1C2D";
const hlc = (hora: string, nodo: string) => `2026-12-31T${hora}:00.000Z-0000-00000000000000${nodo}`;

type Fila = Record<string, unknown> & { field_hlcs: Record<string, string> };

/** La base de mentira: `tx_items` en memoria y `apply_delta` con LWW por unidad; las demás tablas, vacías. */
class Nube {
  filas = new Map<string, Fila>();
  seq = 0;
  selects: string[] = [];

  aplicar(a: { p_sync_id: string; p_fields: Record<string, Record<string, unknown>>; p_field_hlcs: Record<string, string>; p_row_hlc: string }) {
    const fila: Fila = this.filas.get(a.p_sync_id) ?? {
      sync_id: a.p_sync_id, hlc: a.p_row_hlc, deleted: false, deleted_hlc: null, schema_version: 1, field_hlcs: {},
      ...Object.fromEntries(Object.keys(manifest.entities.tx_items.columns).map((c) => [c, null])),
    };
    let gano = false;
    for (const [unidad, columnas] of Object.entries(a.p_fields)) {
      if ((fila.field_hlcs[unidad] ?? "") >= a.p_field_hlcs[unidad]) continue;
      Object.assign(fila, columnas);
      fila.field_hlcs[unidad] = a.p_field_hlcs[unidad];
      gano = true;
    }
    if (!gano) return { noop: true };
    fila.hlc = String(fila.hlc) > a.p_row_hlc ? fila.hlc : a.p_row_hlc;
    fila.server_seq = ++this.seq;
    this.filas.set(a.p_sync_id, fila);
    return { noop: false };
  }

  fetch = async (input: unknown, init?: RequestInit) => {
    const url = new URL(typeof input === "string" ? input : (input as Request).url);
    const ruta = url.pathname.split("/rest/v1/")[1];
    const json = (b: unknown) => new Response(JSON.stringify(b), { status: 200, headers: { "content-type": "application/json" } });
    if (ruta === "rpc/apply_delta") return json(this.aplicar(JSON.parse(String(init?.body))));
    if (ruta !== "tx_items") return json([]);
    const select = url.searchParams.get("select") ?? "*";
    this.selects.push(select);
    const desde = Number((url.searchParams.get("server_seq") ?? "gt.0").slice(3));
    return json([...this.filas.values()].filter((f) => Number(f.server_seq) > desde).sort((a, b) =>
      url.searchParams.get("order") === "sync_id.asc" ? (String(a.sync_id) < String(b.sync_id) ? -1 : 1) : Number(a.server_seq) - Number(b.server_seq)));
  };
}

/** Una app de la versión `v`: guarda lo que baja y calcula su Merkle solo con las columnas que ELLA conoce. */
class Telefono {
  local = new Map<string, Record<string, unknown>>();
  cursor = 0;
  constructor(readonly v: number) {}

  /** Lista propia, sin pasar por `resolveCapabilitySet`: si el Worker poda mal, no se equivocan los dos igual. */
  get columnas(): string[] {
    return Object.entries(manifest.entities.tx_items.columns).filter(([c, s]) => (s.since ?? 1) <= this.v && c !== "local_day").map(([c]) => c);
  }

  async pide(ruta: string, body?: unknown) {
    const res = await app.fetch(
      new Request(`https://gw.local${ruta}`, {
        method: body ? "POST" : "GET",
        headers: { Authorization: `Bearer ${VALID}`, "X-Yala-Capability-Set": `v${this.v}`, "Content-Type": "application/json" },
        body: body ? JSON.stringify(body) : undefined,
      }),
      { ENVIRONMENT: "staging", ENFORCE: "observe", SUPABASE_URL: "https://devoluciones-unit.local", SUPABASE_ANON_KEY: "anon", JWT_SIGNING_SECRET: "s" } as unknown as Env,
      { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext,
    );
    expect(res.status).toBe(200);
    return (await res.json()) as Record<string, any>;
  }

  async sube(syncId: string, fields: Record<string, unknown>, cuando: string) {
    const unidades = Object.keys(fields).map((c) => manifest.entities.tx_items.columns[c].group_key ?? c);
    const r = await this.pide("/sync/push", {
      deltas: [{ entity_type: "tx_items", sync_id: syncId, client_mutation_id: `${syncId}-${cuando}`, op: "upsert", fields,
        field_hlcs: Object.fromEntries(unidades.map((u) => [u, cuando])), hlc: cuando, schema_version: 1 }],
    });
    return r.results[0] as { status: string; reason?: string };
  }

  async baja() {
    const r = await this.pide(`/sync/pull?since=${this.cursor}`);
    for (const d of r.deltas) this.local.set(d.sync_id, { ...this.local.get(d.sync_id), ...d.fields });
    this.cursor = r.max_server_seq;
    return r;
  }

  /** ¿El Merkle del servidor es el de este teléfono? */
  async verifica() {
    const remoto = await this.pide("/sync/merkle");
    const hojas = await Promise.all([...this.local].map(async ([syncId, f]) => ({ syncId, leaf: await leafChannel1(syncId, canonRowC1("tx_items", f, this.columnas)) })));
    const tablas = new Map<string, Uint8Array>();
    for (const e of SYNCABLE_ENTITIES) tablas.set(e, await entityHash(e === "tx_items" ? hojas : []));
    expect(remoto.root).toBe(hex(await merkleRoot(tablas)));
    return remoto;
  }
}

/** El grupo `money` entero: el Worker rechaza uno a medias. */
const dinero = (amount: string) => ({
  amount, amount_in_preferred_currency: amount, preferred_currency_code: "PEN", exchange_rate: "1.00000000", is_exchange_rate_provisional: false,
});

describe("la unión entre un gasto y sus devoluciones viaja en la v20", () => {
  let nube: Nube;
  let anterior: Telefono;
  let nuevo: Telefono;

  beforeEach(async () => {
    nube = new Nube();
    vi.stubGlobal("fetch", vi.fn(nube.fetch));
    anterior = new Telefono(19);
    nuevo = new Telefono(20);
    expect((await nuevo.sube(GASTO, { note: "Cena", ...dinero("-100.0000"), refund_bag_id: UNION }, hlc("10:00", "aa"))).status).toBe("applied");
    expect((await nuevo.sube(DEVOLUCION, { note: "Yape de Ana", ...dinero("30.0000"), refund_bag_id: UNION }, hlc("10:01", "aa"))).status).toBe("applied");
    await nuevo.baja();
    await anterior.baja();
  });
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it("el contrato: `refund_bag_id`, texto opcional, suelta, desde la 20, con la forma de `transfer_pair_id`", () => {
    const columna = manifest.entities.tx_items.columns.refund_bag_id;
    expect(columna).toEqual({ ...manifest.entities.tx_items.columns.transfer_pair_id, since: 20 });
    expect(columna).toEqual({ pg_type: "text", format: "utf8", safe: true, since: 20 });
    expect(MANIFEST_VERSION).toBeGreaterThanOrEqual(20);
    expect(validateUpsertShape("tx_items", { refund_bag_id: null }, { refund_bag_id: hlc("10:00", "aa") })).toBeNull();
  });

  it("la app nueva baja la unión tal cual en los dos registros; la anterior baja los registros sin ella", () => {
    expect([...nuevo.local.values()].map((f) => f.refund_bag_id)).toEqual([UNION, UNION]);
    expect(anterior.local.get(GASTO)!.note).toBe("Cena");
    for (const f of anterior.local.values()) expect(f).not.toHaveProperty("refund_bag_id");
  });

  it("a las dos les cuadra el Merkle, y el Worker solo le pide la columna a la base para la nueva", async () => {
    nube.selects = [];
    await anterior.verifica();
    expect(nube.selects).toHaveLength(1);
    expect(nube.selects[0]).not.toContain("refund_bag_id");
    const remoto = await nuevo.verifica();
    expect(nube.selects[1].split(",")).toContain("refund_bag_id");
    expect(remoto.entities.tx_items.count).toBe(2);
  });

  it("editar el nombre y el importe desde la anterior conserva la unión, y a las dos les vuelve a cuadrar", async () => {
    expect((await anterior.sube(GASTO, { note: "Cena con amigos", ...dinero("-120.0000") }, hlc("11:00", "bb"))).status).toBe("applied");
    expect(nube.filas.get(GASTO)).toMatchObject({ note: "Cena con amigos", amount: "-120.0000", refund_bag_id: UNION });
    expect(nube.filas.get(GASTO)!.field_hlcs.refund_bag_id).toBe(hlc("10:00", "aa"));
    await anterior.baja();
    await nuevo.baja();
    expect(nuevo.local.get(GASTO)).toMatchObject({ note: "Cena con amigos", refund_bag_id: UNION });
    await anterior.verifica();
    await nuevo.verifica();
  });

  it("un registro creado con la anterior no tiene unión, y a las dos les cuadra", async () => {
    const taxi = "7c3d4e5f-3333-4444-8555-b66677778888";
    expect((await anterior.sube(taxi, { note: "Taxi", ...dinero("-12.0000") }, hlc("11:30", "bb"))).status).toBe("applied");
    await anterior.baja();
    await nuevo.baja();
    expect(nuevo.local.get(taxi)!.refund_bag_id).toBeNull();
    await anterior.verifica();
    await nuevo.verifica();
  });

  it("quitar la devolución desde la nueva la vacía con null y no toca el gasto", async () => {
    expect((await nuevo.sube(DEVOLUCION, { refund_bag_id: null }, hlc("12:00", "aa"))).status).toBe("applied");
    await nuevo.baja();
    await anterior.baja();
    expect(nuevo.local.get(DEVOLUCION)!.refund_bag_id).toBeNull();
    expect(nuevo.local.get(GASTO)!.refund_bag_id).toBe(UNION);
    await anterior.verifica();
    await nuevo.verifica();
  });
});
