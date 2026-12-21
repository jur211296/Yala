/**
 * Dos pagos iguales por Apple Pay, cada uno con su correo del banco (YAL-652, caso borde H10 de la auditoría de Live
 * Activities). Lo que fija, por gravedad si se rompiera:
 *  - cada correo se une con UN pago y cada pago con UN correo, el más cercano en el tiempo (con fecha en el correo y sin ella);
 *  - con dos pagos y un solo registro, el segundo correo no se une al pago ya confirmado y su confirmación no cambia;
 *  - si el correo queda igual de cerca de dos pagos, no se une con ninguno: sigue su camino normal (tarjeta o aviso) y su
 *    borrador queda en la Bandeja; ningún pago se marca.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";

const SUB = "11111111-2222-3333-4444-555555555555";

const { parseApplePayPendiente, registrarPagoApplePay, confirmarPagoApplePay, APPLEPAY_EMPATE_LLEGADA_MS } = await import(
  "../../src/mail/applepay-pendiente"
);
const { processIncomingMail } = await import("../../src/mail/email");
const { getOrCreateAddress } = await import("../../src/mail/store");
const { makeMailD1 } = await import("../mail.fakeD1");

type Mov = import("../../src/mail/match").MovimientoCorreo;

const PAGADO = Date.parse("2026-12-12T13:05:00Z");
const BODY = {
  id: "applepay:cafe-1",
  amount: -9.5,
  currency: "PEN",
  merchant: "Starbucks Larco",
  last4: "9523",
  paid_at: PAGADO,
  utc_offset_min: -300,
};
const SEGUNDO = { ...BODY, id: "applepay:cafe-2", paid_at: PAGADO + 120_000 };

/** El correo del banco del café, con el día (como lo lee la IA) o sin él. */
function correo(receivedAt: number, date: string | null = "2026-12-12"): Mov {
  return { kind: "expense", amount: 9.5, currency: "PEN", merchant: "STARBUCKS LARCO", last4: "9523", date, receivedAt };
}

function makeEnv() {
  const { db, sqlite } = makeMailD1([], ["0009_applepay_pendiente.sql"]);
  const env = { DB: db, ENFORCE: "observe", OPENAI_API_KEY: "sk-test" } as unknown as Env;
  return { env, sqlite };
}

async function registrar(env: Env, body: typeof BODY, at: number) {
  expect(await registrarPagoApplePay(env, SUB, parseApplePayPendiente(body)!, at)).toBe("registered");
}

function confirmados(sqlite: ReturnType<typeof makeEnv>["sqlite"]) {
  return sqlite.prepare("SELECT id, confirmado_en FROM applepay_pendiente ORDER BY id").all() as {
    id: string;
    confirmado_en: number | null;
  }[];
}

afterEach(() => {
  vi.restoreAllMocks();
});

describe("dos pagos iguales con sus dos correos", () => {
  it.each([
    ["con el día en el correo", "2026-12-12"],
    ["sin fecha en el correo", null],
  ] as const)("cada correo se une con el suyo, uno a uno (%s)", async (_nombre, date) => {
    const { env, sqlite } = makeEnv();
    await registrar(env, BODY, PAGADO + 5_000);
    await registrar(env, SEGUNDO, SEGUNDO.paid_at + 5_000);
    const primero = await confirmarPagoApplePay(env, SUB, correo(PAGADO + 20_000, date), PAGADO + 20_000);
    const segundo = await confirmarPagoApplePay(env, SUB, correo(SEGUNDO.paid_at + 20_000, date), SEGUNDO.paid_at + 20_000);
    expect(primero).toBe(BODY.id);
    expect(segundo).toBe(SEGUNDO.id);
    expect(confirmados(sqlite)).toEqual([
      { id: BODY.id, confirmado_en: PAGADO + 20_000 },
      { id: SEGUNDO.id, confirmado_en: SEGUNDO.paid_at + 20_000 },
    ]);
  });

  it("aunque los correos lleguen en otro orden, ninguno se queda con el pago del otro", async () => {
    const { env } = makeEnv();
    await registrar(env, BODY, PAGADO + 5_000);
    await registrar(env, SEGUNDO, SEGUNDO.paid_at + 5_000);
    // El del segundo café llega primero y casi al instante; el del primero, tarde.
    expect(await confirmarPagoApplePay(env, SUB, correo(SEGUNDO.paid_at + 10_000), SEGUNDO.paid_at + 10_000)).toBe(SEGUNDO.id);
    expect(await confirmarPagoApplePay(env, SUB, correo(SEGUNDO.paid_at + 300_000), SEGUNDO.paid_at + 300_000)).toBe(BODY.id);
  });
});

describe("dos pagos y un solo registro", () => {
  it("el segundo correo no se une al pago ya confirmado", async () => {
    const { env, sqlite } = makeEnv();
    await registrar(env, BODY, PAGADO + 5_000); // El segundo pago no llegó a registrarse.
    expect(await confirmarPagoApplePay(env, SUB, correo(PAGADO + 20_000), PAGADO + 20_000)).toBe(BODY.id);
    expect(await confirmarPagoApplePay(env, SUB, correo(SEGUNDO.paid_at + 20_000), SEGUNDO.paid_at + 20_000)).toBeNull();
    expect(confirmados(sqlite)).toEqual([{ id: BODY.id, confirmado_en: PAGADO + 20_000 }]);
  });
});

describe("con duda, el correo no se une", () => {
  it("igual de cerca de dos pagos: ninguno se marca", async () => {
    const { env, sqlite } = makeEnv();
    vi.spyOn(console, "log").mockImplementation(() => undefined);
    await registrar(env, BODY, PAGADO + 5_000);
    await registrar(env, SEGUNDO, SEGUNDO.paid_at + 5_000);
    // Llega justo entre los dos pagos: a 60 s de cada uno.
    expect(await confirmarPagoApplePay(env, SUB, correo(PAGADO + 60_000), PAGADO + 60_000)).toBeNull();
    expect(confirmados(sqlite).every((p) => p.confirmado_en === null)).toBe(true);
  });

  it("el umbral: a un minuto de diferencia ya no es duda", async () => {
    const { env } = makeEnv();
    await registrar(env, BODY, PAGADO + 5_000);
    await registrar(env, SEGUNDO, SEGUNDO.paid_at + 5_000);
    // Distancias de llegada 30 s y 90 s: difieren exactamente en el umbral.
    expect(SEGUNDO.paid_at - PAGADO - 2 * 30_000).toBe(APPLEPAY_EMPATE_LLEGADA_MS);
    expect(await confirmarPagoApplePay(env, SUB, correo(PAGADO + 30_000), PAGADO + 30_000)).toBe(BODY.id);
  });

  it("el correo dudoso sigue su camino: borrador en la Bandeja y su tarjeta o su aviso", async () => {
    const { env, sqlite } = makeEnv();
    const logs: string[] = [];
    vi.spyOn(console, "log").mockImplementation((...args: unknown[]) => void logs.push(args.join(" ")));
    await registrar(env, BODY, PAGADO + 5_000);
    await registrar(env, SEGUNDO, SEGUNDO.paid_at + 5_000);
    const row = await getOrCreateAddress(env, SUB);
    const llega = PAGADO + 60_000;
    const raw = new TextEncoder().encode(
      [
        "From: BCP <notificaciones@notificacionesbcp.com.pe>",
        "To: yo@gmail.com",
        "Subject: Realizaste un consumo con tu Tarjeta de Crédito BCP",
        "Message-ID: <cafe-duda@example.test>",
        "MIME-Version: 1.0",
        "Content-Type: text/plain; charset=utf-8",
        "",
        "Realizaste un consumo de S/ 9.50 con tu Tarjeta de Crédito BCP en STARBUCKS LARCO.",
      ].join("\r\n"),
    ).buffer as ArrayBuffer;
    const tarjeta = vi.fn(async () => false);
    const notify = vi.fn(async () => 1);
    const completarApplePay = vi.fn();
    const resultado = await processIncomingMail(
      { to: `auto+${row.code}@yalainbox.com`, rawSize: raw.byteLength, raw: async () => raw, setReject: () => undefined },
      env,
      {
        read: async () => ({
          ok: true as const,
          usage: null,
          reading: {
            isTransaction: true,
            kind: "expense" as const,
            amount: 9.5,
            currency: "PEN",
            merchant: "STARBUCKS LARCO",
            merchantName: "Starbucks",
            date: "2026-12-12",
            bank: "BCP",
            accountLast4: "9523",
            accountKind: "credit_card" as const,
            subcategory: null,
            subcategoryConfidence: 0,
            account: null,
            accountConfidence: 0,
          },
        }),
        context: async () => null,
        tarjeta,
        notify,
        completarApplePay,
        now: () => llega,
      },
    );
    expect(resultado).toBe("draft");
    expect((sqlite.prepare("SELECT COUNT(*) AS n FROM mail_drafts").get() as { n: number }).n).toBe(1);
    expect(completarApplePay).not.toHaveBeenCalled();
    expect(tarjeta).toHaveBeenCalledTimes(1);
    expect(notify).toHaveBeenCalledTimes(1);
    expect(confirmados(sqlite).every((p) => p.confirmado_en === null)).toBe(true);
    // Sin el importe ni el comercio en el log: solo el motivo.
    expect(logs.some((l) => l.includes("motivo=empate"))).toBe(true);
    expect(logs.join("\n")).not.toMatch(/9\.5|starbucks/i);
  });
});
