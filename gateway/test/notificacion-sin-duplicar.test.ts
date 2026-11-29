/**
 * Notificación sin duplicar (2.3): el push del correo del banco sale con `mutable-content` y con lo que la extensión del
 * iPhone necesita para emparejarlo con la Bandeja (`yala.match`). Lo que fija, por gravedad si se rompiera:
 *  - el aviso conserva lo de antes (texto por `loc-key`, `content-available`, `thread-id` fijo, enlace al borrador) y suma
 *    `mutable-content: 1`: sin él iOS no despierta la extensión;
 *  - `yala.match` lleva importe en positivo, tipo, moneda, comercio limpio, últimos 4 y fecha, tal como los leyó la cola;
 *  - nada de eso se guarda aparte ni sale en un log o un canario: viaja solo en el payload de APNs.
 *
 * Los datos son sintéticos.
 */
import { describe, expect, it, vi, afterEach } from "vitest";
import type { Env } from "../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../src/push/apns";

const serverCanarySpy = vi.fn();
vi.mock("../src/serverCanary", () => ({ serverCanary: (...args: unknown[]) => serverCanarySpy(...args) }));

const { bankMailMatch, bankMailPushPayload, composeBankMailAlert, notifyBankMailDraft, BANK_MAIL_THREAD_ID } = await import(
  "../src/mail/notify"
);
const { rememberMailPushToken } = await import("../src/mail/store");
const { makeMailD1 } = await import("./mail.fakeD1");

const SUB = "11111111-2222-3333-4444-555555555555";
const TOKEN = "c".repeat(64);

const DRAFT = {
  kind: "expense" as const,
  amount: 69,
  currency: "PEN",
  merchant: "  BENINO   MIRAFLORES ",
  date: "2026-11-28",
  bank: "BCP",
  account_last4: "9523",
};

function makeKV() {
  const store = new Map<string, { value: string; metadata?: unknown }>();
  const puts: string[] = [];
  const kv = {
    async get(key: string) {
      return store.get(key)?.value ?? null;
    },
    async put(key: string, value: string, opts?: { metadata?: unknown }) {
      puts.push(`${key}=${value}`);
      store.set(key, { value, metadata: opts?.metadata });
    },
    async delete(key: string) {
      store.delete(key);
    },
    async list(opts: { prefix?: string; limit?: number }) {
      const keys = [...store.entries()]
        .filter(([k]) => k.startsWith(opts.prefix ?? ""))
        .slice(0, opts.limit ?? 1000)
        .map(([name, v]) => ({ name, metadata: v.metadata }));
      return { keys, list_complete: true, cacheStatus: null };
    },
  };
  return { kv: kv as unknown as KVNamespace, puts };
}

function makeEnv() {
  const { db, sqlite } = makeMailD1();
  const { kv, puts } = makeKV();
  const env = {
    DB: db,
    KV: kv,
    ENFORCE: "observe",
    OPENAI_API_KEY: "sk-test",
    SUPABASE_URL: "https://supabase.test",
    SUPABASE_ANON_KEY: "anon",
    APNS_AUTH_KEY: "pem",
    APNS_KEY_ID: "KEY",
  } as unknown as Env;
  return { env, sqlite, puts };
}

afterEach(() => {
  vi.restoreAllMocks();
  serverCanarySpy.mockReset();
});

describe("el payload del aviso", () => {
  it("suma mutable-content y conserva todo lo de antes", () => {
    const p = bankMailPushPayload("d-9", DRAFT) as {
      aps: Record<string, unknown>;
      yala: Record<string, unknown>;
      deepLink: string;
    };
    expect(p.aps["mutable-content"]).toBe(1);
    expect(p.aps["content-available"]).toBe(1);
    expect(p.aps["thread-id"]).toBe(BANK_MAIL_THREAD_ID);
    expect(p.aps.sound).toBe("default");
    expect(p.aps.alert).toEqual(composeBankMailAlert(DRAFT));
    expect(p.yala.kind).toBe("bank-mail");
    expect(p.yala.mailDraftId).toBe("d-9");
    expect(p.deepLink).toBe("inbox/mail/d-9");
  });

  it("lleva lo justo para emparejar: importe en positivo, tipo, moneda, comercio limpio, últimos 4 y fecha", () => {
    const p = bankMailPushPayload("d-9", DRAFT) as { yala: { match: unknown } };
    expect(p.yala.match).toEqual({
      amount: 69,
      kind: "expense",
      currency: "PEN",
      merchant: "BENINO MIRAFLORES",
      last4: "9523",
      date: "2026-11-28",
    });
  });

  it("sin comercio ni tarjeta, nulos; un ingreso conserva su tipo; un importe negativo sale en positivo", () => {
    expect(bankMailMatch({ ...DRAFT, merchant: "   ", account_last4: null })).toMatchObject({ merchant: null, last4: null });
    expect(bankMailMatch({ ...DRAFT, kind: "income", amount: -1200 })).toMatchObject({ kind: "income", amount: 1200 });
  });

  it("el comercio se corta a 40 letras, como el del texto", () => {
    const largo = "A".repeat(60);
    expect((bankMailMatch({ ...DRAFT, merchant: largo }).merchant ?? "").length).toBe(40);
  });

  it("no lleva el banco, el tipo de cuenta ni lo que propuso la IA", () => {
    const m = bankMailMatch({
      ...DRAFT,
      account_kind: "credit_card",
      suggested_subcategory: "Restaurantes",
      suggested_account: "Visa BCP",
    }) as unknown as Record<string, unknown>;
    expect(Object.keys(m).sort()).toEqual(["amount", "currency", "date", "kind", "last4", "merchant"]);
  });
});

describe("el envío", () => {
  const ok: ApnsPushResult = { delivered: true, status: 200, host: "h", topic: "t" };

  it("manda el payload con mutable-content a cada dispositivo", async () => {
    const { env } = makeEnv();
    await rememberMailPushToken(env, SUB, TOKEN, "ios-prod");
    const sent: ApnsPushRequest[] = [];
    const send = vi.fn(async (_e: Env, req: ApnsPushRequest) => {
      sent.push(req);
      return ok;
    });
    expect(await notifyBankMailDraft(env, SUB, "d-9", DRAFT, send)).toBe(1);
    expect(sent).toHaveLength(1);
    expect((sent[0].payload as { aps: Record<string, unknown> }).aps["mutable-content"]).toBe(1);
  });

  it("no guarda nada nuevo ni deja el importe o el comercio en logs ni canarios", async () => {
    const { env, sqlite, puts } = makeEnv();
    await rememberMailPushToken(env, SUB, TOKEN, "ios-prod");
    const putsAntes = puts.length;
    const filasAntes = JSON.stringify(sqlite.prepare("SELECT * FROM mail_drafts").all());
    const logs: string[] = [];
    vi.spyOn(console, "log").mockImplementation((...a: unknown[]) => void logs.push(a.join(" ")));
    vi.spyOn(console, "warn").mockImplementation((...a: unknown[]) => void logs.push(a.join(" ")));
    vi.spyOn(console, "error").mockImplementation((...a: unknown[]) => void logs.push(a.join(" ")));
    const send = vi.fn(async (): Promise<ApnsPushResult> => ({
      delivered: false,
      status: 500,
      body: '{"reason":"InternalServerError"}',
      host: "h",
      topic: "t",
    }));
    await notifyBankMailDraft(env, SUB, "d-9", DRAFT, send);
    expect(puts.length).toBe(putsAntes);
    expect(JSON.stringify(sqlite.prepare("SELECT * FROM mail_drafts").all())).toBe(filasAntes);
    const rastro = [...logs, ...serverCanarySpy.mock.calls.map((c) => JSON.stringify(c.slice(1)))].join("\n");
    expect(rastro).not.toContain("BENINO");
    expect(rastro).not.toContain("69");
    expect(rastro).not.toContain("9523");
  });
});
