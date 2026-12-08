/**
 * Correos lee recibos de comercios (Integraciones 2.4, parte 3): un recibo de Rappi o de Uber, en soles o en dólares,
 * sale como gasto con su monto, moneda y comercio; lo que no es un gasto hecho no deja nada en la Bandeja.
 *
 * Las muestras están ESCRITAS A MANO con la forma pública de esos recibos: ningún correo real de nadie.
 *
 * Dos capas:
 * - Siempre: el recibo pasa por el camino real (MIME → texto → petición al modelo → validación → cola de la Bandeja)
 *   con el proveedor simulado. Prueba que el total llega al modelo, que las instrucciones cubren recibos y que lo que el
 *   modelo contesta acaba en la Bandeja como gasto, o en nada.
 * - Opcional: con `MAIL_RECIBOS_EVAL_KEY` (una clave de OpenAI), las mismas muestras van al modelo de verdad. No corre
 *   en CI; es la medida que Dan puede correr antes de desplegar (ver «Para Dan» en el ticket).
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { processIncomingMail, type IncomingMail, type MailDeps } from "../src/mail/email";
import { parseMail, textForModel } from "../src/mail/mime";
import { isUsableReading, MAIL_READ_SYSTEM_PROMPT, readBankEmail } from "../src/mail/read";
import { getOrCreateAddress } from "../src/mail/store";
import { makeMailD1 } from "./mail.fakeD1";

const SUB = "11111111-2222-3333-4444-555555555555";
const TODAY = "2026-12-08";

function rawMail(opts: { from: string; subject: string; html?: string; text?: string; messageId: string }): string {
  const headers = [`From: ${opts.from}`, "To: yo@gmail.com", `Subject: ${opts.subject}`, `Message-ID: <${opts.messageId}>`, "MIME-Version: 1.0"];
  if (opts.html) return [...headers, "Content-Type: text/html; charset=utf-8", "", opts.html].join("\r\n");
  return [...headers, "Content-Type: text/plain; charset=utf-8", "", opts.text ?? ""].join("\r\n");
}

function incoming(to: string, raw: string): IncomingMail {
  const bytes = new TextEncoder().encode(raw);
  return {
    to,
    rawSize: bytes.byteLength,
    raw: async () => bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer,
    setReject() {},
  };
}

/** Lo que contestaría el modelo para cada muestra (solo los campos que importan; el resto, null). */
interface Expected {
  is_transaction: boolean;
  kind?: "expense" | "income";
  amount?: number;
  currency?: string;
  merchant?: string;
  merchant_name?: string;
  date?: string;
  account_last4?: string;
}

interface Sample {
  name: string;
  subject: string;
  raw: string;
  /** Lo que el texto que ve el modelo tiene que contener para poder leerlo bien. */
  mustSee: string[];
  expected: Expected;
}

function sample(s: Omit<Sample, "raw"> & { from: string; messageId: string; html?: string; text?: string }): Sample {
  return { name: s.name, subject: s.subject, mustSee: s.mustSee, expected: s.expected, raw: rawMail(s) };
}

// ── Recibos que SON gasto ───────────────────────────────────────────────────────────────────────────────────────

const RAPPI_SOLES = sample({
  name: "recibo de Rappi en soles",
  from: "Rappi <recibos@rappi.com>",
  subject: "Tu recibo de Rappi - Pedido PRUEBA-48213",
  messageId: "prueba-rappi-soles@example.test",
  html: [
    "<html><body><h1>¡Gracias por tu pedido!</h1>",
    "<p>Pedido PRUEBA-48213 · 06 dic 2026, 20:14</p>",
    "<p>Restaurante: Pardos Chicken - Miraflores</p>",
    "<table>",
    "<tr><td>1/4 Pollo a la brasa</td><td>S/ 32.90</td></tr>",
    "<tr><td>Chicha morada 1L</td><td>S/ 9.90</td></tr>",
    "<tr><td>Subtotal</td><td>S/ 42.80</td></tr>",
    "<tr><td>Costo de envío</td><td>S/ 4.90</td></tr>",
    "<tr><td>Tarifa de servicio</td><td>S/ 2.50</td></tr>",
    "<tr><td>Propina</td><td>S/ 3.00</td></tr>",
    "<tr><td>Descuento Rappi Pro</td><td>-S/ 4.90</td></tr>",
    "<tr><td><b>Total cobrado</b></td><td><b>S/ 48.30</b></td></tr>",
    "</table>",
    "<p>Método de pago: Visa •••• 4821</p>",
    "<p>Rappi Perú S.A.C.</p>",
    "</body></html>",
  ].join(""),
  mustSee: ["Total cobrado", "S/ 48.30", "Rappi", "4821"],
  expected: { is_transaction: true, kind: "expense", amount: 48.3, currency: "PEN", merchant: "Rappi", merchant_name: "Rappi", date: "2026-12-06", account_last4: "4821" },
});

const UBER_SOLES = sample({
  name: "recibo de un viaje de Uber en soles",
  from: "Uber Receipts <noreply@uber.com>",
  subject: "Tu viaje del viernes por la noche con Uber",
  messageId: "prueba-uber-soles@example.test",
  html: [
    "<html><body>",
    "<p>Total</p><p><b>PEN 18.40</b></p>",
    "<p>5 de diciembre de 2026</p>",
    "<p>Gracias por viajar, Prueba</p>",
    "<table>",
    "<tr><td>Tarifa del viaje</td><td>PEN 15.20</td></tr>",
    "<tr><td>Tarifa de reserva</td><td>PEN 1.20</td></tr>",
    "<tr><td>Propina</td><td>PEN 2.00</td></tr>",
    "</table>",
    "<p>Pagos: Mastercard ••••7710 · PEN 18.40</p>",
    "<p>UberX · 6.12 kilómetros · 21 min</p>",
    "</body></html>",
  ].join(""),
  mustSee: ["Total", "PEN 18.40", "Uber", "7710"],
  expected: { is_transaction: true, kind: "expense", amount: 18.4, currency: "PEN", merchant: "Uber", merchant_name: "Uber", date: "2026-12-05", account_last4: "7710" },
});

const UBER_DOLARES = sample({
  name: "recibo de un viaje de Uber en dólares",
  from: "Uber Receipts <noreply@uber.com>",
  subject: "Your Tuesday afternoon trip with Uber",
  messageId: "prueba-uber-usd@example.test",
  html: [
    "<html><body>",
    "<p>Total</p><p><b>$27.45</b></p>",
    "<p>December 1, 2026</p>",
    "<p>Thanks for riding, Prueba</p>",
    "<table>",
    "<tr><td>Trip fare</td><td>$21.95</td></tr>",
    "<tr><td>Booking fee</td><td>$2.50</td></tr>",
    "<tr><td>Tip</td><td>$3.00</td></tr>",
    "</table>",
    "<p>Payments: Visa ••••4821 · $27.45</p>",
    "<p>Charges are in USD.</p>",
    "</body></html>",
  ].join(""),
  mustSee: ["Total", "$27.45", "Uber", "USD"],
  expected: { is_transaction: true, kind: "expense", amount: 27.45, currency: "USD", merchant: "Uber", merchant_name: "Uber", date: "2026-12-01", account_last4: "4821" },
});

const RAPPI_DOLARES = sample({
  name: "recibo de Rappi en dólares",
  from: "Rappi <recibos@rappi.com>",
  subject: "Recibo de tu compra en Rappi",
  messageId: "prueba-rappi-usd@example.test",
  text: [
    "¡Gracias por tu pedido!",
    "Pedido PRUEBA-90117 - 03/12/2026",
    "Tienda: Apple Store en Rappi",
    "Cable USB-C 2m .......... US$ 19.00",
    "Envío .................... US$ 2.00",
    "Total pagado: US$ 21.00",
    "Pagaste con tu tarjeta de crédito terminada en 0093",
  ].join("\n"),
  mustSee: ["Total pagado: US$ 21.00", "Rappi", "0093"],
  expected: { is_transaction: true, kind: "expense", amount: 21, currency: "USD", merchant: "Rappi", merchant_name: "Rappi", date: "2026-12-03", account_last4: "0093" },
});

const GASTOS = [RAPPI_SOLES, UBER_SOLES, UBER_DOLARES, RAPPI_DOLARES];

// ── Correos que NO son gasto ────────────────────────────────────────────────────────────────────────────────────

const RAPPI_EN_CAMINO = sample({
  name: "aviso de entrega de Rappi sin cobro",
  from: "Rappi <pedidos@rappi.com>",
  subject: "Tu pedido está en camino",
  messageId: "prueba-rappi-camino@example.test",
  text: "Tu repartidor ya recogió tu pedido PRUEBA-48213 y llegará en 15 minutos. Sigue tu pedido en la app.",
  mustSee: ["en camino"],
  expected: { is_transaction: false },
});

const NO_GASTOS: Sample[] = [
  sample({
    name: "promoción de Rappi",
    from: "Rappi <promos@rappi.com>",
    subject: "¡50% de descuento en tu próximo pedido!",
    messageId: "prueba-rappi-promo@example.test",
    text: "Solo por hoy: 50% en restaurantes seleccionados, hasta S/ 25 de descuento. Usa el cupón PRUEBA50. Pide ya.",
    mustSee: ["descuento"],
    expected: { is_transaction: false },
  }),
  RAPPI_EN_CAMINO,
  sample({
    name: "resumen semanal de Uber",
    from: "Uber <uber@uber.com>",
    subject: "Tu resumen de la semana en Uber",
    messageId: "prueba-uber-resumen@example.test",
    text: "Esta semana hiciste 4 viajes y recorriste 31 km. Ahorraste PEN 12.00 con Uber One. Consulta tu actividad en la app.",
    mustSee: ["resumen"],
    expected: { is_transaction: false },
  }),
  sample({
    name: "correo de seguridad de Uber",
    from: "Uber <no-reply@uber.com>",
    subject: "Nuevo inicio de sesión en tu cuenta",
    messageId: "prueba-uber-seguridad@example.test",
    text: "Detectamos un inicio de sesión desde un iPhone en Lima. Si no fuiste tú, cambia tu contraseña. Tu código es 482913.",
    mustSee: ["inicio de sesión"],
    expected: { is_transaction: false },
  }),
];

// ── El proveedor simulado ───────────────────────────────────────────────────────────────────────────────────────

function modelAnswer(e: Expected): Record<string, unknown> {
  return {
    is_transaction: e.is_transaction,
    kind: e.kind ?? null,
    amount: e.amount ?? null,
    currency: e.currency ?? null,
    merchant: e.merchant ?? null,
    merchant_name: e.merchant_name ?? null,
    date: e.date ?? null,
    bank: null,
    account_last4: e.account_last4 ?? null,
    account_kind: null,
    subcategory: null,
    subcategory_confidence: 0,
    account: null,
    account_confidence: 0,
  };
}

/**
 * Un `read` con el adaptador de OpenAI de verdad y la red simulada: contesta lo esperado de la muestra y guarda lo que
 * se le mandó al modelo (instrucciones y texto del correo).
 */
function fakeRead(s: Sample, answer: Expected = s.expected) {
  const sent: { system: string; user: string }[] = [];
  const fetch = vi.fn(async (_url: string, init: RequestInit) => {
    const body = JSON.parse(String(init.body)) as { messages: { role: string; content: string }[] };
    sent.push({
      system: body.messages.find((m) => m.role === "system")?.content ?? "",
      user: body.messages.find((m) => m.role === "user")?.content ?? "",
    });
    const content = JSON.stringify(modelAnswer(answer));
    return new Response(JSON.stringify({ model: "gpt-6-luna", choices: [{ message: { content } }], usage: { prompt_tokens: 900, completion_tokens: 80 } }), { status: 200 });
  });
  const deps: MailDeps = {
    read: (text, _env, today, context) => readBankEmail(text, { keys: { openai: "sk" }, fetch }, today, context),
    context: async () => null,
    notify: async () => 0,
    usage: { record() {} },
  };
  return { deps, sent };
}

async function setup() {
  const { db, sqlite } = makeMailD1();
  const env = { DB: db, ENFORCE: "observe", OPENAI_API_KEY: "sk-test" } as unknown as Env;
  const row = await getOrCreateAddress(env, SUB);
  return { env, sqlite, to: `auto+${row.code}@yalainbox.com` };
}

afterEach(() => vi.restoreAllMocks());

// ── Pruebas ─────────────────────────────────────────────────────────────────────────────────────────────────────

describe("las instrucciones de lectura cubren recibos de comercios", () => {
  it("nombran los recibos y las apps, sin dejar de lado bancos y billeteras", () => {
    for (const word of ["recibos de comercios", "Rappi", "Uber", "BCP", "Yape", "TOTAL cobrado", "subtotal"]) {
      expect(MAIL_READ_SYSTEM_PROMPT).toContain(word);
    }
  });

  it("dicen qué no es un gasto hecho: promoción, resumen, aviso de entrega sin cobro, seguridad", () => {
    for (const word of ["promociones", "resúmenes", "tu pedido está en camino", "avisos de seguridad", "sin cobro"]) {
      expect(MAIL_READ_SYSTEM_PROMPT).toContain(word);
    }
  });
});

describe("el texto que ve el modelo trae lo necesario del recibo", () => {
  for (const s of [...GASTOS, ...NO_GASTOS]) {
    it(s.name, async () => {
      const text = textForModel(await parseMail(s.raw));
      for (const needle of s.mustSee) expect(text).toContain(needle);
    });
  }

  it("un recibo largo conserva el total aunque se recorte el texto", async () => {
    // Los recibos de Uber traen el total arriba y mucho pie de página: el recorte no debe comerse el total.
    const relleno = "<p>Términos y condiciones de prueba. </p>".repeat(400);
    const raw = UBER_SOLES.raw.replace("</body>", `${relleno}</body>`);
    const text = textForModel(await parseMail(raw));
    expect(text.length).toBeLessThanOrEqual(6000);
    expect(text).toContain("PEN 18.40");
  });
});

describe("un recibo de comercio llega a la Bandeja como gasto", () => {
  for (const s of GASTOS) {
    it(s.name, async () => {
      const { env, sqlite, to } = await setup();
      const { deps, sent } = fakeRead(s);
      expect(await processIncomingMail(incoming(to, s.raw), env, deps)).toBe("draft");
      expect(sent).toHaveLength(1);
      expect(sent[0].system).toContain("recibos de comercios");
      for (const needle of s.mustSee) expect(sent[0].user).toContain(needle);
      const rows = sqlite.prepare("SELECT payload FROM mail_drafts WHERE user_id = ?").all(SUB) as { payload: string }[];
      expect(rows).toHaveLength(1);
      const payload = JSON.parse(rows[0].payload) as Record<string, unknown>;
      expect(payload).toMatchObject({
        kind: "expense",
        amount: s.expected.amount,
        currency: s.expected.currency,
        merchant: s.expected.merchant,
        merchant_name: s.expected.merchant_name,
        date: s.expected.date,
        account_last4: s.expected.account_last4,
      });
      // El recibo no se guarda: ni el asunto ni los productos.
      expect(rows[0].payload).not.toContain(s.subject);
      expect(rows[0].payload).not.toMatch(/Pollo|Cable|Tarifa|Trip fare/);
    });
  }
});

describe("lo que no es un gasto hecho no deja nada", () => {
  for (const s of NO_GASTOS) {
    it(s.name, async () => {
      const { env, sqlite, to } = await setup();
      const { deps } = fakeRead(s);
      expect(await processIncomingMail(incoming(to, s.raw), env, deps)).toBe("not_transaction");
      expect(sqlite.prepare("SELECT count(*) AS n FROM mail_drafts").get()).toEqual({ n: 0 });
    });
  }

  it("un aviso que el modelo marca como movimiento pero sin monto tampoco llega", async () => {
    const { env, sqlite, to } = await setup();
    const { deps } = fakeRead(RAPPI_EN_CAMINO, { is_transaction: true, kind: "expense", merchant: "Rappi", merchant_name: "Rappi" });
    expect(await processIncomingMail(incoming(to, RAPPI_EN_CAMINO.raw), env, deps)).toBe("not_transaction");
    expect(sqlite.prepare("SELECT count(*) AS n FROM mail_drafts").get()).toEqual({ n: 0 });
  });
});

// ── Medida opcional con el modelo de verdad ─────────────────────────────────────────────────────────────────────

const EVAL_KEY = process.env.MAIL_RECIBOS_EVAL_KEY ?? "";

describe.skipIf(!EVAL_KEY)("con el modelo de verdad (MAIL_RECIBOS_EVAL_KEY)", () => {
  for (const s of GASTOS) {
    it(`${s.name}: gasto con monto, moneda y comercio`, { timeout: 60_000 }, async () => {
      const out = await readBankEmail(textForModel(await parseMail(s.raw)), { keys: { openai: EVAL_KEY } }, TODAY);
      expect(out.ok).toBe(true);
      if (!out.ok) return;
      expect(isUsableReading(out.reading)).toBe(true);
      expect(out.reading).toMatchObject({ kind: "expense", amount: s.expected.amount, currency: s.expected.currency, merchantName: s.expected.merchant_name });
    });
  }
  for (const s of NO_GASTOS) {
    it(`${s.name}: no es gasto`, { timeout: 60_000 }, async () => {
      const out = await readBankEmail(textForModel(await parseMail(s.raw)), { keys: { openai: EVAL_KEY } }, TODAY);
      expect(out.ok).toBe(true);
      if (!out.ok) return;
      expect(isUsableReading(out.reading)).toBe(false);
    });
  }
});
