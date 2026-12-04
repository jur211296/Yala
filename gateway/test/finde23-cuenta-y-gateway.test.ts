/**
 * Lote «Cuenta y gateway 2.3» (2026-11-28). Dos cosas del gateway:
 *
 *  1. **El correo reintenta ante D1 saturada** (punto 4). Hasta este lote las rutas de `src/mail/` respondían el 503 de
 *     `app.onError` pero no reintentaban (el 25-nov `/mail/drafts` cayó en la misma traza que `/account/entitlement`).
 *     Con D1 real (SQLite) y el error de producción inyectado: un instante de saturación ya no llega a la app, nada se
 *     escribe dos veces, y con la saturación sostenida sale el 503 con `Retry-After` de siempre.
 *  2. **`reject_member` está en la lista permitida y avisa solo si de verdad rechazó** (punto 6). La regla del servidor
 *     —solo rechaza a quien sigue pendiente— vive en `qa/cloud/g23_reject_member.sql` y la prueba su banco; aquí, que
 *     el Worker la deja pasar con sus dos parámetros, sin llave de cifrado, y que con `changed: false` no despierta a
 *     nadie.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { exportPKCS8, generateKeyPair } from "jose";
import type { Env } from "../src/env";
import { notifyMembershipChange, PARAM_ALLOWLIST } from "../src/groups/rpc";
import { processIncomingMail, type IncomingMail } from "../src/mail/email";
import { formatAddress, mailConfig } from "../src/mail/address";
import { getOrCreateAddress } from "../src/mail/store";
import { _resetJwtCacheForTests } from "../src/push/apns";
import { makeMailD1 } from "./mail.fakeD1";

const SUB = "11111111-2222-3333-4444-555555555555";
const VALID = "valid-user-jwt";

vi.mock("../src/sync/userauth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../src/sync/userauth")>();
  return {
    ...actual,
    verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === VALID ? { sub: SUB, token } : null)),
  };
});

const { default: app } = await import("../src/index");

const AUTH = { authorization: `Bearer ${VALID}` };
const NOOP_CTX = { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext;

afterEach(() => {
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

// --------------------------------------------------------------------------------------------- D1 saturable

function errorSaturada(): Error {
  const causa = new Error("D1 DB is overloaded. Requests queued for too long.");
  return new Error("D1_ERROR: D1 DB is overloaded. Requests queued for too long.", { cause: causa });
}

type Op = "first" | "all" | "run" | "batch";

/**
 * El D1 del correo (`makeMailD1`, SQLite de verdad) con un punto donde inyectar la saturación. Una llamada que falla
 * NO ejecuta la sentencia —es lo que significa «queued for too long»—, y un batch falla entero.
 */
function mailD1Saturable() {
  const base = makeMailD1();
  const llamadas: { op: Op; sql: string; fallo: boolean }[] = [];
  let decide: (op: Op, sql: string) => boolean = () => false;
  const pasar = (op: Op, sql: string) => {
    const fallo = decide(op, sql);
    llamadas.push({ op, sql, fallo });
    if (fallo) throw errorSaturada();
  };
  const db = {
    prepare(sql: string) {
      const inner = base.db.prepare(sql);
      const wrap = {
        __inner: inner,
        bind(...p: unknown[]) {
          inner.bind(...p);
          return wrap;
        },
        async first<T>() {
          pasar("first", sql);
          return inner.first<T>();
        },
        async all<T>() {
          pasar("all", sql);
          return inner.all<T>();
        },
        async run() {
          pasar("run", sql);
          return inner.run();
        },
      };
      return wrap;
    },
    async batch(stmts: { __inner: D1PreparedStatement }[]) {
      pasar("batch", "batch");
      return base.db.batch(stmts.map((s) => s.__inner));
    },
  } as unknown as D1Database;
  return {
    db,
    sqlite: base.sqlite,
    llamadas,
    /** Falla las `n` primeras llamadas que casen con `filtro` (todas si no se da). */
    saturarPrimeras(n: number, filtro: (op: Op, sql: string) => boolean = () => true) {
      let quedan = n;
      decide = (op, sql) => {
        if (quedan > 0 && filtro(op, sql)) {
          quedan--;
          return true;
        }
        return false;
      };
    },
    saturarSiempre() {
      decide = () => true;
    },
    curar() {
      decide = () => false;
    },
  };
}

function mailEnv(db: D1Database): Env {
  return { ENVIRONMENT: "staging", ENFORCE: "observe", DB: db, OPENAI_API_KEY: "sk-test" } as unknown as Env;
}

function seedDraft(sqlite: ReturnType<typeof makeMailD1>["sqlite"], id: string, createdAt = Date.now()) {
  sqlite
    .prepare("INSERT INTO mail_drafts (id, user_id, created_at, payload) VALUES (?, ?, ?, ?)")
    .run(id, SUB, createdAt, JSON.stringify({ kind: "expense", amount: 10, currency: "PEN", merchant: "TAMBO" }));
}

const draftsGet = (env: Env) => app.fetch(new Request("https://gw.local/mail/drafts", { headers: AUTH }), env, NOOP_CTX);
const addressPost = (env: Env) =>
  app.fetch(new Request("https://gw.local/mail/address", { method: "POST", headers: AUTH }), env, NOOP_CTX);
const ackPost = (env: Env, ids: string[]) =>
  app.fetch(
    new Request("https://gw.local/mail/drafts/ack", {
      method: "POST",
      headers: { ...AUTH, "content-type": "application/json" },
      body: JSON.stringify({ ids }),
    }),
    env,
    NOOP_CTX,
  );

const ID_A = "aaaaaaaa-0000-4000-8000-000000000001";
const ID_B = "aaaaaaaa-0000-4000-8000-000000000002";

describe("correo del banco · D1 saturada (punto 4)", () => {
  it("GET /mail/drafts: un instante de saturación se reintenta y la app recibe sus movimientos", async () => {
    const d1 = mailD1Saturable();
    seedDraft(d1.sqlite, ID_A);
    d1.saturarPrimeras(2);

    const res = await draftsGet(mailEnv(d1.db));

    expect(res.status).toBe(200);
    const body = (await res.json()) as { drafts: { id: string }[] };
    expect(body.drafts.map((d) => d.id)).toEqual([ID_A]);
    expect(d1.llamadas.filter((l) => l.fallo)).toHaveLength(2);
  });

  it("GET /mail/drafts: con la saturación sostenida sale el 503 con Retry-After, tras 3 intentos", async () => {
    const d1 = mailD1Saturable();
    seedDraft(d1.sqlite, ID_A);
    d1.saturarSiempre();

    const res = await draftsGet(mailEnv(d1.db));

    expect(res.status).toBe(503);
    expect(res.headers.get("Retry-After")).toBe("2");
    // Solo la primera sentencia llega a intentarse: 3 veces y se rinde.
    expect(d1.llamadas).toHaveLength(3);
    // Y la fila sigue ahí: nada se escribió.
    expect(d1.sqlite.prepare("SELECT count(*) AS n FROM mail_drafts").get()).toEqual({ n: 1 });
  });

  // Desde el 2026-11-29 la ruta ya no lee el derecho Pro (correo gratis y sin cupo, `correo-banco-gratis.test.ts`):
  // queda la mitad del alta, y que la ruta no toque `account_entitlements`.
  it("POST /mail/address: la dirección se crea UNA vez aunque el alta se sature", async () => {
    const d1 = mailD1Saturable();
    let insertFallo = false;
    d1.saturarPrimeras(1, (op, sql) => {
      if (!insertFallo && sql.startsWith("INSERT OR IGNORE INTO mail_addresses")) return (insertFallo = true);
      return false;
    });

    const res = await addressPost(mailEnv(d1.db));

    expect(res.status).toBe(200);
    expect(insertFallo).toBe(true);
    expect(d1.sqlite.prepare("SELECT count(*) AS n FROM mail_addresses WHERE user_id = ?").get(SUB)).toEqual({ n: 1 });
    expect(d1.llamadas.some((l) => l.sql.includes("account_entitlements"))).toBe(false);
    const body = (await res.json()) as { address: string; pro: boolean };
    expect(body.pro).toBe(true);
  });

  it("la saturación que agota sus intentos en el alta NO se toma por un choque de código: sube como 503", async () => {
    const d1 = mailD1Saturable();
    d1.saturarSiempre();
    // La primera lectura también falla: getOrCreateAddress lanza sin probar códigos nuevos.
    await expect(getOrCreateAddress(mailEnv(d1.db), SUB)).rejects.toThrow(/overloaded/);
    // Con solo la inserción saturada, tampoco prueba un segundo código: 1 lectura + 3 intentos de la inserción.
    const d2 = mailD1Saturable();
    d2.saturarPrimeras(99, (_op, sql) => sql.startsWith("INSERT OR IGNORE INTO mail_addresses"));
    await expect(getOrCreateAddress(mailEnv(d2.db), SUB)).rejects.toThrow(/overloaded/);
    expect(d2.llamadas.filter((l) => l.sql.startsWith("INSERT"))).toHaveLength(3);
  });

  it("POST /mail/drafts/ack: el batch se reintenta entero y borra cada movimiento una vez", async () => {
    const d1 = mailD1Saturable();
    seedDraft(d1.sqlite, ID_A);
    seedDraft(d1.sqlite, ID_B);
    d1.saturarPrimeras(1, (op) => op === "batch");

    const res = await ackPost(mailEnv(d1.db), [ID_A, ID_B]);

    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ deleted: 2 });
    expect(d1.sqlite.prepare("SELECT count(*) AS n FROM mail_drafts").get()).toEqual({ n: 0 });
  });

  it("un error que no es de saturación sigue sin reintento (500 a la primera)", async () => {
    const d1 = mailD1Saturable();
    const rota = {
      prepare: () => ({
        bind() {
          return this;
        },
        async first() {
          throw new Error("D1_ERROR: no such table: mail_drafts");
        },
        async all() {
          throw new Error("D1_ERROR: no such table: mail_drafts");
        },
        async run() {
          throw new Error("D1_ERROR: no such table: mail_drafts");
        },
      }),
    } as unknown as D1Database;
    void d1;
    const res = await draftsGet(mailEnv(rota));
    expect(res.status).toBe(500);
  });

  it("el correo que llega: un instante de saturación al guardar el movimiento deja UN movimiento", async () => {
    const d1 = mailD1Saturable();
    const env = mailEnv(d1.db);
    const row = await getOrCreateAddress(env, SUB);
    // Pro: ya no cambia nada (sin cupo desde el 2026-11-29); se conserva para no tocar el escenario.
    d1.sqlite
      .prepare(
        "INSERT INTO account_entitlements (user_id, entitlement_product, entitlement_expires_at, original_transaction_id, bound_via, created_at, updated_at) VALUES (?, 'com.yala.pro.yearly', ?, 'txn', 'test', 0, 0)",
      )
      .run(SUB, Date.now() + 86_400_000);
    // Desde el 29-nov-2026 el movimiento y su «visto» se guardan en un batch (`insertDraftOnce`): se satura ese batch.
    d1.saturarPrimeras(1, (op) => op === "batch");

    const raw = [
      "From: BCP <notificaciones@notificacionesbcp.com.pe>",
      "To: yo@gmail.com",
      "Subject: Realizaste un consumo con tu Tarjeta de Débito BCP",
      "Message-ID: <finde23-1@example.test>",
      "MIME-Version: 1.0",
      "Content-Type: text/plain; charset=utf-8",
      "",
      "Monto S/ 45.90 en TAMBO SAN ISIDRO con tu tarjeta ****4321",
    ].join("\r\n");
    const bytes = new TextEncoder().encode(raw);
    const msg: IncomingMail = {
      to: formatAddress(row.code, mailConfig({})),
      rawSize: bytes.byteLength,
      raw: async () => bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer,
      setReject() {},
    } as unknown as IncomingMail;
    const reader = async () => ({
      ok: true as const,
      usage: { inputTokens: 1, outputTokens: 1, cachedInputTokens: 0, reasoningTokens: 0 },
      reading: {
        isTransaction: true,
        kind: "expense" as const,
        amount: 45.9,
        currency: "PEN",
        merchant: "TAMBO SAN ISIDRO",
        date: "2026-11-28",
        bank: "BCP",
        accountLast4: "4321",
        accountKind: null,
        subcategory: null,
        subcategoryConfidence: 0,
        account: null,
        accountConfidence: 0,
      },
    });

    const outcome = await processIncomingMail(msg, env, {
      read: reader,
      context: async () => null,
      notify: async () => 0,
    } as never);

    expect(d1.llamadas.some((l) => l.fallo && l.op === "batch")).toBe(true);
    expect(String(outcome)).not.toMatch(/error/i);
    expect(d1.sqlite.prepare("SELECT count(*) AS n FROM mail_drafts WHERE user_id = ?").get(SUB)).toEqual({ n: 1 });
  });
});

// ------------------------------------------------------------------------------------------ reject_member

const SUPA = "https://finde23-unit.local";

function groupsEnv(overrides: Partial<Env> = {}): Env {
  return {
    ENVIRONMENT: "staging",
    ENFORCE: "observe",
    SUPABASE_URL: SUPA,
    SUPABASE_ANON_KEY: "anon-key-unit",
    GROUPS_BACKEND_ROLLOUT_PERCENT: "100",
    GROUPS_ENC_KEY: "enc-key-unit-0123456789",
    ...overrides,
  } as unknown as Env;
}

function stubUpstream(rpcBody: unknown) {
  const calls: { url: string; fn: string | null; args: Record<string, unknown> | null }[] = [];
  vi.stubGlobal(
    "fetch",
    vi.fn(async (input: unknown, init?: RequestInit) => {
      const url = typeof input === "string" ? input : ((input as Request).url ?? String(input));
      const m = /\/rest\/v1\/rpc\/([^?]+)/.exec(url);
      const args = typeof init?.body === "string" ? (JSON.parse(init.body) as Record<string, unknown>) : null;
      calls.push({ url, fn: m ? m[1] : null, args });
      return new Response(JSON.stringify(rpcBody), { status: 200, headers: { "content-type": "application/json" } });
    }),
  );
  return calls;
}

describe("reject_member (punto 6)", () => {
  it("está en la lista permitida con sus dos parámetros, y el Worker no le inyecta la llave", async () => {
    expect([...(PARAM_ALLOWLIST.reject_member ?? [])].sort()).toEqual(["p_group_id", "p_member_key"]);
    const calls = stubUpstream({ group_id: "g-1", member_key: "mk-bea", status: "active", changed: false });

    const res = await app.fetch(
      new Request("https://gw.local/groups/rpc/reject_member", {
        method: "POST",
        headers: { ...AUTH, "content-type": "application/json" },
        body: JSON.stringify({ p_group_id: "g-1", p_member_key: "mk-bea", p_status: "removed" }),
      }),
      groupsEnv(),
      NOOP_CTX,
    );

    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ group_id: "g-1", member_key: "mk-bea", status: "active", changed: false });
    const rpc = calls.find((c) => c.fn === "reject_member");
    expect(rpc).toBeDefined();
    // Un parámetro de más se descarta en silencio; la llave nunca viaja a este RPC.
    expect(rpc!.args).toEqual({ p_group_id: "g-1", p_member_key: "mk-bea" });
  });

  it("con el canal apagado lo corta el kill-switch, como remove_member", async () => {
    const calls = stubUpstream({});
    const res = await app.fetch(
      new Request("https://gw.local/groups/rpc/reject_member", {
        method: "POST",
        headers: { ...AUTH, "content-type": "application/json" },
        body: JSON.stringify({ p_group_id: "g-1", p_member_key: "mk-bea" }),
      }),
      groupsEnv({ GROUPS_BACKEND_ROLLOUT_PERCENT: "0" } as Partial<Env>),
      NOOP_CTX,
    );
    expect(res.status).toBe(403);
    expect(calls.some((c) => c.fn === "reject_member")).toBe(false);
  });

  async function avisos(out: Record<string, unknown>) {
    _resetJwtCacheForTests();
    const { privateKey } = await generateKeyPair("ES256", { extractable: true });
    const pem = await exportPKCS8(privateKey);
    const env = {
      ENVIRONMENT: "staging",
      ENFORCE: "observe",
      APPLE_TEAM_ID: "3WKFFVD66J",
      APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
      APNS_KEY_ID: "TESTKEYID1",
      APNS_AUTH_KEY: pem,
      SUPABASE_URL: "https://stub.local",
      SUPABASE_ANON_KEY: "anon-stub",
      PUSH_ROLE_JWT: "machine.jwt.token",
    } as unknown as Env;
    const calls: string[] = [];
    vi.stubGlobal(
      "fetch",
      vi.fn(async (url: string | URL | Request) => {
        const u = typeof url === "string" ? url : url instanceof URL ? url.toString() : (url as Request).url;
        calls.push(u);
        if (u.includes("/rpc/")) return new Response("[]", { status: 200, headers: { "content-type": "application/json" } });
        return new Response("{}", { status: 200 });
      }),
    );
    const pending: Promise<unknown>[] = [];
    const ctx = {
      env,
      get executionCtx() {
        return { waitUntil: (p: Promise<unknown>) => pending.push(p), passThroughOnException() {} };
      },
    } as never;
    notifyMembershipChange(ctx, { userJWT: "dummy.jwt.token", sub: "u-a" }, "reject_member", out);
    await Promise.all(pending);
    return calls;
  }

  it("avisa a la persona solo cuando de verdad la rechazó", async () => {
    const rechazada = await avisos({ group_id: "g-1", member_key: "mk-bea", status: "rejected", changed: true });
    expect(rechazada.some((u) => u.includes("/rpc/get_group_member_push_tokens"))).toBe(true);
  });

  it("con changed:false (otro admin ya la aprobó) no despierta a nadie", async () => {
    const yaDentro = await avisos({ group_id: "g-1", member_key: "mk-bea", status: "active", changed: false });
    expect(yaDentro).toHaveLength(0);
  });
});
