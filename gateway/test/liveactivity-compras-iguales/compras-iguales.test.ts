/**
 * Dos compras reales iguales por correo en 10 minutos avisan las dos (YAL-653, caso borde H11 de la auditoría de Live
 * Activities del 20-dic-2026). Lo que fija, por gravedad si se rompiera:
 *  - dos correos DISTINTOS del mismo importe, comercio y día en 10 min son dos compras: avisan los dos;
 *  - el mismo correo otra vez con otro Message-ID (mismo remitente, asunto y cuerpo) sigue sin avisar;
 *  - el mismo Message-ID ni siquiera crea un segundo borrador (el «visto», como antes);
 *  - lo encolado antes del cambio (sin huella de contenido) sigue contando como gemelo, como antes;
 *  - el aviso de cada compra lleva su propio `apns-collapse-id`, para que la segunda no pise a la primera;
 *  - el texto del correo no se guarda: solo su huella SHA-256.
 *
 * Los correos son sintéticos.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";

const { processIncomingMail, contentHash } = await import("../../src/mail/email");
const { bankMailCollapseId, hasRecentTwinDraft } = await import("../../src/mail/notify");
const { getOrCreateAddress } = await import("../../src/mail/store");
const { makeMailD1 } = await import("../mail.fakeD1");

const SUB = "11111111-2222-3333-4444-555555555555";

function makeEnv() {
  const { db, sqlite } = makeMailD1();
  const kv = {
    async get() {
      return null;
    },
    async put() {},
    async delete() {},
    async list() {
      return { keys: [], list_complete: true, cacheStatus: null };
    },
  } as unknown as KVNamespace;
  const env = { DB: db, KV: kv, ENFORCE: "observe", OPENAI_API_KEY: "sk-test" } as unknown as Env;
  return { env, sqlite };
}

/** Un aviso del BCP: `hora` es lo que cambia entre dos compras reales (el banco la escribe en cada aviso). */
function aviso(messageId: string, hora: string): ArrayBuffer {
  return new TextEncoder().encode(
    [
      "From: BCP <notificaciones@notificacionesbcp.com.pe>",
      `Message-ID: <${messageId}@example.test>`,
      "Subject: Realizaste un consumo con tu Tarjeta de Crédito BCP",
      "Content-Type: text/plain; charset=utf-8",
      "",
      `Realizaste un consumo de S/ 12.50 con tu Tarjeta de Crédito BCP en TAMBO MIRAFLORES.\nFecha: 21 de diciembre de 2026 - ${hora}`,
    ].join("\r\n"),
  ).buffer as ArrayBuffer;
}

const reading = {
  ok: true as const,
  usage: null,
  reading: {
    isTransaction: true,
    kind: "expense" as const,
    amount: 12.5,
    currency: "PEN",
    merchant: "TAMBO MIRAFLORES",
    merchantName: null,
    date: "2026-12-21",
    bank: "BCP",
    accountLast4: "9523",
    accountKind: "credit_card" as const,
    subcategory: null,
    subcategoryConfidence: 0,
    account: null,
    accountConfidence: 0,
  },
};

const PAYLOAD = {
  kind: "expense" as const,
  amount: 12.5,
  currency: "PEN",
  merchant: "TAMBO MIRAFLORES",
  date: "2026-12-21",
  bank: "BCP",
  account_last4: "9523",
};

async function setup() {
  const { env, sqlite } = makeEnv();
  const row = await getOrCreateAddress(env, SUB);
  const to = `auto+${row.code}@yalainbox.com`;
  const notify = vi.fn(async () => 1);
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  const recibir = (raw: ArrayBuffer, at: number) =>
    processIncomingMail({ to, rawSize: raw.byteLength, raw: async () => raw, setReject: () => undefined }, env, {
      read: async () => reading,
      context: async () => null,
      notify,
      now: () => at,
    });
  const borradores = () => (sqlite.prepare("SELECT COUNT(*) AS n FROM mail_drafts").get() as { n: number }).n;
  return { env, sqlite, notify, recibir, borradores };
}

function sembrar(sqlite: ReturnType<typeof makeEnv>["sqlite"], id: string, at: number, payload: object) {
  sqlite.prepare("INSERT INTO mail_drafts (id, user_id, created_at, payload) VALUES (?, ?, ?, ?)").run(id, SUB, at, JSON.stringify(payload));
}

const T0 = Date.parse("2026-12-21T17:40:00Z");

afterEach(() => {
  vi.restoreAllMocks();
});

describe("dos compras reales iguales por correo en 10 min", () => {
  it("dos correos distintos del mismo importe y comercio avisan los dos", async () => {
    const { notify, recibir, borradores } = await setup();
    expect(await recibir(aviso("op-1", "12:40 PM"), T0)).toBe("draft");
    expect(await recibir(aviso("op-2", "12:44 PM"), T0 + 4 * 60_000)).toBe("draft");
    expect(borradores()).toBe(2);
    expect(notify).toHaveBeenCalledTimes(2);
  });

  it("el mismo correo otra vez con otro Message-ID sigue sin avisar", async () => {
    const { notify, recibir, borradores } = await setup();
    await recibir(aviso("op-1", "12:40 PM"), T0);
    await recibir(aviso("reenvio-1", "12:40 PM"), T0 + 60_000);
    // Los dos llegan a la Bandeja, que los une; el aviso sale una vez.
    expect(borradores()).toBe(2);
    expect(notify).toHaveBeenCalledTimes(1);
  });

  it("el mismo Message-ID no crea un segundo borrador ni avisa", async () => {
    const { notify, recibir, borradores } = await setup();
    await recibir(aviso("op-1", "12:40 PM"), T0);
    expect(await recibir(aviso("op-1", "12:40 PM"), T0 + 30_000)).toBe("duplicate");
    expect(borradores()).toBe(1);
    expect(notify).toHaveBeenCalledTimes(1);
  });

  it("compra, su repetido y otra compra con el suyo: avisan las dos compras y ningún repetido", async () => {
    const { notify, recibir, borradores } = await setup();
    await recibir(aviso("op-1", "12:40 PM"), T0);
    await recibir(aviso("reenvio-1", "12:40 PM"), T0 + 60_000);
    await recibir(aviso("op-2", "12:45 PM"), T0 + 5 * 60_000);
    await recibir(aviso("reenvio-2", "12:45 PM"), T0 + 6 * 60_000);
    expect(borradores()).toBe(4);
    expect(notify).toHaveBeenCalledTimes(2);
  });

  it("lo encolado antes del cambio, sin huella de contenido, sigue contando como gemelo", async () => {
    const { env, sqlite } = makeEnv();
    sembrar(sqlite, "viejo", T0, PAYLOAD);
    expect(await hasRecentTwinDraft(env, SUB, "nuevo", { ...PAYLOAD, content_hash: "f".repeat(64) }, T0 + 60_000)).toBe(true);
  });

  it("con huella en los dos: la misma es gemelo, otra no; sin huella en el nuevo, gemelo", async () => {
    const { env, sqlite } = makeEnv();
    sembrar(sqlite, "con-huella", T0, { ...PAYLOAD, content_hash: "a".repeat(64) });
    expect(await hasRecentTwinDraft(env, SUB, "nuevo", { ...PAYLOAD, content_hash: "a".repeat(64) }, T0 + 60_000)).toBe(true);
    expect(await hasRecentTwinDraft(env, SUB, "nuevo", { ...PAYLOAD, content_hash: "b".repeat(64) }, T0 + 60_000)).toBe(false);
    expect(await hasRecentTwinDraft(env, SUB, "nuevo", PAYLOAD, T0 + 60_000)).toBe(true);
  });

  it("cada compra lleva su apns-collapse-id; el mismo correo, el mismo", async () => {
    const sinHuella = await bankMailCollapseId(PAYLOAD);
    const a = await bankMailCollapseId({ ...PAYLOAD, content_hash: "a".repeat(64) });
    const b = await bankMailCollapseId({ ...PAYLOAD, content_hash: "b".repeat(64) });
    expect(a).not.toBe(b);
    expect(a).not.toBe(sinHuella);
    expect(await bankMailCollapseId({ ...PAYLOAD, content_hash: "a".repeat(64) })).toBe(a);
    expect(a).toMatch(/^bm-[0-9a-f]{32}$/);
  });

  it("el borrador guarda la huella del contenido, nunca el texto del correo", async () => {
    const { sqlite, recibir } = await setup();
    await recibir(aviso("op-1", "12:40 PM"), T0);
    const { payload } = sqlite.prepare("SELECT payload FROM mail_drafts").get() as { payload: string };
    const p = JSON.parse(payload) as { content_hash?: string };
    expect(p.content_hash).toMatch(/^[0-9a-f]{64}$/);
    expect(payload).not.toContain("Realizaste");
    expect(payload).not.toContain("12:40");
  });

  it("la huella del contenido no mira el Message-ID y cambia con el cuerpo", async () => {
    const base = { from: "notificaciones@notificacionesbcp.com.pe", subject: "Consumo", text: "S/ 12.50 TAMBO 12:40" };
    expect(await contentHash(base)).toBe(await contentHash({ ...base, messageId: "<otro@x>" } as typeof base));
    expect(await contentHash({ ...base, text: "S/ 12.50 TAMBO 12:44" })).not.toBe(await contentHash(base));
  });
});
