/**
 * Correo del banco por reenvío (2.3). Lo que fija, por gravedad si se rompiera:
 *  - un fallo del proveedor deja reintentar el mismo aviso (sin cupo desde el 2026-11-29: `correo-banco-gratis.test.ts`);
 *  - una dirección que no es nuestra se rechaza sin leer nada, y el código de Gmail no pasa por la IA;
 *  - la cola es de la CUENTA: `ack` con el id de otra cuenta no borra nada;
 *  - la lectura sale con su propio tope de tokens y el texto recortado (hasta reconciliar con S1);
 *  - el correo no se guarda: en D1 solo queda el movimiento.
 *
 * Los correos de aquí son SINTÉTICOS, escritos con la forma de los avisos de bancos peruanos; no son avisos reales.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { codeFromRecipient, CODE_ALPHABET, CODE_LENGTH, generateCode, mailConfig } from "../src/mail/address";
import { gmailConfirmationCode, isGmailForwardingConfirmation } from "../src/mail/gmail";
import { MAX_TEXT_CHARS, parseMail, textForModel } from "../src/mail/mime";
import { MAIL_READ_MAX_OUTPUT_TOKENS, parseReading, readBankEmail, type ReadOutcome } from "../src/mail/read";
import { processIncomingMail, MAX_RAW_BYTES, MAIL_USAGE_TASK, type IncomingMail } from "../src/mail/email";
import type { AIUsageRecord } from "../src/ai/usage";
import { BANK_MAIL_SUGGESTION_MIN_CONFIDENCE } from "../src/mail/notify";
import { getOrCreateAddress } from "../src/mail/store";
import { makeMailD1 } from "./mail.fakeD1";

const SUB = "11111111-2222-3333-4444-555555555555";
const OTHER = "99999999-8888-7777-6666-555555555555";
const CFG = mailConfig({});

function envWith(db: D1Database): Env {
  return { DB: db, ENFORCE: "observe", OPENAI_API_KEY: "sk-test" } as unknown as Env;
}

function rawMail(opts: { from: string; subject: string; html?: string; text?: string; messageId?: string }): string {
  const headers = [
    `From: ${opts.from}`,
    `To: yo@gmail.com`,
    `Subject: ${opts.subject}`,
    opts.messageId ? `Message-ID: <${opts.messageId}>` : "",
    "MIME-Version: 1.0",
  ].filter(Boolean);
  if (opts.html) {
    return [...headers, "Content-Type: text/html; charset=utf-8", "Content-Transfer-Encoding: quoted-printable", "", opts.html].join("\r\n");
  }
  return [...headers, "Content-Type: text/plain; charset=utf-8", "", opts.text ?? ""].join("\r\n");
}

function incoming(to: string, raw: string): IncomingMail & { rejected: string | null } {
  const bytes = new TextEncoder().encode(raw);
  const msg = {
    to,
    rawSize: bytes.byteLength,
    rejected: null as string | null,
    raw: async () => bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer,
    setReject(reason: string) {
      msg.rejected = reason;
    },
  };
  return msg;
}

const BCP_PURCHASE = rawMail({
  from: "BCP <notificaciones@notificacionesbcp.com.pe>",
  subject: "Realizaste un consumo con tu Tarjeta de Débito BCP",
  messageId: "bcp-1@example.test",
  html: "<html><body><table><tr><td>Monto</td><td>S/ 45.90</td></tr><tr><td>Empresa</td><td>TAMBO SAN ISIDRO</td></tr><tr><td>N=C3=BAmero de Tarjeta</td><td>****4321</td></tr></table></body></html>",
});

const reading = (over: Partial<Record<string, unknown>> = {}): ReadOutcome => ({
  ok: true,
  usage: { inputTokens: 300, outputTokens: 60, cachedInputTokens: 0, reasoningTokens: 20 },
  reading: {
    isTransaction: true,
    kind: "expense",
    amount: 45.9,
    currency: "PEN",
    merchant: "TAMBO SAN ISIDRO",
    merchantName: "Tambo",
    date: "2026-11-04",
    bank: "BCP",
    accountLast4: "4321",
    accountKind: null,
    subcategory: null,
    subcategoryConfidence: 0,
    account: null,
    accountConfidence: 0,
    ...over,
  },
});

afterEach(() => vi.restoreAllMocks());

describe("la dirección", () => {
  it("genera 10 caracteres del alfabeto sin ambiguos", () => {
    for (let i = 0; i < 50; i++) {
      const code = generateCode();
      expect(code).toHaveLength(CODE_LENGTH);
      for (const ch of code) expect(CODE_ALPHABET).toContain(ch);
    }
    expect(CODE_ALPHABET).not.toMatch(/[01ilo]/);
  });

  it("lee el código del destinatario del sobre, con mayúsculas y <>", () => {
    expect(codeFromRecipient("auto+abcdefghjk@yalainbox.com", CFG)).toBe("abcdefghjk");
    expect(codeFromRecipient("<AUTO+ABCDEFGHJK@YalaInbox.com>", CFG)).toBe("abcdefghjk");
  });

  it("rechaza lo que no es nuestro", () => {
    expect(codeFromRecipient("auto@yalainbox.com", CFG)).toBeNull();
    expect(codeFromRecipient("auto+abcdefghjk@otro.pe", CFG)).toBeNull();
    expect(codeFromRecipient("otro+abcdefghjk@yalainbox.com", CFG)).toBeNull();
    expect(codeFromRecipient("auto+abc@yalainbox.com", CFG)).toBeNull();
    expect(codeFromRecipient("auto+abcdefghj0@yalainbox.com", CFG)).toBeNull(); // 0 no está en el alfabeto
  });
});

describe("el código de Gmail", () => {
  it("sale del asunto en inglés y en español", () => {
    expect(gmailConfirmationCode({ subject: "(#123456789) Gmail Forwarding Confirmation - Receive Mail from yo@gmail.com", text: "" })).toBe("123456789");
    expect(gmailConfirmationCode({ subject: "(n.º 987654321) Confirmación de reenvío de Gmail - Recibir correo de yo@gmail.com", text: "" })).toBe("987654321");
  });

  it("y del cuerpo si el asunto no lo trae", () => {
    expect(gmailConfirmationCode({ subject: "Confirmación de reenvío", text: "Código de confirmación: 555666777" })).toBe("555666777");
  });

  it("solo cuenta el remitente de Google", () => {
    expect(isGmailForwardingConfirmation({ from: "forwarding-noreply@google.com" })).toBe(true);
    expect(isGmailForwardingConfirmation({ from: "forwarding-noreply@google.com.evil.pe" })).toBe(false);
  });
});

describe("el texto del correo", () => {
  it("convierte el HTML quoted-printable del banco en texto", async () => {
    const mail = await parseMail(BCP_PURCHASE);
    expect(mail.from).toBe("notificaciones@notificacionesbcp.com.pe");
    expect(mail.text).toContain("S/ 45.90");
    expect(mail.text).toContain("Número de Tarjeta");
    expect(mail.text).not.toContain("<td>");
  });

  it("recorta lo que va al modelo", async () => {
    const mail = await parseMail(rawMail({ from: "x@y.pe", subject: "largo", text: "a".repeat(20000) }));
    expect(textForModel(mail).length).toBe(MAX_TEXT_CHARS);
  });
});

describe("la lectura con IA", () => {
  it("sale con su tope propio, esquema estricto y el modelo de la fila", async () => {
    let sent: Record<string, unknown> = {};
    const fetchStub = vi.fn(async (_url: string, init: RequestInit) => {
      sent = JSON.parse(String(init.body)) as Record<string, unknown>;
      const content = JSON.stringify({ is_transaction: true, kind: "expense", amount: 45.9, currency: "pen", merchant: "TAMBO", date: "2026-11-04", bank: "BCP", account_last4: "4321" });
      return new Response(JSON.stringify({ model: "gpt-6-luna", choices: [{ message: { content } }], usage: { prompt_tokens: 10, completion_tokens: 5 } }), { status: 200 });
    });
    const out = await readBankEmail("Asunto: x", { keys: { openai: "sk" }, fetch: fetchStub }, "2026-11-04");
    expect(sent.max_completion_tokens).toBe(MAIL_READ_MAX_OUTPUT_TOKENS);
    expect((sent.response_format as { type: string }).type).toBe("json_schema");
    expect(sent.model).toBe("gpt-6-luna");
    expect(out.ok && out.reading.currency).toBe("PEN");
  });

  it("un 5xx es fallo del proveedor; un 400, no", async () => {
    const f = (status: number) => vi.fn(async () => new Response("{}", { status }));
    expect(await readBankEmail("x", { keys: { openai: "sk" }, fetch: f(503) }, "2026-11-04")).toMatchObject({ ok: false, providerFailed: true, status: 503 });
    expect(await readBankEmail("x", { keys: { openai: "sk" }, fetch: f(400) }, "2026-11-04")).toMatchObject({ ok: false, providerFailed: false, status: 400 });
  });

  it("valida lo que contesta el modelo", () => {
    const r = parseReading(JSON.stringify({ is_transaction: true, kind: "expense", amount: -3, currency: "soles", merchant: "  ", date: "4/11/2026", bank: "BCP", account_last4: "12345" }));
    expect(r).toEqual({
      isTransaction: true,
      kind: "expense",
      amount: null,
      currency: null,
      merchant: null,
      merchantName: null,
      date: null,
      bank: "BCP",
      accountLast4: null,
      accountKind: null,
      subcategory: null,
      subcategoryConfidence: 0,
      account: null,
      accountConfidence: 0,
    });
    expect(parseReading("no es json")).toBeNull();
    // El nombre limpio (2.3.1): se toma si hay comercio, recortado a 40; sin comercio, null aunque el modelo lo dé.
    const clean = parseReading(JSON.stringify({ is_transaction: true, merchant: "APPLE.COM/BILL", merchant_name: " Apple " }));
    expect(clean?.merchantName).toBe("Apple");
    const orphan = parseReading(JSON.stringify({ is_transaction: true, merchant: null, merchant_name: "Apple" }));
    expect(orphan?.merchantName).toBeNull();
    const long = parseReading(JSON.stringify({ is_transaction: true, merchant: "X", merchant_name: "A".repeat(90) }));
    expect(long?.merchantName).toHaveLength(40);
    expect(parseReading(JSON.stringify({ kind: "expense" }))).toBeNull();
  });
});

describe("la cuenta, por el banco del aviso (YAL-760)", () => {
  const cuenta = (name: string, kind = "bank account") => ({ name, kind, currency: "PEN" });
  const leer = (accounts: ReturnType<typeof cuenta>[], over: Record<string, unknown> = {}) => {
    const r = parseReading(
      JSON.stringify({ is_transaction: true, kind: "expense", amount: 66.68, currency: "PEN", merchant: "PVEA", bank: "Sip", account: null, account_confidence: 0, ...over }),
      { expenseSubcategories: [], incomeSubcategories: [], accounts },
    )!;
    return [r.account, r.accountConfidence];
  };

  it("el gasto de S/ 66.68: la IA leyó «Sip» y dejó la cuenta vacía; se propone la cuenta Sip con confianza de sobra", () => {
    const [nombre, confianza] = leer([cuenta("BCP"), cuenta("Sip")]);
    expect(nombre).toBe("Sip");
    expect(confianza).toBeGreaterThanOrEqual(BANK_MAIL_SUGGESTION_MIN_CONFIDENCE);
  });

  it("el nombre puede llevar más palabras, tildes o la palabra banco", () => {
    expect(leer([cuenta("SIP Sueldo")])[0]).toBe("SIP Sueldo");
    expect(leer([cuenta("Visa Falabella", "credit card")], { bank: "Banco Falabella" })[0]).toBe("Visa Falabella");
    expect(leer([cuenta("Caja Arequípa")], { bank: "Caja Arequipa" })[0]).toBe("Caja Arequípa");
  });

  it("lo que eligió la IA manda, con su propia confianza", () => {
    expect(leer([cuenta("Sip"), cuenta("BCP")], { account: "BCP", account_confidence: 0.3 })).toEqual(["BCP", 0.3]);
  });

  it("con dos cuentas del banco no se elige, aunque el tipo apunte a una", () => {
    expect(leer([cuenta("Sip Crédito", "credit card"), cuenta("Sip Débito")], { account_kind: "credit_card" })).toEqual([null, 0]);
  });

  it("si el tipo o los 4 dígitos contradicen, vacía", () => {
    expect(leer([cuenta("Sip")], { account_kind: "credit_card" })).toEqual([null, 0]);
    expect(leer([cuenta("Sip", "credit card")], { account_kind: "debit_card" })).toEqual([null, 0]);
    expect(leer([cuenta("Sip 1234")], { account_last4: "9523" })).toEqual([null, 0]);
    expect(leer([cuenta("Sip 9523")], { account_last4: "9523", account_kind: "debit_card" })[0]).toBe("Sip 9523");
  });

  it("sin banco, sin cuenta que lo nombre, con el nombre dentro de otra palabra o sin lista: vacía", () => {
    expect(leer([cuenta("Sip")], { bank: null })).toEqual([null, 0]);
    expect(leer([cuenta("Sip")], { bank: "Banco" })).toEqual([null, 0]);
    expect(leer([cuenta("BCP")])).toEqual([null, 0]);
    expect(leer([cuenta("Sipán")])).toEqual([null, 0]);
    expect(leer([])).toEqual([null, 0]);
  });
});

describe("la entrada de Email Routing", () => {
  async function setup(pro = false) {
    const { db, sqlite } = makeMailD1();
    const env = envWith(db);
    const row = await getOrCreateAddress(env, SUB);
    if (pro) {
      sqlite.prepare("INSERT INTO account_entitlements VALUES (?, 'pro', ?, 'txn', 'jwt', 0, 0)").run(SUB, Date.now() + 86_400_000);
    }
    return { env, sqlite, to: `auto+${row.code}@yalainbox.com` };
  }

  it("rechaza una dirección que no existe sin leer nada", async () => {
    const { env } = await setup();
    const read = vi.fn();
    const msg = incoming("auto+zzzzzzzzzz@yalainbox.com", BCP_PURCHASE);
    expect(await processIncomingMail(msg, env, { read })).toBe("rejected_unknown");
    expect(msg.rejected).not.toBeNull();
    expect(read).not.toHaveBeenCalled();
  });

  it("deja el movimiento en la cola, sin guardar el correo", async () => {
    const { env, sqlite, to } = await setup();
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read: async () => reading() })).toBe("draft");
    const rows = sqlite.prepare("SELECT payload FROM mail_drafts WHERE user_id = ?").all(SUB) as { payload: string }[];
    expect(rows).toHaveLength(1);
    const payload = JSON.parse(rows[0].payload) as Record<string, unknown>;
    expect(payload).toEqual({
      kind: "expense",
      amount: 45.9,
      currency: "PEN",
      merchant: "TAMBO SAN ISIDRO",
      merchant_name: "Tambo",
      date: "2026-11-04",
      bank: "BCP",
      account_last4: "4321",
      account_kind: null,
      suggested_subcategory: null,
      suggested_subcategory_confidence: 0,
      suggested_account: null,
      suggested_account_confidence: 0,
      // Solo la huella SHA-256 del contenido, para separar un reenvío de otra compra (YAL-653).
      content_hash: expect.stringMatching(/^[0-9a-f]{64}$/),
    });
    expect(rows[0].payload).not.toContain("consumo con tu Tarjeta"); // ni el asunto
  });

  it("un correo que no es movimiento no deja nada en la cola", async () => {
    const { env, sqlite, to } = await setup();
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read: async () => reading({ isTransaction: false, amount: null, kind: null }) })).toBe("not_transaction");
    expect(sqlite.prepare("SELECT count(*) AS n FROM mail_drafts").get()).toEqual({ n: 0 });
  });

  it("un fallo del proveedor deja reintentar el mismo aviso", async () => {
    const { env, to } = await setup();
    const failed: ReadOutcome = { ok: false, providerFailed: true, status: 503 };
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read: async () => failed })).toBe("provider_failed");
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read: async () => reading() })).toBe("draft");
  });

  it("el mismo aviso dos veces se lee una", async () => {
    const { env, to } = await setup();
    const read = vi.fn(async () => reading());
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read })).toBe("draft");
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read })).toBe("duplicate");
    expect(read).toHaveBeenCalledTimes(1);
  });

  it("guarda el código de Gmail sin IA", async () => {
    const { env, sqlite, to } = await setup();
    const read = vi.fn();
    const raw = rawMail({ from: "Gmail Team <forwarding-noreply@google.com>", subject: "(#123456789) Gmail Forwarding Confirmation - Receive Mail from yo@gmail.com", text: "Confirmation code: 123456789" });
    expect(await processIncomingMail(incoming(to, raw), env, { read })).toBe("gmail_code");
    expect(read).not.toHaveBeenCalled();
    const row = sqlite.prepare("SELECT gmail_code, trial_used FROM mail_addresses").get() as Record<string, unknown>;
    expect(row).toEqual({ gmail_code: "123456789", trial_used: 0 });
  });

  it("deja su fila en el registro de uso de S1, sin nada del correo", async () => {
    const { env, to } = await setup();
    const rows: AIUsageRecord[] = [];
    const sink = { record: (e: AIUsageRecord) => rows.push(e) };
    const withCall: ReadOutcome = {
      ...reading(),
      call: { status: 200, usage: { inputTokens: 300, outputTokens: 60, cachedInputTokens: 0, reasoningTokens: 20 }, model: "gpt-6-luna", finishReason: "stop", attempts: 1 },
    } as ReadOutcome;
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read: async () => withCall, usage: sink })).toBe("draft");
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({ task: MAIL_USAGE_TASK, category: "mail", provider: "openai", model: "gpt-6-luna", status: 200, inputTokens: 300, outputTokens: 60 });
    expect(JSON.stringify(rows[0])).not.toMatch(/TAMBO|BCP|4321|45\.9/);
  });

  it("el código de Gmail no deja fila de uso (no pasa por la IA)", async () => {
    const { env, to } = await setup();
    const rows: AIUsageRecord[] = [];
    const raw = rawMail({ from: "forwarding-noreply@google.com", subject: "(#123456789) Gmail Forwarding Confirmation", text: "" });
    await processIncomingMail(incoming(to, raw), env, { read: vi.fn(), usage: { record: (e: AIUsageRecord) => rows.push(e) } });
    expect(rows).toHaveLength(0);
  });

  it("rechaza lo que pasa de 256 KB", async () => {
    const { env, to } = await setup();
    const msg = incoming(to, BCP_PURCHASE);
    msg.rawSize = MAX_RAW_BYTES + 1;
    expect(await processIncomingMail(msg, env, { read: vi.fn() })).toBe("rejected_size");
    expect(msg.rejected).not.toBeNull();
  });

  it("corta en 50 correos al día por dirección", async () => {
    const { env, sqlite, to } = await setup(true);
    const today = new Date().toISOString().slice(0, 10);
    sqlite.prepare("UPDATE mail_addresses SET day_key = ?, day_count = 50").run(today);
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read: vi.fn() })).toBe("daily_cap");
    sqlite.prepare("UPDATE mail_addresses SET day_key = '2000-01-01', day_count = 50").run();
    expect(await processIncomingMail(incoming(to, BCP_PURCHASE), env, { read: async () => reading() })).toBe("draft");
  });
});

describe("las rutas de la app", () => {
  async function appWith() {
    vi.resetModules();
    vi.doMock("../src/sync/userauth", async (importOriginal) => {
      const actual = await importOriginal<typeof import("../src/sync/userauth")>();
      return {
        ...actual,
        verifyUserToken: vi.fn(async (_env: Env, token: string) =>
          token === "jwt-a" ? { sub: SUB, token } : token === "jwt-b" ? { sub: OTHER, token } : null,
        ),
      };
    });
    const { default: app } = await import("../src/index");
    const { db, sqlite } = makeMailD1();
    const env = envWith(db);
    const call = (method: string, path: string, jwt: string, body?: unknown) =>
      app.request(path, { method, headers: { authorization: `Bearer ${jwt}`, "content-type": "application/json" }, body: body ? JSON.stringify(body) : undefined }, env);
    return { call, sqlite };
  }

  it("crea una sola dirección por cuenta, sin cupo", async () => {
    const { call } = await appWith();
    const a = (await (await call("POST", "/mail/address", "jwt-a")).json()) as Record<string, unknown>;
    const b = (await (await call("POST", "/mail/address", "jwt-a")).json()) as Record<string, unknown>;
    expect(a.address).toMatch(/^auto\+[a-z2-9]{10}@yalainbox\.com$/);
    expect(b.address).toBe(a.address);
    // Sin Pro: los cuatro campos del cupo van fijos para las builds viejas (ver `correo-banco-gratis.test.ts`).
    expect(a).toMatchObject({ pro: true, trial_used: 0, skipped_quota: 0, gmail_confirmation: null });
  });

  it("sin JWT, 401", async () => {
    const { call } = await appWith();
    expect((await call("POST", "/mail/address", "malo")).status).toBe(401);
  });

  it("ack con el id de otra cuenta no borra nada", async () => {
    const { call, sqlite } = await appWith();
    sqlite.prepare("INSERT INTO mail_drafts VALUES ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', ?, ?, '{\"amount\":1}')").run(SUB, Date.now());
    const other = (await (await call("POST", "/mail/drafts/ack", "jwt-b", { ids: ["aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"] })).json()) as { deleted: number };
    expect(other.deleted).toBe(0);
    const list = (await (await call("GET", "/mail/drafts", "jwt-a")).json()) as { drafts: { id: string; amount: number }[] };
    expect(list.drafts).toEqual([expect.objectContaining({ id: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", amount: 1 })]);
    const mine = (await (await call("POST", "/mail/drafts/ack", "jwt-a", { ids: ["aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"] })).json()) as { deleted: number };
    expect(mine.deleted).toBe(1);
  });
});
