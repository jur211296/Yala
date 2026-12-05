/**
 * Robustez del correo del banco (29-nov-2026): un aviso nunca queda «visto» sin su borrador.
 *
 * Lo que pasaba: el «visto» se escribía al llegar el aviso y el borrador después de leerlo con la IA. Si D1 se saturaba
 * justo al guardar el borrador y agotaba sus reintentos, el aviso quedaba visto y sin borrador, y la reentrega de Email
 * Routing salía como «duplicate»: el movimiento se perdía. Ahora el borrador y su «visto» van en una sola transacción.
 *
 * La saturación se finge envolviendo el D1 de verdad (SQLite en memoria) y haciendo que el batch del borrador lance el
 * error con el que D1 dice «cola saturada»: el mismo que reconoce `esD1Saturada`, así que el reintento real de
 * `d1-reintento.ts` lo reintenta y se rinde como en producción.
 *
 * Los correos de aquí son SINTÉTICOS, con la forma de los avisos de bancos peruanos; no son avisos reales.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { processIncomingMail, type IncomingMail } from "../src/mail/email";
import type { MailContext, ReadOutcome } from "../src/mail/read";
import { CODE_ALPHABET } from "../src/mail/address";
import { getOrCreateAddress } from "../src/mail/store";
import { makeMailD1 } from "./mail.fakeD1";

const SUB = "11111111-2222-3333-4444-555555555555";
const SATURADA = "D1_ERROR: D1 DB is overloaded. Requests queued for too long.";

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

function incoming(to: string, raw: string): IncomingMail {
  const bytes = new TextEncoder().encode(raw);
  return {
    to,
    rawSize: bytes.byteLength,
    raw: async () => bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer,
    setReject() {},
  };
}

const lectura: ReadOutcome = {
  ok: true,
  usage: { inputTokens: 300, outputTokens: 60, cachedInputTokens: 0, reasoningTokens: 0 },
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
    subcategory: null,
    subcategoryConfidence: 0,
    account: null,
    accountConfidence: 0,
  },
};

const read = vi.fn(async (): Promise<ReadOutcome> => lectura);
const notify = vi.fn(async () => 1);
const deps = { read, context: async (): Promise<MailContext | null> => null, notify };

/**
 * El D1 de verdad, con un interruptor: mientras `saturaBatches > 0`, cada batch lanza «cola saturada» SIN ejecutarse (es
 * lo que significa ese error en D1) y descuenta uno. `antesDelBatch` corre justo antes del batch real: con él se mete un
 * segundo reparto del mismo aviso entre la lectura y el guardado.
 */
function setup() {
  const { db, sqlite } = makeMailD1();
  const control = { saturaBatches: 0, batches: 0, antesDelBatch: null as null | (() => Promise<void>) };
  const envuelta = {
    prepare: (sql: string) => db.prepare(sql),
    async batch(stmts: D1PreparedStatement[]) {
      control.batches += 1;
      if (control.saturaBatches > 0) {
        control.saturaBatches -= 1;
        throw new Error(SATURADA);
      }
      if (control.antesDelBatch) {
        const paso = control.antesDelBatch;
        control.antesDelBatch = null;
        await paso();
      }
      return db.batch(stmts);
    },
  } as unknown as D1Database;
  const env = { DB: envuelta, ENFORCE: "observe", OPENAI_API_KEY: "sk-test" } as unknown as Env;
  const contar = (tabla: "mail_drafts" | "mail_seen") =>
    (sqlite.prepare(`SELECT count(*) AS n FROM ${tabla}`).get() as { n: number }).n;
  return { env, sqlite, control, contar };
}

/**
 * La dirección de la prueba, FIJA (lote nocturno C, 5-dic-2026). `getOrCreateAddress` saca el código de
 * `crypto.getRandomValues`, así que cada corrida probaba otra dirección y un fallo no se podía repetir. Se fija el
 * generador solo mientras se crea la dirección (con 8 cifras seguidas, el caso del código de Gmail); el alfabeto y el
 * largo son los de producción.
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

async function direccion(env: Env): Promise<string> {
  return crearDireccionFija(env);
}

afterEach(() => vi.clearAllMocks());

describe("con D1 saturada al guardar, el aviso no se pierde", () => {
  it("la saturación que agota los reintentos no deja «visto» ni borrador, y la reentrega crea el borrador", async () => {
    const { env, control, contar } = setup();
    const to = await direccion(env);

    // Primera entrega: el batch del borrador se satura en los tres intentos del reintento de D1.
    control.saturaBatches = 3;
    await expect(processIncomingMail(incoming(to, aviso("saturado")), env, deps)).rejects.toThrow(/overloaded/);
    expect(control.batches).toBe(3);
    // Ni visto ni borrador: antes quedaba el «visto» solo.
    expect(contar("mail_seen")).toBe(0);
    expect(contar("mail_drafts")).toBe(0);
    expect(notify).not.toHaveBeenCalled();

    // Email Routing reentrega el mismo aviso: se lee otra vez y crea su borrador, no sale como duplicado.
    expect(await processIncomingMail(incoming(to, aviso("saturado")), env, deps)).toBe("draft");
    expect(read).toHaveBeenCalledTimes(2);
    expect(contar("mail_drafts")).toBe(1);
    expect(contar("mail_seen")).toBe(1);
    expect(notify).toHaveBeenCalledTimes(1);

    // Y a partir de ahí sí es duplicado: un tercer reparto no crea otro.
    expect(await processIncomingMail(incoming(to, aviso("saturado")), env, deps)).toBe("duplicate");
    expect(contar("mail_drafts")).toBe(1);
  });

  it("una saturación pasajera dentro de los reintentos guarda a la primera", async () => {
    const { env, control, contar } = setup();
    const to = await direccion(env);
    control.saturaBatches = 2;
    expect(await processIncomingMail(incoming(to, aviso("pasajera")), env, deps)).toBe("draft");
    expect(control.batches).toBe(3);
    expect(contar("mail_drafts")).toBe(1);
    expect(contar("mail_seen")).toBe(1);
  });
});

describe("el «visto» sigue frenando lo repetido", () => {
  it("dos repartos que se cruzan: el segundo que guarda no crea otro borrador ni otro aviso", async () => {
    const { env, control, contar } = setup();
    const to = await direccion(env);
    // El segundo reparto entra entero justo antes del batch del primero: los dos pasaron la comprobación de «visto».
    control.antesDelBatch = async () => {
      expect(await processIncomingMail(incoming(to, aviso("cruzado")), env, deps)).toBe("draft");
    };
    expect(await processIncomingMail(incoming(to, aviso("cruzado")), env, deps)).toBe("duplicate");
    expect(contar("mail_drafts")).toBe(1);
    expect(contar("mail_seen")).toBe(1);
    expect(notify).toHaveBeenCalledTimes(1);
  });

  it("lo que no es un movimiento deja su «visto»: el reenvío no se vuelve a leer", async () => {
    const { env, contar } = setup();
    const to = await direccion(env);
    const noEs = vi.fn(async (): Promise<ReadOutcome> => ({
      ...lectura,
      reading: { ...lectura.reading, isTransaction: false, amount: null, kind: null },
    } as ReadOutcome));
    const conNoEs = { ...deps, read: noEs };
    expect(await processIncomingMail(incoming(to, aviso("publicidad")), env, conNoEs)).toBe("not_transaction");
    expect(await processIncomingMail(incoming(to, aviso("publicidad")), env, conNoEs)).toBe("duplicate");
    expect(noEs).toHaveBeenCalledTimes(1);
    expect(contar("mail_drafts")).toBe(0);
  });

  it("un fallo del proveedor no deja «visto»: el reenvío se lee", async () => {
    const { env, contar } = setup();
    const to = await direccion(env);
    const fallo = vi.fn(async (): Promise<ReadOutcome> => ({ ok: false, providerFailed: true, status: 503 }));
    expect(await processIncomingMail(incoming(to, aviso("proveedor")), env, { ...deps, read: fallo })).toBe("provider_failed");
    expect(contar("mail_seen")).toBe(0);
    expect(await processIncomingMail(incoming(to, aviso("proveedor")), env, deps)).toBe("draft");
  });
});
