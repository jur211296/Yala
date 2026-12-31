/**
 * La sesión falsa vence con el reloj que la emite, sea cual sea la fecha de la máquina (YAL-844): con el reloj real de otro año la
 * persona sigue dentro, y al adelantar el reloj de la prueba su sesión vence igual que siempre.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { FakeSupabase, makeEnv, WEB_CLIENT, world } from "../fakes";

afterEach(() => void vi.useRealTimers());
const enLaFecha = (dia: string) => vi.useFakeTimers({ toFake: ["Date"], now: Date.parse(dia) });

describe("la sesión falsa no depende de la fecha real", () => {
  // Antes, cerca y mucho después del 15-ene-2027, que es el reloj de `world()`.
  it.each(["2020-01-01T00:00:00Z", "2027-01-15T09:00:01Z", "2027-02-10T15:00:00Z", "2099-12-31T23:59:59Z"])("con la máquina en %s, se entra y se lee", async (dia) => {
    enLaFecha(dia);
    const w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    await w.socialLogin(ana);
    expect((await w.browser.request("/api/presupuestos")).status).toBe(200);
  });

  it.each(["2020-01-01T00:00:00Z", "2099-12-31T23:59:59Z"])("con la máquina en %s, un token vence a su hora y no antes", async (dia) => {
    enLaFecha(dia);
    const sb = await FakeSupabase.create();
    let ahora = 1_800_000_000;
    sb.now = () => ahora;
    const ana = sb.addUser({ email: "ana@yala.test" });
    const [web, app] = [await sb.clientToken(ana, WEB_CLIENT), await sb.appToken(ana)];
    const env = makeEnv();
    const valen = async () => [(await makeReaderVerifier(env, sb.jwks)(web, ana.id)).ok, (await makeAppVerifier(env, sb.jwks)(app)).ok];
    expect(await valen()).toEqual([true, true]);
    ahora += sb.accessTtl - 1;
    expect(await valen()).toEqual([true, true]);
    ahora += 1;
    expect(await valen()).toEqual([false, false]);
  });

  it("la firma se sigue comprobando: un token de otras claves no entra", async () => {
    const [sb, otro] = [await FakeSupabase.create(), await FakeSupabase.create()];
    const ana = otro.addUser({ email: "ana@yala.test" });
    expect((await makeReaderVerifier(makeEnv(), sb.jwks)(await otro.clientToken(ana, WEB_CLIENT), ana.id)).ok).toBe(false);
  });
});
