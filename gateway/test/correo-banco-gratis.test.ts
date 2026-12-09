/**
 * Correo del banco gratis y sin cupo para todos (decisión de Jürgen, 2026-11-29). Lo que fija, por gravedad si se rompiera:
 *  - una cuenta SIN Pro recibe más de 5 correos y todos se leen y quedan en la cola, con categoría y cuenta propuestas;
 *  - los frenos que quedan siguen: dirección desconocida, tamaño, techo diario y duplicado;
 *  - un correo que se quedó sin leer por el cupo viejo se vuelve a leer UNA sola vez tras `0008_correo_banco_gratis.sql`
 *    (el segundo reenvío es duplicado), y uno que SÍ se leyó sigue siendo duplicado: reenviarlo no crea otro movimiento;
 *  - la migración no toca nada si la cuenta no cuadra (hubo lecturas con Pro mezcladas);
 *  - `/mail/address` sigue mandando los cuatro campos del cupo, con valores que no enseñan nada en las builds viejas.
 *
 * Los correos de aquí son SINTÉTICOS, con la forma de los avisos de bancos peruanos; no son avisos reales.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { messageHash, processIncomingMail, MAX_RAW_BYTES, type IncomingMail } from "../src/mail/email";
import { parseMail } from "../src/mail/mime";
import type { MailContext, ReadOutcome } from "../src/mail/read";
import { LEGACY_COMPAT_QUOTA } from "../src/mail/routes";
import { CODE_ALPHABET } from "../src/mail/address";
import { DAILY_CAP, getOrCreateAddress } from "../src/mail/store";
import { mailMigrationSql, makeMailD1 } from "./mail.fakeD1";

const SUB = "11111111-2222-3333-4444-555555555555";
const OLD_TRIAL_LIMIT = 5;

function envWith(db: D1Database): Env {
  return { DB: db, ENFORCE: "observe", OPENAI_API_KEY: "sk-test" } as unknown as Env;
}

function aviso(id: string): string {
  return [
    "From: BCP <notificaciones@notificacionesbcp.com.pe>",
    "To: yo@gmail.com",
    "Subject: Realizaste un consumo con tu Tarjeta de Débito BCP",
    `Message-ID: <${id}@example.test>`,
    "MIME-Version: 1.0",
    "Content-Type: text/plain; charset=utf-8",
    "",
    "Monto S/ 45.90 Empresa TAMBO SAN ISIDRO Tarjeta ****4321",
  ].join("\r\n");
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

async function hashOf(raw: string): Promise<string> {
  return messageHash(await parseMail(new TextEncoder().encode(raw).buffer as ArrayBuffer));
}

const CONTEXT: MailContext = {
  expenseSubcategories: ["Supermercado", "Restaurantes"],
  incomeSubcategories: ["Sueldo"],
  accounts: [{ name: "Débito BCP", kind: "bank account", currency: "PEN" }],
};

/** Lo que contesta la IA cuando tiene la lista: propone de ELLA. Sin lista, no propone. */
const read = vi.fn(async (_text: string, _env: Env, _today: string, context: MailContext | null): Promise<ReadOutcome> => ({
  ok: true,
  usage: { inputTokens: 300, outputTokens: 60, cachedInputTokens: 0, reasoningTokens: 20 },
  reading: {
    isTransaction: true,
    kind: "expense",
    amount: 45.9,
    currency: "PEN",
    merchant: "TAMBO SAN ISIDRO",
    merchantName: "Tambo",
    date: "2026-11-28",
    bank: "BCP",
    accountLast4: "4321",
    accountKind: "debit_card",
    subcategory: context ? "Supermercado" : null,
    subcategoryConfidence: context ? 0.9 : 0,
    account: context ? "Débito BCP" : null,
    accountConfidence: context ? 0.95 : 0,
  },
}));

const deps = { read, context: async () => CONTEXT, notify: async () => 0 };

/**
 * La dirección de la prueba, FIJA (lote nocturno C, 5-dic-2026). `getOrCreateAddress` saca el código de
 * `crypto.getRandomValues`, así que la prueba dependía del azar: si salía `zzzzzzzzzz`, la dirección «desconocida» de
 * estas pruebas pasaba a ser la suya. Se fija el generador solo mientras se crea la dirección; el alfabeto y el largo
 * son los de producción.
 */
const CODIGO_FIJO = "k23456789m";
async function crearDireccionFija(env: Env): Promise<string> {
  const espia = vi.spyOn(crypto, "getRandomValues").mockImplementation(((bytes: Uint8Array) => {
    for (let i = 0; i < bytes.length; i++) bytes[i] = CODE_ALPHABET.indexOf(CODIGO_FIJO[i % CODIGO_FIJO.length]);
    return bytes;
  }) as typeof crypto.getRandomValues);
  try {
    const row = await getOrCreateAddress(env, SUB);
    expect(row.code).toBe(CODIGO_FIJO);
    return `auto+${row.code}@yalainbox.com`;
  } finally {
    espia.mockRestore();
  }
}

async function setup() {
  const { db, sqlite } = makeMailD1();
  const env = envWith(db);
  return { env, sqlite, to: await crearDireccionFija(env) };
}

afterEach(() => vi.clearAllMocks());

describe("sin Pro, todo se lee", () => {
  it("más de 5 correos seguidos llegan a la cola, todos con categoría y cuenta propuestas", async () => {
    const { env, sqlite, to } = await setup();
    const total = OLD_TRIAL_LIMIT + 3;
    for (let i = 0; i < total; i++) {
      expect(await processIncomingMail(incoming(to, aviso(`gratis-${i}`)), env, deps)).toBe("draft");
    }
    expect(read).toHaveBeenCalledTimes(total);
    // La lista de la persona llegó a la lectura en TODAS, también pasadas las 5 del cupo viejo.
    for (const call of read.mock.calls) expect(call[3]).toEqual(CONTEXT);
    const payloads = (sqlite.prepare("SELECT payload FROM mail_drafts WHERE user_id = ?").all(SUB) as { payload: string }[]).map(
      (r) => JSON.parse(r.payload) as Record<string, unknown>,
    );
    expect(payloads).toHaveLength(total);
    for (const p of payloads) expect(p).toMatchObject({ suggested_subcategory: "Supermercado", suggested_account: "Débito BCP" });
    // Ni cupo gastado ni «sin leerse»: los contadores viejos no se mueven.
    expect(sqlite.prepare("SELECT trial_used, skipped_quota FROM mail_addresses").get()).toEqual({ trial_used: 0, skipped_quota: 0 });
  });

  it("una cuenta que ya había gastado el cupo viejo también se lee", async () => {
    const { env, sqlite, to } = await setup();
    sqlite.prepare("UPDATE mail_addresses SET trial_used = 5, skipped_quota = 10").run();
    expect(await processIncomingMail(incoming(to, aviso("tras-el-cupo")), env, deps)).toBe("draft");
    expect(sqlite.prepare("SELECT count(*) AS n FROM mail_drafts").get()).toEqual({ n: 1 });
  });
});

describe("los frenos que quedan", () => {
  it("dirección desconocida: se rechaza sin leer", async () => {
    const { env } = await setup();
    const msg = incoming("auto+zzzzzzzzzz@yalainbox.com", aviso("x"));
    expect(await processIncomingMail(msg, env, deps)).toBe("rejected_unknown");
    expect(read).not.toHaveBeenCalled();
  });

  it("tamaño: más de 256 KB se rechaza sin leer", async () => {
    const { env, to } = await setup();
    const msg = incoming(to, aviso("grande"));
    msg.rawSize = MAX_RAW_BYTES + 1;
    expect(await processIncomingMail(msg, env, deps)).toBe("rejected_size");
    expect(read).not.toHaveBeenCalled();
  });

  it("techo diario: el correo 51 del día no se lee", async () => {
    const { env, sqlite, to } = await setup();
    sqlite.prepare("UPDATE mail_addresses SET day_key = ?, day_count = ?").run(new Date().toISOString().slice(0, 10), DAILY_CAP);
    expect(await processIncomingMail(incoming(to, aviso("techo")), env, deps)).toBe("daily_cap");
    expect(read).not.toHaveBeenCalled();
  });

  it("duplicado: el mismo aviso dos veces crea un solo movimiento", async () => {
    const { env, sqlite, to } = await setup();
    expect(await processIncomingMail(incoming(to, aviso("dos-veces")), env, deps)).toBe("draft");
    expect(await processIncomingMail(incoming(to, aviso("dos-veces")), env, deps)).toBe("duplicate");
    expect(read).toHaveBeenCalledTimes(1);
    expect(sqlite.prepare("SELECT count(*) AS n FROM mail_drafts").get()).toEqual({ n: 1 });
  });
});

describe("recuperar lo que se quedó sin leer (0008_correo_banco_gratis.sql)", () => {
  /**
   * Siembra el estado que dejó el flujo viejo: `leidos` correos que gastaron cupo y `sinLeer` que llegaron con el cupo
   * agotado. Todos con su «visto», en el orden en que llegaron (el cupo se reserva en ese orden).
   */
  async function sembrarFlujoViejo(leidos: number, sinLeer: number) {
    const ctx = await setup();
    const base = 1_795_800_000_000;
    const ids: string[] = [];
    for (let i = 0; i < leidos + sinLeer; i++) {
      const id = `viejo-${i}`;
      ids.push(id);
      ctx.sqlite.prepare("INSERT INTO mail_seen (user_id, message_hash, seen_at) VALUES (?, ?, ?)").run(SUB, await hashOf(aviso(id)), base + i * 60_000);
    }
    ctx.sqlite.prepare("UPDATE mail_addresses SET trial_used = ?, skipped_quota = ?").run(leidos, sinLeer);
    return { ...ctx, leidos: ids.slice(0, leidos), sinLeer: ids.slice(leidos) };
  }

  it("suelta solo el «visto» de los que no se leyeron y pone a cero el contador", async () => {
    const { sqlite, leidos } = await sembrarFlujoViejo(5, 10);
    sqlite.exec(mailMigrationSql("0008_correo_banco_gratis.sql"));
    const quedan = (sqlite.prepare("SELECT message_hash FROM mail_seen ORDER BY seen_at").all() as { message_hash: string }[]).map((r) => r.message_hash);
    expect(quedan).toEqual(await Promise.all(leidos.map((id) => hashOf(aviso(id)))));
    expect(sqlite.prepare("SELECT trial_used, skipped_quota FROM mail_addresses").get()).toEqual({ trial_used: 5, skipped_quota: 0 });
  });

  it("un correo que se quedó sin leer se lee al reenviarlo, una sola vez", async () => {
    const { env, sqlite, to, sinLeer } = await sembrarFlujoViejo(5, 10);
    // Antes de la migración, su reenvío sale como duplicado: es el bug que deja atrapados los 10.
    expect(await processIncomingMail(incoming(to, aviso(sinLeer[0])), env, deps)).toBe("duplicate");
    sqlite.exec(mailMigrationSql("0008_correo_banco_gratis.sql"));
    for (const id of sinLeer) expect(await processIncomingMail(incoming(to, aviso(id)), env, deps)).toBe("draft");
    // El segundo reenvío ya es duplicado: no crea otro movimiento.
    for (const id of sinLeer) expect(await processIncomingMail(incoming(to, aviso(id)), env, deps)).toBe("duplicate");
    expect(sqlite.prepare("SELECT count(*) AS n FROM mail_drafts").get()).toEqual({ n: sinLeer.length });
  });

  it("un correo que SÍ se leyó sigue siendo duplicado: reenviarlo no crea otro movimiento", async () => {
    const { env, sqlite, to, leidos } = await sembrarFlujoViejo(5, 10);
    sqlite.exec(mailMigrationSql("0008_correo_banco_gratis.sql"));
    for (const id of leidos) expect(await processIncomingMail(incoming(to, aviso(id)), env, deps)).toBe("duplicate");
    expect(read).not.toHaveBeenCalled();
  });

  it("si la cuenta no cuadra (hubo lecturas con Pro), no suelta ningún «visto»", async () => {
    const { sqlite } = await sembrarFlujoViejo(5, 10);
    // Un visto de más: una lectura con Pro, que no gastó cupo ni sumó a «sin leerse».
    sqlite.prepare("INSERT INTO mail_seen (user_id, message_hash, seen_at) VALUES (?, 'con-pro', 1795900000000)").run(SUB);
    sqlite.exec(mailMigrationSql("0008_correo_banco_gratis.sql"));
    expect(sqlite.prepare("SELECT count(*) AS n FROM mail_seen").get()).toEqual({ n: 16 });
    expect(sqlite.prepare("SELECT skipped_quota FROM mail_addresses").get()).toEqual({ skipped_quota: 0 });
  });

  it("aplicarla dos veces no suelta más", async () => {
    const { sqlite } = await sembrarFlujoViejo(5, 10);
    sqlite.exec(mailMigrationSql("0008_correo_banco_gratis.sql"));
    sqlite.exec(mailMigrationSql("0008_correo_banco_gratis.sql"));
    expect(sqlite.prepare("SELECT count(*) AS n FROM mail_seen").get()).toEqual({ n: 5 });
  });
});

describe("/mail/address para las builds viejas", () => {
  async function appWith() {
    vi.resetModules();
    vi.doMock("../src/sync/userauth", async (importOriginal) => {
      const actual = await importOriginal<typeof import("../src/sync/userauth")>();
      return { ...actual, verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === "jwt-a" ? { sub: SUB, token } : null)) };
    });
    const { default: app } = await import("../src/index");
    const { db, sqlite } = makeMailD1();
    const env = envWith(db);
    const call = () => app.request("/mail/address", { method: "POST", headers: { authorization: "Bearer jwt-a" } }, env);
    return { call, sqlite };
  }

  it("manda el cupo fijo aunque la fila diga cupo agotado y correos sin leer, y sin Pro", async () => {
    const { call, sqlite } = await appWith();
    await call();
    sqlite.prepare("UPDATE mail_addresses SET trial_used = 5, skipped_quota = 10").run();
    const body = (await (await call()).json()) as Record<string, unknown>;
    expect(body).toMatchObject(LEGACY_COMPAT_QUOTA);
    // Lo que las builds viejas necesitan para no pintar nada del cupo: Pro (primera rama de su texto, sin botón).
    expect(body.pro).toBe(true);
    expect(body.skipped_quota).toBe(0);
    expect(Number(body.trial_used)).toBeLessThan(Number(body.trial_limit));
  });
});
