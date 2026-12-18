/**
 * Yala web paridad 8/9 (YAL-589) · la entrada interna `WebMailSettings` (`src/web/mailSettings.ts`). Unit OFFLINE: se
 * mockea `verifyUserToken` y el D1 es SQLite en memoria con las migraciones del correo (`mail.fakeD1.ts`).
 *
 * Lo que fija: solo el rol `yala_web` entra (el del iPhone y el del conector no); `estado` no crea la dirección y
 * `activar` sí, una sola vez; el `user_id` sale del token; la confirmación de Gmail se enseña solo las primeras 24 h y
 * el enlace solo si es de Gmail; con el interruptor apagado no se toca D1; y `worker.ts` exporta la entrada.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { makeMailD1 } from "./mail.fakeD1";

const SUB = "11111111-2222-3333-4444-555555555555";
const OTHER = "99999999-2222-3333-4444-555555555555";

function jwt(sub: string, role: string): string {
  const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  return `${b64({ alg: "ES256" })}.${b64({ sub, role })}.firma`;
}
const WEB = jwt(SUB, "yala_web");
const WEB_OTHER = jwt(OTHER, "yala_web");
const CONNECTOR = jwt(SUB, "yala_mcp_reader");
const PHONE = jwt(SUB, "authenticated");
const SIN_FIRMA = jwt(SUB, "yala_web").replace(/firma$/, "otra");
const SIGNED: Record<string, string> = { [WEB]: SUB, [WEB_OTHER]: OTHER, [CONNECTOR]: SUB, [PHONE]: SUB };

vi.mock("../src/sync/userauth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../src/sync/userauth")>();
  return {
    ...actual,
    verifyUserToken: vi.fn(async (_env: Env, token: string) => (SIGNED[token] ? { sub: SIGNED[token], token } : null)),
  };
});

const { activateWebMail, getWebMailState, webMailState } = await import("../src/web/mailSettings");

const NOW = Date.UTC(2026, 11, 18, 12, 0, 0);
const LINK = "https://mail.google.com/mail/vf-%5BANGjdJ8%5D-abc";

function setup(over: Partial<Record<string, unknown>> = {}) {
  const { db, sqlite } = makeMailD1();
  const env = { ENVIRONMENT: "staging", WEB_MAIL_SETTINGS: "on", DB: db, ...over } as unknown as Env;
  return { env, sqlite };
}
const filas = (sqlite: ReturnType<typeof setup>["sqlite"]) => sqlite.prepare("SELECT user_id, code FROM mail_addresses").all() as { user_id: string; code: string }[];

describe("WebMailSettings · quién entra", () => {
  it("con el interruptor apagado responde disabled sin tocar D1", async () => {
    const { env, sqlite } = setup({ WEB_MAIL_SETTINGS: "off" });
    expect(await activateWebMail(env, WEB, NOW)).toEqual({ ok: false, error: "disabled" });
    expect(filas(sqlite)).toHaveLength(0);
  });

  it("solo el rol yala_web: el del iPhone y el del conector son `role`; un token sin firma, `token`", async () => {
    const { env, sqlite } = setup();
    expect(await activateWebMail(env, PHONE, NOW)).toEqual({ ok: false, error: "role" });
    expect(await activateWebMail(env, CONNECTOR, NOW)).toEqual({ ok: false, error: "role" });
    expect(await activateWebMail(env, SIN_FIRMA, NOW)).toEqual({ ok: false, error: "token" });
    expect(await getWebMailState(env, "", NOW)).toEqual({ ok: false, error: "token" });
    expect(await getWebMailState(env, 42 as unknown as string, NOW)).toEqual({ ok: false, error: "token" });
    expect(filas(sqlite)).toHaveLength(0);
  });
});

describe("WebMailSettings · la dirección", () => {
  it("estado no la crea; activar sí, una sola vez, y es la de la persona del token", async () => {
    const { env, sqlite } = setup();
    expect(await getWebMailState(env, WEB, NOW)).toEqual({ ok: true, direccion: null, ultimaRecepcionMs: null, gmailCodigo: null, gmailEnlace: null });
    expect(filas(sqlite)).toHaveLength(0);

    const a = await activateWebMail(env, WEB, NOW);
    expect(a.ok).toBe(true);
    if (!a.ok) return;
    expect(a.direccion).toMatch(/^auto\+[abcdefghjkmnpqrstuvwxyz23456789]{10}@yalainbox\.com$/);
    const b = await activateWebMail(env, WEB, NOW + 1000);
    expect(b).toEqual(a);
    expect(await getWebMailState(env, WEB, NOW)).toEqual(a);
    expect(filas(sqlite)).toEqual([{ user_id: SUB, code: a.direccion!.slice(5, 15) }]);

    // Otra cuenta, otra dirección.
    const c = await activateWebMail(env, WEB_OTHER, NOW);
    expect(c.ok && c.direccion).not.toBe(a.direccion);
    expect(filas(sqlite)).toHaveLength(2);
  });

  it("respeta MAIL_ADDRESS_LOCAL y MAIL_ADDRESS_DOMAIN, como la app", async () => {
    const { env } = setup({ MAIL_ADDRESS_LOCAL: "banco", MAIL_ADDRESS_DOMAIN: "staging.yalainbox.com" });
    const r = await activateWebMail(env, WEB, NOW);
    expect(r.ok && r.direccion).toMatch(/^banco\+\w{10}@staging\.yalainbox\.com$/);
  });

  it("un D1 que falla es `upstream`, sin lanzar", async () => {
    const env = { WEB_MAIL_SETTINGS: "on", DB: { prepare: () => { throw new Error("D1 caída"); } } } as unknown as Env;
    expect(await getWebMailState(env, WEB, NOW)).toEqual({ ok: false, error: "upstream" });
  });
});

describe("WebMailSettings · la confirmación de Gmail", () => {
  const fila = (o: Record<string, unknown>) => ({
    user_id: SUB, code: "abcdefghjk", created_at: NOW, trial_used: 0, skipped_quota: 0, gmail_code: null, gmail_code_at: null,
    gmail_link: null, last_received_at: null, day_key: null, day_count: 0, ...o,
  });
  const env = { MAIL_ADDRESS_LOCAL: "auto", MAIL_ADDRESS_DOMAIN: "yalainbox.com" } as unknown as Env;

  it("el código y el enlace, las primeras 24 h; después ya no", () => {
    const r = fila({ gmail_code: "123456789", gmail_code_at: NOW - 3600_000, gmail_link: LINK, last_received_at: NOW - 60_000 });
    expect(webMailState(r, env, NOW)).toEqual({
      direccion: "auto+abcdefghjk@yalainbox.com",
      ultimaRecepcionMs: NOW - 60_000,
      gmailCodigo: { codigo: "123456789", recibidoMs: NOW - 3600_000 },
      gmailEnlace: { url: LINK, recibidoMs: NOW - 3600_000 },
    });
    const vieja = webMailState(fila({ gmail_code: "123456789", gmail_code_at: NOW - 25 * 3600_000, gmail_link: LINK }), env, NOW);
    expect(vieja.gmailCodigo).toBeNull();
    expect(vieja.gmailEnlace).toBeNull();
  });

  it("solo el enlace (Gmail a veces no manda código), y nunca uno que no sea de confirmación de Gmail", () => {
    const solo = webMailState(fila({ gmail_code_at: NOW, gmail_link: LINK }), env, NOW);
    expect(solo.gmailCodigo).toBeNull();
    expect(solo.gmailEnlace?.url).toBe(LINK);
    expect(webMailState(fila({ gmail_code_at: NOW, gmail_link: "https://malo.example/vf-1" }), env, NOW).gmailEnlace).toBeNull();
    expect(webMailState(fila({ gmail_code_at: NOW, gmail_link: "javascript:alert(1)" }), env, NOW).gmailEnlace).toBeNull();
  });
});

describe("WebMailSettings · cableado", () => {
  const leer = (p: string) => readFileSync(new URL(p, import.meta.url), "utf8");

  it("worker.ts exporta la entrada con sus dos métodos; index.ts no la toca", () => {
    const w = leer("../src/worker.ts");
    expect(w).toMatch(/export class WebMailSettings extends WorkerEntrypoint<Env>/);
    expect(w).toContain("return getWebMailState(this.env, token);");
    expect(w).toContain("return activateWebMail(this.env, token);");
    expect(leer("../src/index.ts")).not.toContain("WebMailSettings");
  });

  it("el interruptor está en staging y en producción", () => {
    const toml = leer("../wrangler.toml");
    expect(toml.match(/^WEB_MAIL_SETTINGS = "on"$/gm)).toHaveLength(2);
  });
});
