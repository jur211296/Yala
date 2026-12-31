/**
 * «Tu IA» en Yala web (YAL-884, BAN-51): cortar el acceso de una IA desde la computadora. La entrada interna usa el token de la web, y
 * nada más: ni el de la app, ni el de una IA, ni uno sin firma.
 */
import { describe, expect, it } from "vitest";
import { BASE, connect, grantCount, INIT, rpc, unsignedJwt, world, type World } from "../helpers";
import { USER_A, USER_B } from "../supabase-fake";

const webToken = (w: World, sub = USER_A.id, extra: Record<string, unknown> = {}) =>
  w.supabase.sign({ sub, aud: "authenticated", role: "yala_web", client_id: "web-client", session_id: "ses_web", ...extra });

describe("listar", () => {
  it("la web ve la misma lista que la app", async () => {
    const w = await world();
    await connect(w);
    const web = await w.app.web(w.env).listar(await webToken(w));
    const app = await w.supabase.sign({ sub: USER_A.id, aud: "authenticated", role: "authenticated", session_id: "ses_app" });
    const { conexiones } = (await (await w.call(`${BASE}/connections`, { headers: { Authorization: `Bearer ${app}` } })).json()) as { conexiones: unknown[] };
    expect(conexiones).toHaveLength(1);
    expect(web).toEqual({ ok: true, conexiones });
  });
});

describe("quitar", () => {
  it("la IA deja de leer al momento", async () => {
    const w = await world();
    const { tokens } = await connect(w);
    expect((await rpc(w, tokens.access_token, INIT)).status).toBe(200);
    const t = await webToken(w);
    const r = await w.app.web(w.env).listar(t);
    if (!r.ok) throw new Error(r.error);
    expect(await w.app.web(w.env).quitar(t, r.conexiones[0]!.id)).toEqual({ ok: true, quitada: true });
    expect(grantCount(w)).toBe(0);
    expect((await rpc(w, tokens.access_token, INIT)).status).toBe(401);
    // Pulsar dos veces no falla: ya no estaba.
    expect(await w.app.web(w.env).quitar(t, r.conexiones[0]!.id)).toEqual({ ok: true, quitada: false });
  });

  it("nadie quita la de otra persona, ni con un id que intente salirse de su clave", async () => {
    const w = await world();
    await connect(w, USER_A);
    const r = await w.app.web(w.env).listar(await webToken(w));
    if (!r.ok) throw new Error(r.error);
    const otro = await webToken(w, USER_B.id);
    for (const id of [r.conexiones[0]!.id, `${USER_A.id}:${r.conexiones[0]!.id}`, "", null]) expect(await w.app.web(w.env).quitar(otro, id)).toEqual({ ok: true, quitada: false });
    expect(grantCount(w)).toBe(1);
  });
});

describe("quién puede llamar", () => {
  it("solo un token de la web con su firma", async () => {
    const w = await world();
    const { tokens } = await connect(w);
    const claims = { sub: USER_A.id, aud: "authenticated", client_id: "web-client", session_id: "ses" };
    const casos: [unknown, string][] = [
      [await w.supabase.sign({ ...claims, role: "authenticated", client_id: undefined }), "role"],
      [await w.supabase.sign({ ...claims, role: "yala_mcp_reader" }), "role"],
      [await webToken(w, USER_A.id, { client_id: undefined }), "role"],
      [await webToken(w, USER_A.id, { session_id: undefined }), "token"],
      [unsignedJwt({ ...claims, role: "yala_web", exp: 4_000_000_000 }), "token"],
      [tokens.access_token, "token"],
      ["", "token"],
      [undefined, "token"],
    ];
    for (const [token, error] of casos) {
      expect(await w.app.web(w.env).listar(token)).toEqual({ ok: false, error });
      expect(await w.app.web(w.env).quitar(token, "x")).toEqual({ ok: false, error });
    }
    expect(grantCount(w)).toBe(1);
  });

  it("con la configuración mal puesta no contesta a nadie", async () => {
    const w = await world();
    const rota = { ...w.env, ENVIRONMENT: "otra" };
    expect(await w.app.web(rota).listar(await webToken(w))).toEqual({ ok: false, error: "disabled" });
  });
});
