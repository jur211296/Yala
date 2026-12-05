/**
 * El attest, el conector y Comercios en común con D1 saturada (lote nocturno C, 5-dic-2026; ticket
 * `2026-12-04-gateway-d1-sin-reintento-en-attest-y-conector`). D1 de prueba (SQLite) con el error de producción del
 * 25-nov inyectado: un fallo inyectado NO ejecuta la sentencia.
 *
 * Lo que fija:
 *  - **Un instante de saturación ya no llega a la app**: cada sentencia de `db.ts` (entre ellas `getAttestKey`, la de
 *    cada `/v1/attest/assert`), del conector y de Comercios en común se repite y responde.
 *  - **Con tope**: saturada siempre ⇒ 3 intentos y sube el error de saturación (que `app.onError` vuelve 503).
 *  - **Un error de SQL sube a la primera**, sin reintento.
 *  - **El conector deja UN borrador, cuenta el cupo UNA vez y reserva la referencia UNA vez** aunque cada una de sus
 *    sentencias se sature una vez: se reintenta la sentencia, no la secuencia.
 *  - **Lo que ya reintenta su llamador no se envuelve dos veces** (`bindAccountEntitlement`): 3 × 3 intentos no.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import app from "../../src/index";
import type { Env } from "../../src/env";
import { issueSessionToken } from "../../src/attest/session";
import { clock } from "../../src/comercios-comun/routes";
import { deleteConnectorData, enqueueConnectorDraft, listQueuedForConnector } from "../../src/connector/store";
import {
  bindAccountEntitlement,
  deleteAccountEntitlement,
  getAccountEntitlementConReintento,
  getAttestKey,
  insertAttestKey,
  updateAccountEntitlementByOriginalTxn,
  updateCounter,
  updateEntitlement,
  updateEntitlementByOriginalTxn,
} from "../../src/db";
import { makeMailD1 } from "../mail.fakeD1";
import { envolverSaturable, errorSaturada } from "./fakeD1Saturable";

const SUB = "11111111-2222-3333-4444-555555555555";
const KEY = "key-de-prueba";
const TXN = "2000000111";
const FUTURE = Date.now() + 30 * 24 * 3600 * 1000;
const DAY = 86_400_000;
const NOW = Date.UTC(2026, 10, 22, 15, 0, 0);

function migration(name: string): string {
  return readFileSync(fileURLToPath(new URL(`../../migrations/${name}`, import.meta.url)), "utf8");
}

function fakeKV(): KVNamespace {
  const store = new Map<string, string>();
  return {
    async get(key: string, type?: string) {
      const v = store.get(key);
      if (v === undefined) return null;
      return type === "json" ? JSON.parse(v) : v;
    },
    async put(key: string, value: string) {
      store.set(key, value);
    },
  } as unknown as KVNamespace;
}

function setup() {
  const { db, sqlite } = makeMailD1([
    migration("0001_init.sql"),
    migration("0004_connector_quota.sql"),
    migration("0005_comercios_comun.sql"),
    migration("0007_connector_refs.sql"),
  ]);
  const d1 = envolverSaturable(db);
  const env = { DB: d1.db, KV: fakeKV(), ENFORCE: "observe", ENVIRONMENT: "staging", JWT_SIGNING_SECRET: "s" } as unknown as Env;
  const contar = (tabla: string) => (sqlite.prepare(`SELECT COUNT(*) AS n FROM ${tabla}`).get() as { n: number }).n;
  /** Cada sentencia distinta falla UNA vez (su primer intento) y después pasa. */
  const saturarCadaSentenciaUnaVez = () => {
    const vistas = new Set<string>();
    d1.inyectar((_op, sql) => {
      if (vistas.has(sql)) return null;
      vistas.add(sql);
      return errorSaturada();
    });
  };
  const intentos = () => d1.llamadas.length;
  const fallidos = () => d1.llamadas.filter((l) => l.fallo).length;
  return { env, sqlite, d1, contar, saturarCadaSentenciaUnaVez, intentos, fallidos };
}

type Sqlite = ReturnType<typeof setup>["sqlite"];

function sembrarKey(sqlite: Sqlite, createdAt = Date.now()) {
  sqlite
    .prepare(
      "INSERT INTO attest_keys (key_id, public_key, counter, attest_env, original_transaction_id, created_at, updated_at) VALUES (?, x'00', 1, 'production', ?, ?, ?)",
    )
    .run(KEY, TXN, createdAt, createdAt);
}

function sembrarEntitlement(sqlite: Sqlite, expiresAt = FUTURE) {
  sqlite
    .prepare(
      "INSERT INTO account_entitlements (user_id, entitlement_product, entitlement_expires_at, original_transaction_id, bound_via, created_at, updated_at) VALUES (?, 'pro', ?, ?, 'jwt', 1, 1)",
    )
    .run(SUB, expiresAt, TXN);
}

describe("db.ts: cada sentencia aguanta un instante de saturación", () => {
  it("getAttestKey (la de cada /v1/attest/assert) responde tras saturarse una vez", async () => {
    const t = setup();
    sembrarKey(t.sqlite);
    t.saturarCadaSentenciaUnaVez();
    expect(await getAttestKey(t.env, KEY)).toMatchObject({ key_id: KEY, counter: 1 });
    expect([t.intentos(), t.fallidos()]).toEqual([2, 1]);
  });

  it("las escrituras del attest quedan escritas una vez", async () => {
    const t = setup();
    t.saturarCadaSentenciaUnaVez();
    await insertAttestKey(t.env, { key_id: KEY, public_key: new Uint8Array([1]), counter: 1, attest_env: "production" });
    await updateCounter(t.env, KEY, 7);
    await updateEntitlement(t.env, KEY, { product: "pro", expiresAtMs: FUTURE, originalTransactionId: TXN });
    await updateEntitlementByOriginalTxn(t.env, TXN, { product: "pro", expiresAtMs: FUTURE + 1 });
    expect(t.sqlite.prepare("SELECT counter, entitlement_expires_at, original_transaction_id FROM attest_keys").all()).toEqual([
      { counter: 7, entitlement_expires_at: FUTURE + 1, original_transaction_id: TXN },
    ]);
    // Cuatro sentencias, cada una con un intento fallido y uno bueno.
    expect([t.intentos(), t.fallidos()]).toEqual([8, 4]);
  });

  it("el derecho por cuenta: leer suelto, renovar, revocar y borrar", async () => {
    const t = setup();
    sembrarEntitlement(t.sqlite);
    t.saturarCadaSentenciaUnaVez();
    expect(await getAccountEntitlementConReintento(t.env, SUB)).toMatchObject({ user_id: SUB, entitlement_expires_at: FUTURE });
    await updateAccountEntitlementByOriginalTxn(t.env, TXN, { product: "pro", expiresAtMs: FUTURE + 5 });
    await updateAccountEntitlementByOriginalTxn(t.env, TXN, { product: null, expiresAtMs: 0 });
    expect(t.sqlite.prepare("SELECT entitlement_expires_at FROM account_entitlements").get()).toEqual({ entitlement_expires_at: 0 });
    await deleteAccountEntitlement(t.env, SUB);
    expect(t.contar("account_entitlements")).toBe(0);
    expect([t.intentos(), t.fallidos()]).toEqual([8, 4]);
  });

  it("saturada siempre: 3 intentos y sube el error de saturación", async () => {
    const t = setup();
    t.d1.inyectar(() => errorSaturada());
    await expect(getAttestKey(t.env, KEY)).rejects.toThrow(/overloaded/);
    expect(t.intentos()).toBe(3);
  });

  it("un error de SQL sube a la primera", async () => {
    const t = setup();
    t.d1.inyectar(() => new Error("D1_ERROR: no such column: nada"));
    await expect(updateCounter(t.env, KEY, 2)).rejects.toThrow(/no such column/);
    expect(t.intentos()).toBe(1);
  });

  it("bindAccountEntitlement no reintenta por su cuenta: ya lo hace la secuencia entera de `vincular`", async () => {
    const t = setup();
    t.saturarCadaSentenciaUnaVez();
    await expect(
      bindAccountEntitlement(t.env, SUB, { product: "pro", expiresAtMs: FUTURE, originalTransactionId: TXN, boundVia: "jwt" }),
    ).rejects.toThrow(/overloaded/);
    expect(t.intentos()).toBe(1);
  });
});

describe("el conector: se reintenta la sentencia, no la secuencia", () => {
  const almuerzo = { kind: "expense", amount: 25, currency: "PEN", note: "Almuerzo", date: "2026-11-05", client: "Claude" };

  it("con cada sentencia saturada una vez: un borrador, el cupo contado una vez y la referencia reservada una vez", async () => {
    const t = setup();
    t.saturarCadaSentenciaUnaVez();
    const out = await enqueueConnectorDraft(t.env, SUB, almuerzo, NOW, { referencia: "correo-1", candidatos: [] });
    expect(out).toMatchObject({ ok: true });
    expect(t.contar("mail_drafts")).toBe(1);
    expect(t.contar("connector_refs")).toBe(1);
    expect(t.sqlite.prepare("SELECT day_count FROM connector_quota").get()).toEqual({ day_count: 1 });
    // Ocho sentencias: la referencia, los pendientes, la cola, la purga, la reserva, el cupo (dos) y el borrador.
    expect([t.intentos(), t.fallidos()]).toEqual([16, 8]);

    // La misma referencia otra vez: el borrador de antes, sin crear ni contar.
    const again = await enqueueConnectorDraft(t.env, SUB, almuerzo, NOW, { referencia: "correo-1", candidatos: [] });
    expect(again).toMatchObject({ ok: true, repeated: true });
    expect(t.contar("mail_drafts")).toBe(1);
  });

  it("si el borrador no entra ni con reintentos, la referencia se suelta y el error sube", async () => {
    const t = setup();
    t.d1.inyectar((_op, sql) => (sql.startsWith("INSERT INTO mail_drafts") ? errorSaturada() : null));
    await expect(enqueueConnectorDraft(t.env, SUB, almuerzo, NOW, { referencia: "correo-2", candidatos: [] })).rejects.toThrow(
      /overloaded/,
    );
    expect(t.d1.llamadas.filter((l) => l.sql.startsWith("INSERT INTO mail_drafts"))).toHaveLength(3);
    expect(t.contar("mail_drafts")).toBe(0);
    expect(t.contar("connector_refs")).toBe(0);
  });

  it("leer la cola y borrar los datos de la cuenta aguantan la saturación", async () => {
    const t = setup();
    await enqueueConnectorDraft(t.env, SUB, almuerzo, NOW);
    t.d1.llamadas.length = 0;
    t.saturarCadaSentenciaUnaVez();
    expect(await listQueuedForConnector(t.env, SUB, NOW)).toHaveLength(1);
    await deleteConnectorData(t.env, SUB);
    expect(t.contar("connector_quota")).toBe(0);
    expect([t.intentos(), t.fallidos()]).toEqual([6, 3]);
  });
});

describe("Comercios en común: la edad del teléfono", () => {
  it("con la lectura de attest_keys saturada una vez, el aporte entra (antes, 503)", async () => {
    const t = setup();
    sembrarKey(t.sqlite, NOW - 10 * DAY);
    let fallos = 0;
    t.d1.inyectar((_op, sql) => (sql.includes("FROM attest_keys") && fallos++ === 0 ? errorSaturada() : null));
    const { token } = await issueSessionToken(t.env, { keyId: KEY, tier: "free" });
    const before = clock.now;
    clock.now = () => NOW;
    try {
      const res = await app.request(
        "/comercios-comun/aportes",
        {
          method: "POST",
          headers: { authorization: `Bearer ${token}`, "content-type": "application/json" },
          body: JSON.stringify({ items: [{ merchant: "TAMBO", kind: "supermarket" }] }),
        },
        t.env,
      );
      expect(res.status).toBe(200);
      expect(((await res.json()) as { status: string }).status).toBe("ok");
    } finally {
      clock.now = before;
    }
    expect(t.d1.llamadas.filter((l) => l.sql.includes("FROM attest_keys"))).toHaveLength(2);
  });
});
