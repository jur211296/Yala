/**
 * Aviso del banco por push y propuesta de la IA en la lectura del correo (2.3, aviso-banco-push). Lo que fija, por
 * gravedad si se rompiera:
 *  - un movimiento que entra en la cola manda UN aviso visible a cada dispositivo de la cuenta, con `content-available`,
 *    `thread-id` fijo y el enlace al borrador; un correo que no es movimiento (o sin cupo) no avisa;
 *  - el aviso sale DESPUÉS de dejar el movimiento en la cola, y nunca tumba la lectura;
 *  - el token muerto se borra del KV; el monto y el comercio no se loguean;
 *  - `/push/register` refleja el token en el KV de la cuenta y `/push/unregister` lo borra; el borrado de cuenta también;
 *  - la lectura usa la lista de la persona y descarta un nombre que no está en ella; sin lista no propone;
 *  - el caso real de Jürgen (27-nov): BCP, tarjeta de crédito, ****9523 → `account_kind = credit_card`.
 *
 * Los correos y nombres de aquí son sintéticos (el del caso real sin el titular).
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { Hono } from "hono";
import type { Env } from "../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../src/push/apns";
import { exportPKCS8, generateKeyPair } from "jose";

vi.mock("../src/groups/routes", () => ({
  requireUserAndAttest: async () => ({ sub: "11111111-2222-3333-4444-555555555555", userJWT: "jwt-test" }),
}));

const { processIncomingMail } = await import("../src/mail/email");
const { BANK_MAIL_LOC_KEYS, BANK_MAIL_THREAD_ID, bankMailPushPayload, composeBankMailAlert, formatNoticeAmount, notifyBankMailDraft } =
  await import("../src/mail/notify");
const { contextBlock, parseReading, readBankEmail } = await import("../src/mail/read");
const {
  deleteMailData,
  getOrCreateAddress,
  listMailPushTokens,
  parseMailContext,
  readMailContext,
  rememberMailPushToken,
  saveMailContext,
} = await import("../src/mail/store");
const { handleMailContext } = await import("../src/mail/routes");
const { bankMailCollapseId, hasRecentTwinDraft } = await import("../src/mail/notify");
const { APNS_COLLAPSE_ID_MAX_BYTES, _resetJwtCacheForTests, collapseIdHeader, sendPush } = await import("../src/push/apns");
const { handlePushRegister, handlePushUnregister } = await import("../src/push/register");
const { makeMailD1 } = await import("./mail.fakeD1");

const SUB = "11111111-2222-3333-4444-555555555555";
const TOKEN_A = "a".repeat(64);
const TOKEN_B = "b".repeat(64);

/** KV en memoria con `list` por prefijo y metadatos, que es lo que usa el reflejo de tokens. */
function makeKV() {
  const store = new Map<string, { value: string; metadata?: unknown }>();
  const kv = {
    async get(key: string) {
      return store.get(key)?.value ?? null;
    },
    async put(key: string, value: string, opts?: { metadata?: unknown }) {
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
  return { kv: kv as unknown as KVNamespace, store };
}

function makeEnv(withApns = true) {
  const { db, sqlite } = makeMailD1();
  const { kv, store } = makeKV();
  const env = {
    DB: db,
    KV: kv,
    ENFORCE: "observe",
    OPENAI_API_KEY: "sk-test",
    SUPABASE_URL: "https://supabase.test",
    SUPABASE_ANON_KEY: "anon",
    ...(withApns ? { APNS_AUTH_KEY: "pem", APNS_KEY_ID: "KEY" } : {}),
  } as unknown as Env;
  return { env, sqlite, store };
}

const DRAFT = {
  kind: "expense" as const,
  amount: 25.9,
  currency: "PEN",
  merchant: "TAMBO SAN ISIDRO",
  merchantName: null,
  date: "2026-11-27",
  bank: "BCP",
  account_last4: "9523",
};

function rawMail(subject: string, body: string): ArrayBuffer {
  const text = [
    "From: BCP <notificaciones@notificacionesbcp.com.pe>",
    "To: yo@gmail.com",
    `Subject: ${subject}`,
    "Message-ID: <bcp-9523@example.test>",
    "MIME-Version: 1.0",
    "Content-Type: text/plain; charset=utf-8",
    "",
    body,
  ].join("\r\n");
  return new TextEncoder().encode(text).buffer as ArrayBuffer;
}

/** El aviso del caso real (27-nov 21:28), sin el nombre del titular. */
const BCP_9523 = rawMail(
  "Realizaste un consumo con tu Tarjeta de Crédito BCP",
  "Realizaste un consumo de S/ 69.00 con tu Tarjeta de Crédito BCP en MP*BENINO.\nTarjeta: ************9523\nFecha: 27 de noviembre de 2026 - 09:28 PM",
);

function incoming(to: string, raw: ArrayBuffer) {
  return { to, rawSize: raw.byteLength, raw: async () => raw, setReject: () => undefined };
}

const reading = (over: Record<string, unknown> = {}) => ({
  ok: true as const,
  usage: null,
  reading: {
    isTransaction: true,
    kind: "expense" as const,
    amount: 69,
    currency: "PEN",
    merchant: "MP*BENINO",
    merchantName: null,
    date: "2026-11-27",
    bank: "BCP",
    accountLast4: "9523",
    accountKind: "credit_card" as const,
    subcategory: null,
    subcategoryConfidence: 0,
    account: "BCP Crédito",
    accountConfidence: 0.9,
    ...over,
  },
});

afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

describe("el texto del aviso", () => {
  it("formatea el importe como lo enseña la app", () => {
    expect(formatNoticeAmount(25.9, "PEN")).toBe("S/ 25.90");
    expect(formatNoticeAmount(1250.5, "USD")).toBe("US$ 1,250.50");
    expect(formatNoticeAmount(10, "CLP")).toBe("CLP 10.00");
    expect(formatNoticeAmount(10, null)).toBe("10.00");
  });

  it("elige la clave por tipo y comercio, con el número de huecos del contrato", () => {
    const cases = [
      composeBankMailAlert(DRAFT),
      composeBankMailAlert({ ...DRAFT, merchant: null }),
      composeBankMailAlert({ ...DRAFT, kind: "income" }),
      composeBankMailAlert({ ...DRAFT, kind: "income", merchant: "  " }),
    ];
    expect(cases.map((a) => a["loc-key"])).toEqual([
      "notifications.bankMail.expense",
      "notifications.bankMail.expenseNoMerchant",
      "notifications.bankMail.income",
      "notifications.bankMail.incomeNoMerchant",
    ]);
    for (const a of cases) {
      expect(a["title-loc-key"]).toBe("notifications.bankMail.title");
      expect(a["loc-args"]).toHaveLength(BANK_MAIL_LOC_KEYS[a["loc-key"]]);
    }
    expect(cases[0]["loc-args"]).toEqual(["S/ 25.90", "TAMBO SAN ISIDRO"]);
  });

  it("con el nombre limpio de la lectura (2.3.1), el aviso dice ese; vacío o ausente, el del correo", () => {
    expect(composeBankMailAlert({ ...DRAFT, merchant_name: "Tambo" })["loc-args"]).toEqual(["S/ 25.90", "Tambo"]);
    expect(composeBankMailAlert({ ...DRAFT, merchant_name: "  " })["loc-args"]).toEqual(["S/ 25.90", "TAMBO SAN ISIDRO"]);
    expect(composeBankMailAlert({ ...DRAFT, merchant_name: null })["loc-args"]).toEqual(["S/ 25.90", "TAMBO SAN ISIDRO"]);
  });

  it("es visible, despierta a la app, se agrupa y lleva el enlace al borrador", () => {
    const p = bankMailPushPayload("d-1", DRAFT) as { aps: Record<string, unknown>; yala: Record<string, unknown>; deepLink: string };
    expect(p.aps["content-available"]).toBe(1);
    expect(p.aps["thread-id"]).toBe(BANK_MAIL_THREAD_ID);
    expect(p.aps.sound).toBe("default");
    expect(p.aps.alert).toBeTruthy();
    expect(p.yala).toMatchObject({ kind: "bank-mail", mailDraftId: "d-1" });
    expect(p.deepLink).toBe("inbox/mail/d-1");
  });
});

describe("el envío del aviso", () => {
  const ok: ApnsPushResult = { delivered: true, status: 200, host: "h", topic: "t" };

  it("sin APNs configurado no manda nada", async () => {
    const { env } = makeEnv(false);
    await rememberMailPushToken(env, SUB, TOKEN_A, "ios-prod");
    const send = vi.fn(async () => ok);
    expect(await notifyBankMailDraft(env, SUB, "d-1", DRAFT, send)).toBe(0);
    expect(send).not.toHaveBeenCalled();
  });

  it("sin tokens no manda nada", async () => {
    const { env } = makeEnv();
    const send = vi.fn(async () => ok);
    expect(await notifyBankMailDraft(env, SUB, "d-1", DRAFT, send)).toBe(0);
    expect(send).not.toHaveBeenCalled();
  });

  it("manda una alerta a cada dispositivo, al APNs que toca", async () => {
    const { env } = makeEnv();
    await rememberMailPushToken(env, SUB, TOKEN_A, "ios-prod");
    await rememberMailPushToken(env, SUB, TOKEN_B, "ios-sandbox");
    const sent: ApnsPushRequest[] = [];
    const send = vi.fn(async (_e: Env, req: ApnsPushRequest) => {
      sent.push(req);
      return ok;
    });
    expect(await notifyBankMailDraft(env, SUB, "d-1", DRAFT, send)).toBe(2);
    expect(sent.map((r) => [r.deviceToken, r.sandbox, r.pushType])).toEqual([
      [TOKEN_A, false, "alert"],
      [TOKEN_B, true, "alert"],
    ]);
  });

  it("un token muerto se borra del KV y el resto sigue; el log no lleva monto ni comercio", async () => {
    const { env } = makeEnv();
    await rememberMailPushToken(env, SUB, TOKEN_A, "ios-prod");
    await rememberMailPushToken(env, SUB, TOKEN_B, "ios-prod");
    const logs: string[] = [];
    vi.spyOn(console, "log").mockImplementation((...a: unknown[]) => void logs.push(a.join(" ")));
    const send = vi.fn(async (_e: Env, req: ApnsPushRequest): Promise<ApnsPushResult> =>
      req.deviceToken === TOKEN_A
        ? { delivered: false, status: 410, body: '{"reason":"Unregistered"}', host: "h", topic: "t" }
        : { delivered: false, status: 500, body: '{"reason":"InternalServerError"}', host: "h", topic: "t" },
    );
    expect(await notifyBankMailDraft(env, SUB, "d-1", DRAFT, send)).toBe(0);
    expect((await listMailPushTokens(env, SUB)).map((t) => t.deviceToken)).toEqual([TOKEN_B]);
    expect(logs.join("\n")).not.toContain("TAMBO");
    expect(logs.join("\n")).not.toContain("25.9");
  });

  it("un envío que lanza no tumba nada", async () => {
    const { env } = makeEnv();
    await rememberMailPushToken(env, SUB, TOKEN_A, "ios-prod");
    const send = vi.fn(async () => {
      throw new Error("red");
    });
    expect(await notifyBankMailDraft(env, SUB, "d-1", DRAFT, send)).toBe(0);
  });
});

describe("la recepción del correo avisa", () => {
  async function setup() {
    const made = makeEnv();
    const row = await getOrCreateAddress(made.env, SUB);
    return { ...made, to: `auto+${row.code}@yalainbox.com` };
  }

  it("avisa una vez, con el id del borrador ya en la cola y lo que propuso la IA", async () => {
    const { env, sqlite, to } = await setup();
    const calls: { draftId: string; payload: Record<string, unknown>; queued: number }[] = [];
    const outcome = await processIncomingMail(incoming(to, BCP_9523), env, {
      read: async () => reading(),
      context: async () => null,
      notify: async (_e, _u, draftId, payload) => {
        const queued = (sqlite.prepare("SELECT COUNT(*) AS n FROM mail_drafts WHERE id = ?").get(draftId) as { n: number }).n;
        calls.push({ draftId, payload: payload as unknown as Record<string, unknown>, queued });
        return 1;
      },
    });
    expect(outcome).toBe("draft");
    expect(calls).toHaveLength(1);
    expect(calls[0].queued).toBe(1);
    expect(calls[0].payload).toMatchObject({ account_kind: "credit_card", suggested_account: "BCP Crédito", account_last4: "9523" });
  });

  it("un correo que no es movimiento no avisa", async () => {
    const { env, to } = await setup();
    const notify = vi.fn(async () => 1);
    const outcome = await processIncomingMail(incoming(to, BCP_9523), env, {
      read: async () => reading({ isTransaction: false, amount: null }),
      context: async () => null,
      notify,
    });
    expect(outcome).toBe("not_transaction");
    expect(notify).not.toHaveBeenCalled();
  });

  it("le pasa a la lectura la lista guardada de la persona", async () => {
    const { env, to } = await setup();
    await saveMailContext(env, SUB, { expenseSubcategories: ["Restaurantes"], incomeSubcategories: [], accounts: [] });
    let seen: unknown = "no llamada";
    await processIncomingMail(incoming(to, BCP_9523), env, {
      read: async (_t, _e, _d, ctx) => {
        seen = ctx;
        return reading();
      },
      notify: async () => 0,
    });
    expect(seen).toEqual({ expenseSubcategories: ["Restaurantes"], incomeSubcategories: [], accounts: [] });
  });
});

describe("la lectura con la lista de la persona", () => {
  const ctx = {
    expenseSubcategories: ["Restaurantes", "Supermercado"],
    incomeSubcategories: ["Sueldo"],
    accounts: [
      { name: "BCP Crédito", kind: "credit card", currency: "PEN" },
      { name: "BCP Débito", kind: "bank account", currency: "PEN" },
    ],
  };
  const answer = (over: Record<string, unknown>) =>
    JSON.stringify({
      is_transaction: true,
      kind: "expense",
      amount: 69,
      currency: "PEN",
      merchant: "MP*BENINO",
      merchantName: null,
      date: "2026-11-27",
      bank: "BCP",
      account_last4: "9523",
      account_kind: "credit_card",
      subcategory: null,
      subcategory_confidence: 0,
      account: "bcp crédito",
      account_confidence: 0.85,
      ...over,
    });

  it("acepta un nombre de la lista (sin distinguir mayúsculas) y lo devuelve como está en ella", () => {
    const r = parseReading(answer({}), ctx);
    expect(r).toMatchObject({ accountKind: "credit_card", account: "BCP Crédito", accountConfidence: 0.85, subcategory: null });
  });

  it("descarta un nombre inventado, y sin lista no propone nada", () => {
    expect(parseReading(answer({ account: "Interbank Oro", subcategory: "Comida" }), ctx)).toMatchObject({ account: null, subcategory: null });
    expect(parseReading(answer({}), null)).toMatchObject({ account: null, accountConfidence: 0 });
  });

  it("una clase que no conoce se trata como no dicha", () => {
    expect(parseReading(answer({ account_kind: "prepaid" }), ctx)?.accountKind).toBeNull();
  });

  it("manda la lista dentro de la MISMA llamada, sin datos de más", async () => {
    let sent = "";
    vi.stubGlobal(
      "fetch",
      vi.fn(async (_url: string, init: RequestInit) => {
        sent = String(init.body);
        return new Response(JSON.stringify({ choices: [{ message: { content: answer({}) } }], model: "m", usage: {} }), { status: 200 });
      }),
    );
    const out = await readBankEmail("aviso", { keys: { openai: "sk" } }, "2026-11-28", ctx);
    expect(out.ok).toBe(true);
    expect(sent).toContain("BCP Crédito | credit card | PEN");
    expect(sent).toContain("Restaurantes");
    expect(contextBlock(null)).toBe("");
  });
});

describe("la lista y los tokens en el KV", () => {
  it("valida la lista: recorta, quita repetidos y cuentas sin forma", () => {
    const ctx = parseMailContext({
      expenseSubcategories: ["Comida", "Comida", "  ", 3, "Línea\nrota"],
      incomeSubcategories: [],
      accounts: [
        { name: "BCP Crédito", kind: "credit card", currency: "pen" },
        { name: "Sin divisa", kind: "credit card", currency: "soles" },
        { name: "Rara", kind: "tarjeta", currency: "PEN" },
      ],
    });
    expect(ctx).toEqual({
      expenseSubcategories: ["Comida", "Línea rota"],
      incomeSubcategories: [],
      accounts: [{ name: "BCP Crédito", kind: "credit card", currency: "PEN" }],
    });
    expect(parseMailContext({ accounts: [] })).toBeNull();
  });

  it("POST /mail/context guarda la lista de la cuenta del JWT", async () => {
    const { env } = makeEnv();
    const app = new Hono<{ Bindings: Env }>();
    app.post("/mail/context", handleMailContext);
    const res = await app.fetch(
      new Request("https://gw.local/mail/context", {
        method: "POST",
        body: JSON.stringify({ expenseSubcategories: ["Comida"], incomeSubcategories: ["Sueldo"], accounts: [] }),
      }),
      env,
    );
    expect(res.status).toBe(200);
    expect(await readMailContext(env, SUB)).toEqual({ expenseSubcategories: ["Comida"], incomeSubcategories: ["Sueldo"], accounts: [] });
  });

  it("/push/register refleja el token y /push/unregister lo borra", async () => {
    const { env } = makeEnv();
    vi.stubGlobal("fetch", vi.fn(async () => new Response(null, { status: 201 })));
    const app = new Hono<{ Bindings: Env }>();
    app.post("/push/register", handlePushRegister);
    app.post("/push/unregister", handlePushUnregister);
    const post = (path: string, body: unknown) =>
      app.fetch(new Request(`https://gw.local${path}`, { method: "POST", body: JSON.stringify(body) }), env);

    expect((await post("/push/register", { device_token: TOKEN_A, platform: "ios-sandbox" })).status).toBe(200);
    expect(await listMailPushTokens(env, SUB)).toEqual([{ deviceToken: TOKEN_A, platform: "ios-sandbox" }]);
    expect((await post("/push/unregister", { device_token: TOKEN_A })).status).toBe(200);
    expect(await listMailPushTokens(env, SUB)).toEqual([]);
  });

  it("el registro sigue saliendo bien aunque el KV falle", async () => {
    const { env } = makeEnv();
    (env as unknown as { KV: unknown }).KV = {
      put: async () => {
        throw new Error("kv");
      },
    };
    vi.stubGlobal("fetch", vi.fn(async () => new Response(null, { status: 201 })));
    vi.spyOn(console, "log").mockImplementation(() => undefined);
    const app = new Hono<{ Bindings: Env }>();
    app.post("/push/register", handlePushRegister);
    const res = await app.fetch(
      new Request("https://gw.local/push/register", { method: "POST", body: JSON.stringify({ device_token: TOKEN_A, platform: "ios-prod" }) }),
      env,
    );
    expect(res.status).toBe(200);
  });

  it("el borrado de cuenta se lleva la lista y los tokens", async () => {
    const { env, store } = makeEnv();
    await getOrCreateAddress(env, SUB);
    await saveMailContext(env, SUB, { expenseSubcategories: ["Comida"], incomeSubcategories: [], accounts: [] });
    await rememberMailPushToken(env, SUB, TOKEN_A, "ios-prod");
    await rememberMailPushToken(env, "otra-cuenta", TOKEN_B, "ios-prod");
    await deleteMailData(env, SUB);
    expect([...store.keys()]).toEqual([`pushtok:otra-cuenta:${TOKEN_B}`]);
  });
});

describe("dos avisos iguales no llegan dos veces (2.4, apple-pay-banco-sin-doble-aviso)", () => {
  const ok: ApnsPushResult = { delivered: true, status: 200, host: "h", topic: "t" };

  it("el aviso lleva un collapse-id derivado del movimiento: igual para el mismo, distinto para otro", async () => {
    const a = await bankMailCollapseId(DRAFT);
    expect(a).toMatch(/^bm-[0-9a-f]{32}$/);
    expect(new TextEncoder().encode(a).length).toBeLessThanOrEqual(APNS_COLLAPSE_ID_MAX_BYTES);
    // El mismo movimiento con el comercio escrito de otra forma (ruido, mayúsculas): el mismo id.
    expect(await bankMailCollapseId({ ...DRAFT, merchant: "Tambo San Isidro S.A.C." })).toBe(a);
    for (const other of [{ amount: 26 }, { merchant: "WONG" }, { date: "2026-11-28" }, { kind: "income" as const }, { currency: "USD" }]) {
      expect(await bankMailCollapseId({ ...DRAFT, ...other })).not.toBe(a);
    }
    // Sin importe ni comercio legibles en la cabecera.
    expect(a).not.toContain("25.90");
    expect(a.toLowerCase()).not.toContain("tambo");
  });

  it("notify manda el collapse-id a cada dispositivo", async () => {
    const { env } = makeEnv();
    await rememberMailPushToken(env, SUB, TOKEN_A, "ios-prod");
    const sent: ApnsPushRequest[] = [];
    await notifyBankMailDraft(env, SUB, "d-1", DRAFT, async (_e, req) => {
      sent.push(req);
      return ok;
    });
    expect(sent[0].collapseId).toBe(await bankMailCollapseId(DRAFT));
  });

  it("el mismo token dos veces recibe un solo aviso", async () => {
    const { env, store } = makeEnv();
    await rememberMailPushToken(env, SUB, TOKEN_A, "ios-prod");
    // El KV guarda por token en minúsculas, así que no debería pasar: se siembra a mano con otra caja.
    store.set(`pushtok:${SUB}:${TOKEN_A.toUpperCase()}`, { value: "ios-prod", metadata: { platform: "ios-prod" } });
    expect(await listMailPushTokens(env, SUB)).toHaveLength(2);
    const send = vi.fn(async () => ok);
    expect(await notifyBankMailDraft(env, SUB, "d-1", DRAFT, send)).toBe(1);
    expect(send).toHaveBeenCalledTimes(1);
  });

  it("sendPush pone la cabecera apns-collapse-id, y la omite si pasa de 64 bytes", async () => {
    _resetJwtCacheForTests();
    const { privateKey } = await generateKeyPair("ES256", { extractable: true });
    const env = {
      ENVIRONMENT: "staging",
      APPLE_TEAM_ID: "TEAMID1234",
      APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
      APNS_KEY_ID: "TESTKEYID1",
      APNS_AUTH_KEY: await exportPKCS8(privateKey),
    } as unknown as Env;
    const headers: Record<string, string>[] = [];
    vi.stubGlobal(
      "fetch",
      vi.fn(async (_url: string, init: RequestInit) => {
        headers.push(init.headers as Record<string, string>);
        return new Response("", { status: 200 });
      }),
    );
    await sendPush(env, { deviceToken: TOKEN_A, sandbox: true, pushType: "alert", collapseId: "bm-abc" });
    await sendPush(env, { deviceToken: TOKEN_A, sandbox: true, pushType: "alert", collapseId: "x".repeat(65) });
    await sendPush(env, { deviceToken: TOKEN_A, sandbox: true, pushType: "alert" });
    expect(headers[0]["apns-collapse-id"]).toBe("bm-abc");
    expect(headers[1]["apns-collapse-id"]).toBeUndefined();
    expect(headers[2]["apns-collapse-id"]).toBeUndefined();
    expect(collapseIdHeader("x".repeat(64))).toEqual({ "apns-collapse-id": "x".repeat(64) });
    _resetJwtCacheForTests();
  });

  it("el segundo correo del banco del mismo movimiento en 10 min deja su borrador y no avisa; uno distinto sí", async () => {
    const { env, sqlite } = makeEnv();
    const row = await getOrCreateAddress(env, SUB);
    const to = `auto+${row.code}@yalainbox.com`;
    const notify = vi.fn(async () => 1);
    vi.spyOn(console, "log").mockImplementation(() => undefined);
    const t0 = Date.parse("2026-11-28T02:28:00Z");
    const recibir = (id: string, at: number, over: Record<string, unknown> = {}) => {
      const raw = new TextEncoder().encode(
        ["From: BCP <notificaciones@notificacionesbcp.com.pe>", `Message-ID: <${id}@example.test>`, "Subject: consumo", "", "cuerpo"].join("\r\n"),
      ).buffer as ArrayBuffer;
      return processIncomingMail(incoming(to, raw), env, { read: async () => reading(over), context: async () => null, notify, now: () => at });
    };
    await recibir("uno", t0);
    await recibir("dos", t0 + 60_000);
    expect(notify).toHaveBeenCalledTimes(1);
    await recibir("otro-importe", t0 + 90_000, { amount: 70 });
    expect(notify).toHaveBeenCalledTimes(2);
    // Pasados 10 min desde el último gemelo, el mismo movimiento vuelve a avisar.
    await recibir("tarde", t0 + 12 * 60_000);
    expect(notify).toHaveBeenCalledTimes(3);
    expect((sqlite.prepare("SELECT COUNT(*) AS n FROM mail_drafts").get() as { n: number }).n).toBe(4);
  });

  it("lo de Yala web o la IA en la cola no cuenta como gemelo", async () => {
    const { env, sqlite } = makeEnv();
    const now = Date.now();
    sqlite
      .prepare("INSERT INTO mail_drafts (id, user_id, created_at, payload) VALUES (?, ?, ?, ?)")
      .run("web-1", SUB, now, JSON.stringify({ ...DRAFT, source: "web" }));
    sqlite
      .prepare("INSERT INTO mail_drafts (id, user_id, created_at, payload) VALUES (?, ?, ?, ?)")
      .run("d-2", SUB, now, JSON.stringify(DRAFT));
    expect(await hasRecentTwinDraft(env, SUB, "d-2", DRAFT, now)).toBe(false);
  });
});
