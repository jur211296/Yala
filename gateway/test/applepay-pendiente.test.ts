/**
 * Apple Pay y banco sin doble aviso (2.4, 12-dic). Lo que fija, por gravedad si se rompiera:
 *  - el correo del banco del MISMO pago que el teléfono registró por Apple Pay deja su borrador en la cola y NO avisa;
 *  - uno que no casa (otro importe, otro comercio, fuera de ventana, de ingreso) avisa exactamente como hoy;
 *  - con la migración 0009 sin aplicar o D1 caída, el aviso sale como hoy;
 *  - uno a uno: un pago calla UN correo;
 *  - la ruta exige sesión (desde YAL-644 sin attest; su guard real, en test/liveactivity-inicio-applepay-solo-sesion/), valida, es idempotente y caduca a las 6 h; guarda tal cual lo de la pieza 2b;
 *  - el borrado de cuenta se lleva los pagos; ni el importe ni el comercio se loguean;
 *  - la tabla de casos compartida con la prueba de Swift (`casos-emparejador.json`) da lo mismo aquí que allí.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { Hono } from "hono";
import type { Env } from "../src/env";

const SUB = "11111111-2222-3333-4444-555555555555";
const OTRO = "99999999-2222-3333-4444-555555555555";
const guard = { response: null as Response | null, sub: SUB };

vi.mock("../src/groups/routes", () => ({
  requireUserAndAttest: async () => guard.response ?? { sub: guard.sub, userJWT: "jwt-test" },
}));
// La ruta va solo con la sesión (YAL-644); su guard real se prueba en test/liveactivity-inicio-applepay-solo-sesion/.
vi.mock("../src/sync/account", async (orig) => ({
  ...(await orig<typeof import("../src/sync/account")>()),
  requireUser: async () => guard.response ?? { sub: guard.sub, userJWT: "jwt-test" },
}));

const { motivoNoCasa, esMismoPago, merchantTokens, localDay } = await import("../src/mail/match");
const { handleApplePayPendiente, parseApplePayPendiente, registrarPagoApplePay, confirmarPagoApplePay, APPLEPAY_PENDIENTE_TTL_MS } =
  await import("../src/mail/applepay-pendiente");
const { processIncomingMail } = await import("../src/mail/email");
const { deleteMailData, getOrCreateAddress } = await import("../src/mail/store");
const { makeMailD1 } = await import("./mail.fakeD1");

type Pago = import("../src/mail/match").PagoApplePay;
type Mov = import("../src/mail/match").MovimientoCorreo;

function makeEnv(conMigracion = true) {
  const { db, sqlite } = makeMailD1([], conMigracion ? ["0009_applepay_pendiente.sql"] : []);
  const env = { DB: db, ENFORCE: "observe", OPENAI_API_KEY: "sk-test" } as unknown as Env;
  return { env, sqlite };
}

function app() {
  const a = new Hono<{ Bindings: Env }>();
  a.post("/mail/applepay-pendiente", handleApplePayPendiente);
  return a;
}

async function post(env: Env, body: unknown) {
  return app().request("/mail/applepay-pendiente", { method: "POST", body: JSON.stringify(body) }, env);
}

const PAGADO = Date.parse("2026-12-12T13:05:00Z");
const BODY = {
  id: "applepay:5b1e7a6c-0000-4000-8000-000000000001",
  amount: -954,
  currency: "PEN",
  merchant: "El Pv Miraflores",
  last4: null,
  paid_at: PAGADO,
  utc_offset_min: -300,
};

beforeEach(() => {
  guard.response = null;
  guard.sub = SUB;
});
afterEach(() => {
  vi.restoreAllMocks();
});

// --- La tabla compartida con Swift ---------------------------------------------------------------------------------

interface Caso {
  nombre: string;
  pago: Partial<Record<string, unknown>>;
  correo: Partial<Record<string, unknown>>;
  casa: boolean;
  motivo: string | null;
}
const tabla = JSON.parse(
  readFileSync(
    fileURLToPath(new URL("../../YalaTests/BankEmail/ApplePayPendienteServidor/casos-emparejador.json", import.meta.url)),
    "utf8",
  ),
) as { base: { pago: Record<string, unknown>; correo: Record<string, unknown> }; casos: Caso[] };

function pagoDe(c: Caso): Pago {
  const p = { ...tabla.base.pago, ...c.pago } as Record<string, unknown>;
  return {
    amount: p.amount as number,
    currency: (p.currency as string | null) ?? null,
    merchant: (p.merchant as string | null) ?? null,
    last4: (p.last4 as string | null) ?? null,
    paidAt: Date.parse(p.paidAt as string),
    utcOffsetMin: p.utcOffsetMin as number,
  };
}
function correoDe(c: Caso): Mov {
  const m = { ...tabla.base.correo, ...c.correo } as Record<string, unknown>;
  return {
    kind: (m.kind as Mov["kind"]) ?? null,
    amount: m.amount as number,
    currency: (m.currency as string | null) ?? null,
    merchant: (m.merchant as string | null) ?? null,
    last4: (m.last4 as string | null) ?? null,
    date: (m.date as string | null) ?? null,
    receivedAt: Date.parse(m.receivedAt as string),
  };
}

describe("la tabla de casos compartida con la app", () => {
  it("tiene casos de las seis reglas", () => {
    const motivos = new Set(tabla.casos.map((c) => c.motivo));
    for (const m of ["tipo", "importe", "moneda", "tiempo", "comercio", "tarjeta", null]) expect(motivos.has(m)).toBe(true);
    expect(tabla.casos.length).toBeGreaterThanOrEqual(20);
  });

  it.each(tabla.casos.map((c) => [c.nombre, c] as const))("%s", (_nombre, c) => {
    expect(motivoNoCasa(pagoDe(c), correoDe(c))).toBe(c.motivo);
    expect(esMismoPago(pagoDe(c), correoDe(c))).toBe(c.casa);
  });
});

describe("el emparejador", () => {
  it("cuenta el día del pago en el calendario del teléfono", () => {
    expect(localDay(Date.parse("2026-12-12T04:30:00Z"), -300)).toBe("2026-12-11");
    expect(localDay(Date.parse("2026-12-12T04:30:00Z"), 0)).toBe("2026-12-12");
  });

  it("quita el ruido, los acentos y lo que son solo cifras", () => {
    expect(merchantTokens("COMPRA POS Panadería 123 SAC")).toEqual(["panaderia"]);
  });
});

// --- La ruta -------------------------------------------------------------------------------------------------------

describe("POST /mail/applepay-pendiente", () => {
  it("sin sesión o sin attest responde lo que diga la guard y no guarda nada", async () => {
    const { env, sqlite } = makeEnv();
    guard.response = new Response(JSON.stringify({ error: { type: "yala_attest_required" } }), { status: 401 });
    const res = await post(env, BODY);
    expect(res.status).toBe(401);
    expect((sqlite.prepare("SELECT COUNT(*) AS n FROM applepay_pendiente").get() as { n: number }).n).toBe(0);
  });

  it("guarda el pago con el usuario del JWT, nunca del cuerpo", async () => {
    const { env, sqlite } = makeEnv();
    const res = await post(env, { ...BODY, paid_at: Date.now(), user_id: OTRO });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ registered: true, expired: false });
    const rows = sqlite.prepare("SELECT user_id, amount, currency, merchant, last4 FROM applepay_pendiente").all();
    expect(rows).toEqual([{ user_id: SUB, amount: -954, currency: "PEN", merchant: "El Pv Miraflores", last4: null }]);
  });

  it.each([
    ["sin id", { ...BODY, id: undefined }],
    ["id con caracteres raros", { ...BODY, id: "a b" }],
    ["importe cero", { ...BODY, amount: 0 }],
    ["importe que no es número", { ...BODY, amount: "954" }],
    ["moneda que no es ISO", { ...BODY, currency: "S/" }],
    ["sin hora", { ...BODY, paid_at: undefined }],
    ["huso imposible", { ...BODY, utc_offset_min: 2000 }],
    ["token de actividad que no es hex", { ...BODY, activity_push_token: "zz" }],
  ])("rechaza un cuerpo inválido: %s", async (_n, body) => {
    const { env } = makeEnv();
    expect((await post(env, body)).status).toBe(400);
  });

  it("recorta el comercio a 40, normaliza los últimos 4 y deja la moneda ambigua en null", () => {
    const parsed = parseApplePayPendiente({ ...BODY, merchant: `  ${"X".repeat(60)}  `, last4: "•••• 9523", currency: null });
    expect(parsed?.merchant).toHaveLength(40);
    expect(parsed?.last4).toBe("9523");
    expect(parsed?.currency).toBeNull();
  });

  it("es idempotente por id: repetirlo no duplica ni revive", async () => {
    const { env, sqlite } = makeEnv();
    const now = Date.now();
    await post(env, { ...BODY, paid_at: now });
    await post(env, { ...BODY, paid_at: now, amount: -1 });
    const rows = sqlite.prepare("SELECT amount FROM applepay_pendiente").all() as { amount: number }[];
    expect(rows).toEqual([{ amount: -954 }]);
  });

  it("guarda tal cual lo de la pieza 2b, y un registro posterior lo completa", async () => {
    const { env, sqlite } = makeEnv();
    const now = Date.now();
    await post(env, { ...BODY, paid_at: now, estado_vencido: { titulo: "Pago guardado" }, vence_en: now + 1000 });
    await post(env, { ...BODY, paid_at: now, activity_push_token: "ABCDEF0123456789", estado_confirmado: { banco: "BCP" } });
    const row = sqlite
      .prepare("SELECT activity_push_token, estado_confirmado, estado_vencido, vence_en, confirmado_en, cerrado_en FROM applepay_pendiente")
      .get();
    expect(row).toEqual({
      activity_push_token: "abcdef0123456789",
      estado_confirmado: '{"banco":"BCP"}',
      estado_vencido: '{"titulo":"Pago guardado"}',
      vence_en: now + 1000,
      confirmado_en: null,
      cerrado_en: null,
    });
  });

  it("un pago de hace más de 6 h no se guarda, y lo caducado se limpia", async () => {
    const { env, sqlite } = makeEnv();
    const now = Date.now();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente({ ...BODY, id: "applepay:viejo", paid_at: now - 6.5 * 3600_000 })!, now - 2 * 3600_000);
    const res = await post(env, { ...BODY, paid_at: now - 7 * 3600_000 });
    expect(await res.json()).toEqual({ registered: false, expired: true });
    // El de hace 6,5 h se guardó hace 2 h (aún vivo) y caducó a las 6 h de pagarse: el registro de ahora lo limpió.
    expect((sqlite.prepare("SELECT COUNT(*) AS n FROM applepay_pendiente").get() as { n: number }).n).toBe(0);
  });

  it("un reloj adelantado no alarga la vida del pago", async () => {
    const { env, sqlite } = makeEnv();
    const now = Date.now();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente({ ...BODY, paid_at: now + 24 * 3600_000 })!, now);
    const row = sqlite.prepare("SELECT expires_at FROM applepay_pendiente").get() as { expires_at: number };
    expect(row.expires_at).toBeLessThanOrEqual(now + 5 * 60_000 + APPLEPAY_PENDIENTE_TTL_MS);
  });

  it("con la migración sin aplicar responde un error de servidor (la app lo trata como pasajero)", async () => {
    const { env } = makeEnv(false);
    vi.spyOn(console, "log").mockImplementation(() => undefined);
    const res = await post(env, { ...BODY, paid_at: Date.now() });
    expect(res.status).toBeGreaterThanOrEqual(500);
  });
});

// --- El correo del banco -------------------------------------------------------------------------------------------

function rawMail(id: string): ArrayBuffer {
  const text = [
    "From: BCP <notificaciones@notificacionesbcp.com.pe>",
    "To: yo@gmail.com",
    "Subject: Realizaste un consumo con tu Tarjeta de Crédito BCP",
    `Message-ID: <${id}@example.test>`,
    "MIME-Version: 1.0",
    "Content-Type: text/plain; charset=utf-8",
    "",
    "Realizaste un consumo de S/ 954.00 con tu Tarjeta de Crédito BCP en EL PV MIRAFLORES.",
  ].join("\r\n");
  return new TextEncoder().encode(text).buffer as ArrayBuffer;
}

const lectura = (over: Record<string, unknown> = {}) => ({
  ok: true as const,
  usage: null,
  reading: {
    isTransaction: true,
    kind: "expense" as const,
    amount: 954,
    currency: "PEN",
    merchant: "EL PV MIRAFLORES",
    merchantName: "El PV",
    date: "2026-12-12",
    bank: "BCP",
    accountLast4: "9523",
    accountKind: "credit_card" as const,
    subcategory: null,
    subcategoryConfidence: 0,
    account: null,
    accountConfidence: 0,
    ...over,
  },
});

async function setup(conMigracion = true) {
  const made = makeEnv(conMigracion);
  const row = await getOrCreateAddress(made.env, SUB);
  const to = `auto+${row.code}@yalainbox.com`;
  const notify = vi.fn(async () => 1);
  const recibir = (id: string, at: number, over: Record<string, unknown> = {}) => {
    const raw = rawMail(id);
    return processIncomingMail({ to, rawSize: raw.byteLength, raw: async () => raw, setReject: () => undefined }, made.env, {
      read: async () => lectura(over),
      context: async () => null,
      notify,
      now: () => at,
    });
  };
  const borradores = () => (made.sqlite.prepare("SELECT COUNT(*) AS n FROM mail_drafts").get() as { n: number }).n;
  return { ...made, notify, recibir, borradores };
}

describe("el correo del mismo pago no avisa", () => {
  it("el caso de Jürgen: deja el borrador en la cola, no avisa y marca el pago confirmado", async () => {
    const { env, sqlite, notify, recibir, borradores } = await setup();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    expect(await recibir("bcp-1", PAGADO + 60_000)).toBe("draft");
    expect(borradores()).toBe(1);
    expect(notify).not.toHaveBeenCalled();
    const row = sqlite.prepare("SELECT confirmado_en FROM applepay_pendiente").get() as { confirmado_en: number };
    expect(row.confirmado_en).toBe(PAGADO + 60_000);
  });

  it.each([
    ["otro importe", { amount: 95.4 }],
    ["otro comercio", { merchant: "TAMBO SAN ISIDRO" }],
    ["de ingreso", { kind: "income" }],
    ["dos días después", { date: "2026-12-14" }],
    ["otra moneda", { currency: "USD" }],
  ])("un correo que no casa (%s) avisa como hoy", async (_n, over) => {
    const { env, notify, recibir, borradores } = await setup();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    expect(await recibir("bcp-x", PAGADO + 60_000, over)).toBe("draft");
    expect(borradores()).toBe(1);
    expect(notify).toHaveBeenCalledTimes(1);
  });

  it("pasadas las 6 h el pago ya no calla nada", async () => {
    const { env, notify, recibir } = await setup();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    await recibir("bcp-tarde", PAGADO + 6 * 3600_000 + 1);
    expect(notify).toHaveBeenCalledTimes(1);
  });

  it("el pago de otra cuenta no calla el correo de esta", async () => {
    const { env, notify, recibir } = await setup();
    await registrarPagoApplePay(env, OTRO, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    await recibir("bcp-1", PAGADO + 60_000);
    expect(notify).toHaveBeenCalledTimes(1);
  });

  it("sin la migración aplicada, avisa como hoy", async () => {
    const { notify, recibir, borradores } = await setup(false);
    vi.spyOn(console, "log").mockImplementation(() => undefined);
    expect(await recibir("bcp-1", PAGADO + 60_000)).toBe("draft");
    expect(borradores()).toBe(1);
    expect(notify).toHaveBeenCalledTimes(1);
  });

  it("si la búsqueda falla (D1 caída), avisa como hoy", async () => {
    const { env, notify, recibir } = await setup();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    const prepare = env.DB.prepare.bind(env.DB);
    vi.spyOn(console, "log").mockImplementation(() => undefined);
    vi.spyOn(env.DB, "prepare").mockImplementation((sql: string) => {
      if (sql.includes("applepay_pendiente")) throw new Error("D1_ERROR: internal");
      return prepare(sql);
    });
    await recibir("bcp-1", PAGADO + 60_000);
    expect(notify).toHaveBeenCalledTimes(1);
  });

  it("uno a uno: un pago calla un solo correo", async () => {
    const { env } = await setup();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    const mov = correoDe({ nombre: "", pago: {}, correo: {}, casa: true, motivo: null });
    expect(await confirmarPagoApplePay(env, SUB, mov, PAGADO + 60_000)).toBe(BODY.id);
    expect(await confirmarPagoApplePay(env, SUB, mov, PAGADO + 90_000)).toBeNull();
  });

  it("dos cafés iguales por Apple Pay y dos correos: cada pago calla el suyo", async () => {
    const { env } = await setup();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente({ ...BODY, id: "applepay:segundo", paid_at: PAGADO + 120_000 })!, PAGADO + 125_000);
    const mov = correoDe({ nombre: "", pago: {}, correo: {}, casa: true, motivo: null });
    const first = await confirmarPagoApplePay(env, SUB, { ...mov, date: null, receivedAt: PAGADO + 30_000 }, PAGADO + 30_000);
    const second = await confirmarPagoApplePay(env, SUB, { ...mov, date: null, receivedAt: PAGADO + 180_000 }, PAGADO + 180_000);
    expect(new Set([first, second])).toEqual(new Set([BODY.id, "applepay:segundo"]));
    // El primero, el más cercano en el tiempo.
    expect(first).toBe(BODY.id);
  });

  it("dos correos del banco del mismo pago: el pago calla el primero y el segundo es gemelo; ninguno avisa", async () => {
    const { env, sqlite, notify, recibir, borradores } = await setup();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    await recibir("bcp-1", PAGADO + 60_000);
    await recibir("bcp-2", PAGADO + 90_000);
    expect(borradores()).toBe(2);
    expect(notify).not.toHaveBeenCalled();
    expect((sqlite.prepare("SELECT COUNT(*) AS n FROM applepay_pendiente WHERE confirmado_en IS NOT NULL").get() as { n: number }).n).toBe(1);
  });

  it("ni el importe ni el comercio llegan a los logs", async () => {
    const logs: string[] = [];
    vi.spyOn(console, "log").mockImplementation((...a: unknown[]) => void logs.push(a.join(" ")));
    const { env, recibir } = await setup();
    // El POST va con la hora real del reloj y otro id: con el mismo id, su paid_at pisaba al de PAGADO y el correo del
    // 12-dic dejaba de casar en cuanto el reloj pasaba de ese día.
    await post(env, { ...BODY, id: "applepay:5b1e7a6c-0000-4000-8000-000000000002", paid_at: Date.now() });
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(BODY)!, PAGADO + 5_000);
    await recibir("bcp-1", PAGADO + 60_000);
    await recibir("bcp-2", PAGADO + 60_000, { amount: 12.5, merchant: "TAMBO" });
    const all = logs.join("\n");
    expect(all).toContain("aviso=callado motivo=applepay");
    for (const dato of ["954", "Miraflores", "MIRAFLORES", "TAMBO", "12.5"]) expect(all).not.toContain(dato);
  });
});

describe("el borrado de cuenta", () => {
  it("se lleva los pagos de Apple Pay de la cuenta y deja los de otras", async () => {
    const { env, sqlite } = makeEnv();
    const now = Date.now();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente({ ...BODY, paid_at: now })!, now);
    await registrarPagoApplePay(env, OTRO, parseApplePayPendiente({ ...BODY, paid_at: now })!, now);
    await deleteMailData(env, SUB);
    expect(sqlite.prepare("SELECT user_id FROM applepay_pendiente").all()).toEqual([{ user_id: OTRO }]);
  });

  it("con la migración sin aplicar, el borrado de cuenta sigue funcionando", async () => {
    const { env, sqlite } = makeEnv(false);
    vi.spyOn(console, "log").mockImplementation(() => undefined);
    await getOrCreateAddress(env, SUB);
    await expect(deleteMailData(env, SUB)).resolves.toBeUndefined();
    expect((sqlite.prepare("SELECT COUNT(*) AS n FROM mail_addresses").get() as { n: number }).n).toBe(0);
  });
});
