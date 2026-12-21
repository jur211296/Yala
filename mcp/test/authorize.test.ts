import { describe, expect, it } from "vitest";
import { extraRedirects, isAllowedRedirect, REVIEWER_BAD_CREDENTIALS, reviewerEmails } from "../src/authorize";
import { escapeHtml } from "../src/pages";
import { randB64url, sha256b64url } from "./b64";
import { authorizeUrl, BASE, Browser, productionEnv, register, REDIRECT, world, type World } from "./helpers";
import { USER_A, WORKER_SB_CLIENT } from "./supabase-fake";

/** Lo que manda Grok Bot al registrarse: el documento de cliente que publica Cursor (cursor.com/oauth/mcp-client.json). */
const GROK_BOT_REDIRECTS = [
  "https://www.cursor.com/agents/mcp/oauth/callback",
  "https://www.cursor.com/bot/mcp/oauth/callback",
  "https://grok.com/connectors-oauth-exchange-code/",
  "cursor://anysphere.cursor-mcp/oauth/callback",
];

const pkce = async () => {
  const verifier = randB64url(32);
  return { verifier, challenge: await sha256b64url(verifier) };
};

/** Hasta la pantalla de permiso: devuelve el navegador, el `handle` y el HTML. */
async function toConsent(w: World, name = "Claude <script>alert(1)</script>") {
  const { body } = await register(w, [REDIRECT], name);
  const b = new Browser(w);
  const { challenge } = await pkce();
  const res = await b.fetch(authorizeUrl(body.client_id!, challenge, "st-1"));
  const html = await res.text();
  return { b, res, html, clientId: body.client_id!, handle: /name="handle" value="([^"]+)"/.exec(html)?.[1] ?? "" };
}

/** Hasta el formulario de login de Supabase (tras «Continuar»). */
async function toLogin(w: World) {
  const c = await toConsent(w);
  const approve = await c.b.form(`${BASE}/authorize`, { handle: c.handle, decision: "approve" });
  const consentUrl = w.supabase.visitAuthorize(approve.headers.get("Location")!, BASE);
  return { ...c, approve, consentUrl, authorizationId: new URL(consentUrl).searchParams.get("authorization_id")! };
}

describe("1 · la pantalla de permiso (GET /authorize)", () => {
  it("enseña quién pide, a dónde vuelve, qué no podrá hacer, y escapa el nombre del cliente", async () => {
    const w = await world();
    const { res, html } = await toConsent(w);
    expect(res.status).toBe(200);
    expect(html).toContain("&lt;script&gt;");
    expect(html).not.toContain("<script>alert");
    expect(html).toMatch(/No podrá<\/strong> crear, cambiar ni borrar nada: ni tus finanzas ni los datos de tu cuenta/);
    expect(html).toContain("lo eligió la propia aplicación");
    // El loopback de Claude Code: aviso de aplicación local en vez de un dominio.
    expect(html).toContain("aplicación de tu computadora");
    expect(res.headers.get("X-Frame-Options")).toBe("DENY");
    expect(res.headers.get("Content-Security-Policy")).toContain("frame-ancestors 'none'");
    expect(res.headers.get("Cache-Control")).toBe("no-store");
    const cookie = res.headers.getSetCookie().join("\n");
    expect(cookie).toMatch(/__Host-oauth-consent-[0-9a-f]+=/);
    for (const flag of ["HttpOnly", "Secure", "SameSite=Lax", "Path=/"]) expect(cookie).toContain(flag);
  });

  it("un cliente cuya vuelta no es de Claude no llega a pedir permiso, aunque se llame Claude", async () => {
    const w = await world();
    await w.call(`${BASE}/`); // la librería inyecta sus helpers en la primera petición
    const evil = await w.env.OAUTH_PROVIDER!.createClient({ clientName: "Claude", redirectUris: ["https://evil.example/cb"], tokenEndpointAuthMethod: "none" });
    const res = await w.call(
      `${BASE}/authorize?` +
        new URLSearchParams({ response_type: "code", client_id: evil.clientId, redirect_uri: "https://evil.example/cb", code_challenge: (await pkce()).challenge, code_challenge_method: "S256", state: "s" }),
    );
    expect(res.status).toBe(403);
    expect(res.headers.getSetCookie()).toEqual([]);
    expect(res.headers.get("Location")).toBeNull();
  });

  it("una petición rota se enseña aquí, sin redirigir a ningún sitio", async () => {
    const w = await world();
    const res = await w.call(`${BASE}/authorize?client_id=no-existe&redirect_uri=${encodeURIComponent(REDIRECT)}&response_type=code`);
    expect(res.status).toBe(400);
    expect(res.headers.get("Location")).toBeNull();
  });

  it("sin PKCE vuelve a Claude con el error (cliente y vuelta ya validados)", async () => {
    const w = await world();
    const { body } = await register(w);
    const res = await w.call(
      `${BASE}/authorize?` + new URLSearchParams({ response_type: "code", client_id: body.client_id!, redirect_uri: REDIRECT, state: "s9" }),
    );
    expect(res.status).toBe(302);
    const loc = new URL(res.headers.get("Location")!);
    expect(loc.origin + loc.pathname).toBe(REDIRECT);
    expect(loc.searchParams.get("error")).toBe("invalid_request");
    expect(loc.searchParams.get("state")).toBe("s9");
  });

  it("un POST con un cuerpo que no es formulario da 400, no 500", async () => {
    const w = await world();
    for (const path of ["/authorize", "/oauth/consent"]) {
      const res = await w.call(`${BASE}${path}`, { method: "POST", headers: { "Content-Type": "application/json" }, body: "{}" });
      expect(res.status, path).toBe(400);
    }
  });
});

describe("2 · la decisión (POST /authorize)", () => {
  it("«No permitir» vuelve a Claude con access_denied y su state, sin pasar por Supabase", async () => {
    const w = await world();
    const c = await toConsent(w);
    const res = await c.b.form(`${BASE}/authorize`, { handle: c.handle, decision: "deny" });
    expect(res.status).toBe(302);
    const loc = new URL(res.headers.get("Location")!);
    expect(loc.searchParams.get("error")).toBe("access_denied");
    expect(loc.searchParams.get("state")).toBe("st-1");
    expect(w.supabase.calls).toEqual([]);
  });

  it("«Continuar» manda a Supabase como el cliente del Worker, con PKCE S256 y su propia vuelta", async () => {
    const w = await world();
    const c = await toConsent(w);
    const res = await c.b.form(`${BASE}/authorize`, { handle: c.handle, decision: "approve" });
    expect(res.status).toBe(302);
    const loc = new URL(res.headers.get("Location")!);
    expect(loc.origin + loc.pathname).toBe("https://proyectoyalatest0001.supabase.co/auth/v1/oauth/authorize");
    expect(loc.searchParams.get("client_id")).toBe(WORKER_SB_CLIENT);
    expect(loc.searchParams.get("redirect_uri")).toBe(`${BASE}/oauth/supabase/callback`);
    expect(loc.searchParams.get("code_challenge_method")).toBe("S256");
    expect(loc.searchParams.get("state")).toBeTruthy();
    // El state es el de la librería, no el de Claude.
    expect(loc.searchParams.get("state")).not.toBe("st-1");
    expect(res.headers.getSetCookie().join("\n")).toMatch(/__Host-oauth-upstream-[0-9a-f]+=/);
  });

  it("el formulario sirve UNA vez y solo en el navegador que lo abrió", async () => {
    const w = await world();
    const c = await toConsent(w);
    const otro = new Browser(w);
    expect((await otro.form(`${BASE}/authorize`, { handle: c.handle, decision: "approve" })).status).toBe(400);
    expect((await c.b.form(`${BASE}/authorize`, { handle: c.handle, decision: "approve" })).status).toBe(302);
    expect((await c.b.form(`${BASE}/authorize`, { handle: c.handle, decision: "approve" })).status).toBe(400);
  });
});

describe("3 y 4 · el login (/oauth/consent)", () => {
  it("sin haber pasado por el permiso en este navegador, no hay formulario ni login", async () => {
    const w = await world();
    const { authorizationId } = await toLogin(w);
    const extraño = new Browser(w);
    expect((await extraño.fetch(`${BASE}/oauth/consent?authorization_id=${authorizationId}`)).status).toBe(400);
    const post = await extraño.form(`${BASE}/oauth/consent`, { authorization_id: authorizationId, email: USER_A.email, password: USER_A.password });
    expect(post.status).toBe(400);
    expect(w.supabase.calls.some((c) => c.path === "/auth/v1/token")).toBe(false);
  });

  it("rechaza un authorization_id con forma rara", async () => {
    const w = await world();
    const { b } = await toLogin(w);
    expect((await b.fetch(`${BASE}/oauth/consent?authorization_id=../../x`)).status).toBe(400);
  });

  it("contraseña incorrecta vuelve al formulario con 401", async () => {
    const w = await world();
    const { b, authorizationId } = await toLogin(w);
    const res = await b.form(`${BASE}/oauth/consent`, { authorization_id: authorizationId, email: USER_A.email, password: "mal" });
    expect(res.status).toBe(401);
    expect(await res.text()).toContain("incorrectos");
  });

  it("aprueba SOLO la autorización del cliente del Worker y cierra la sesión web en la misma petición", async () => {
    const w = await world();
    const { b, authorizationId } = await toLogin(w);
    const res = await b.form(`${BASE}/oauth/consent`, { authorization_id: authorizationId, email: USER_A.email, password: USER_A.password });
    expect(res.status).toBe(303);
    expect(new URL(res.headers.get("Location")!).pathname).toBe("/oauth/supabase/callback");
    // Ninguna sesión web viva, y ninguna cookie con un token de Supabase.
    expect(w.supabase.webSessions()).toEqual([]);
    expect(res.headers.getSetCookie()).toEqual([]);
    const web = w.supabase.calls.find((c) => c.path === "/auth/v1/logout");
    expect(web?.search).toBe("?scope=local");
  });

  it("si la autorización es de OTRO cliente o vuelve a otro sitio, no la aprueba y cierra la sesión web", async () => {
    for (const override of [
      (a: { id: string; redirectUri: string }) => ({ authorization_id: a.id, redirect_uri: a.redirectUri, client: { id: "otro-cliente" } }),
      (a: { id: string }) => ({ authorization_id: a.id, redirect_uri: "https://evil.example/cb", client: { id: WORKER_SB_CLIENT } }),
    ]) {
      const w = await world();
      const { b, authorizationId } = await toLogin(w);
      w.supabase.detailsOverride = override as never;
      const res = await b.form(`${BASE}/oauth/consent`, { authorization_id: authorizationId, email: USER_A.email, password: USER_A.password });
      expect(res.status).toBe(403);
      expect(w.supabase.calls.some((c) => c.path.endsWith("/consent"))).toBe(false);
      expect(w.supabase.webSessions()).toEqual([]);
    }
  });

  it("con permiso previo, Supabase aprueba solo: se sigue su vuelta, pero solo si es el callback del Worker", async () => {
    const ok = await world();
    ok.supabase.alreadyConsented = true;
    const a = await toLogin(ok);
    const res = await a.b.form(`${BASE}/oauth/consent`, { authorization_id: a.authorizationId, email: USER_A.email, password: USER_A.password });
    expect(res.status).toBe(303);
    expect(new URL(res.headers.get("Location")!).pathname).toBe("/oauth/supabase/callback");

    const mal = await world();
    mal.supabase.alreadyConsented = true;
    mal.supabase.consentRedirectOverride = "https://evil.example/cb?code=x";
    const m = await toLogin(mal);
    const res2 = await m.b.form(`${BASE}/oauth/consent`, { authorization_id: m.authorizationId, email: USER_A.email, password: USER_A.password });
    expect(res2.status).toBe(502);
    expect(res2.headers.get("Location")).toBeNull();
    expect(mal.supabase.webSessions()).toEqual([]);
  });

  it("fuera de staging no hay login con contraseña", async () => {
    const w = await world({ env: productionEnv() });
    const { b, authorizationId } = await toLogin(w);
    const res = await b.form(`${BASE}/oauth/consent`, { authorization_id: authorizationId, email: USER_A.email, password: USER_A.password });
    expect(res.status).toBe(403);
    expect(w.supabase.calls.some((c) => c.path === "/auth/v1/token")).toBe(false);
  });
});

/** Lo que el Worker escribe en el log mientras corre `fn`, ya parseado. */
async function captureLogs<T>(fn: () => Promise<T>): Promise<{ result: T; logs: Record<string, string>[] }> {
  const logs: string[] = [];
  const original = console.log;
  console.log = (line: unknown) => void logs.push(String(line));
  try {
    const result = await fn();
    return { result, logs: logs.map((l) => JSON.parse(l) as Record<string, string>) };
  } finally {
    console.log = original;
  }
}

const passwordCalls = (w: World) => w.supabase.calls.filter((c) => c.path === "/auth/v1/token" && c.search.includes("grant_type=password"));

describe("3 bis · acceso de revisor en producción (REVIEWER_EMAILS)", () => {
  const reviewerEnv = () => productionEnv({ REVIEWER_EMAILS: `otro@ejemplo.com, ${USER_A.email}\nmas@ejemplo.com` });

  it("sin el secreto (o vacío), producción queda como hoy: sin formulario y el POST con contraseña da 403", async () => {
    for (const REVIEWER_EMAILS of [undefined, "", " ,\n "]) {
      const w = await world({ env: productionEnv({ REVIEWER_EMAILS }) });
      const l = await toLogin(w);
      const html = await (await l.b.fetch(l.consentUrl)).text();
      expect(html).not.toContain('name="password"');
      expect(html).not.toContain("Reviewer sign-in");
      const res = await l.b.form(`${BASE}/oauth/consent`, { authorization_id: l.authorizationId, email: USER_A.email, password: USER_A.password });
      expect(res.status).toBe(403);
      expect(passwordCalls(w)).toEqual([]);
    }
  });

  it("con el secreto, la pantalla enseña «Reviewer sign-in» plegado, debajo de Apple y Google y sin marca de staging", async () => {
    const w = await world({ env: reviewerEnv() });
    const l = await toLogin(w);
    const html = await (await l.b.fetch(l.consentUrl)).text();
    expect(html).toContain("<details><summary>Reviewer sign-in</summary>");
    expect(html).toContain('name="password"');
    expect(html.indexOf("Continuar con Google")).toBeLessThan(html.indexOf("Reviewer sign-in"));
    expect(html).not.toContain("staging");
  });

  it("un correo de la lista con su contraseña entra y llega al permiso, y el log dice «permitido» sin el correo", async () => {
    const w = await world({ env: reviewerEnv() });
    const l = await toLogin(w);
    const { result: res, logs } = await captureLogs(() =>
      l.b.form(`${BASE}/oauth/consent`, { authorization_id: l.authorizationId, email: USER_A.email, password: USER_A.password }),
    );
    expect(res.status).toBe(303);
    expect(new URL(res.headers.get("Location")!).pathname).toBe("/oauth/supabase/callback");
    expect(w.supabase.calls.some((c) => c.path.endsWith("/consent"))).toBe(true);
    expect(w.supabase.webSessions()).toEqual([]);
    expect(logs.filter((e) => e.motivo === "acceso_revisor").map((e) => e.resultado)).toEqual(["revisor_permitido"]);
    const raw = JSON.stringify(logs);
    expect(raw).not.toContain(USER_A.email);
    expect(raw).not.toContain("test.yala");
    expect(raw).not.toContain(USER_A.password);
  });

  it("un correo fuera de la lista no entra, no consulta a Supabase y recibe lo mismo que una contraseña mala", async () => {
    const w = await world({ env: reviewerEnv() });
    const l = await toLogin(w);
    const fuera = await captureLogs(() =>
      l.b.form(`${BASE}/oauth/consent`, { authorization_id: l.authorizationId, email: "b@test.yala", password: "pass-b" }),
    );
    expect(passwordCalls(w)).toEqual([]);
    expect(fuera.logs.filter((e) => e.motivo === "acceso_revisor").map((e) => e.resultado)).toEqual(["revisor_fuera_de_lista"]);
    expect(JSON.stringify(fuera.logs)).not.toContain("b@test.yala");

    const mala = await captureLogs(() =>
      l.b.form(`${BASE}/oauth/consent`, { authorization_id: l.authorizationId, email: USER_A.email, password: "mal" }),
    );
    expect(passwordCalls(w)).toHaveLength(1);
    expect(mala.logs.filter((e) => e.motivo === "acceso_revisor").map((e) => e.resultado)).toEqual(["revisor_credenciales_incorrectas"]);
    expect(JSON.stringify(mala.logs)).not.toContain("mal\"");

    // La misma respuesta: mismo código, mismo mensaje, el formulario abierto otra vez.
    expect(fuera.result.status).toBe(401);
    expect(mala.result.status).toBe(fuera.result.status);
    const [htmlFuera, htmlMala] = [await fuera.result.text(), await mala.result.text()];
    expect(htmlFuera).toContain(escapeHtml(REVIEWER_BAD_CREDENTIALS));
    expect(htmlMala).toBe(htmlFuera);
    expect(htmlMala).toContain("<details open><summary>Reviewer sign-in</summary>");
  });

  it("mayúsculas y espacios en el correo no cambian el resultado", async () => {
    const w = await world({ env: productionEnv({ REVIEWER_EMAILS: "  A@Test.Yala  " }) });
    const l = await toLogin(w);
    const res = await l.b.form(`${BASE}/oauth/consent`, { authorization_id: l.authorizationId, email: "  a@TEST.yala ", password: USER_A.password });
    expect(res.status).toBe(303);
    expect(JSON.parse(passwordCalls(w)[0]!.body).email).toBe("a@test.yala");
  });

  it("la lista se compara exacta: ni dominios ni comodines ni prefijos", () => {
    expect([...reviewerEmails("Rev@Yala-App.pe,\n otra@x.com  otra@x.com")]).toEqual(["rev@yala-app.pe", "otra@x.com"]);
    const lista = reviewerEmails("@test.yala *@test.yala a@test.yal");
    expect(lista.has(USER_A.email)).toBe(false);
  });

  it("con un correo de dominio o comodín en la lista, un correo de ese dominio no entra", async () => {
    const w = await world({ env: productionEnv({ REVIEWER_EMAILS: "@test.yala *@test.yala test.yala" }) });
    const l = await toLogin(w);
    const res = await l.b.form(`${BASE}/oauth/consent`, { authorization_id: l.authorizationId, email: USER_A.email, password: USER_A.password });
    expect(res.status).toBe(401);
    expect(passwordCalls(w)).toEqual([]);
  });

  it("staging no cambia con el secreto puesto: cualquier cuenta de prueba entra y el formulario es el de staging", async () => {
    const w = await world({ env: { REVIEWER_EMAILS: "solo@revisor.com" } });
    const l = await toLogin(w);
    const html = await (await l.b.fetch(l.consentUrl)).text();
    expect(html).toContain("Cuenta de prueba (solo staging)");
    expect(html).not.toContain("Reviewer sign-in");
    const res = await l.b.form(`${BASE}/oauth/consent`, { authorization_id: l.authorizationId, email: USER_A.email, password: USER_A.password });
    expect(res.status).toBe(303);
  });
});

describe("5 · la vuelta de Supabase (GET /oauth/supabase/callback)", () => {
  async function toCallback(w: World) {
    const l = await toLogin(w);
    const login = await l.b.form(`${BASE}/oauth/consent`, { authorization_id: l.authorizationId, email: USER_A.email, password: USER_A.password });
    return { ...l, callbackUrl: login.headers.get("Location")! };
  }

  it("solo se acepta en el navegador que empezó la conexión", async () => {
    const w = await world();
    const { callbackUrl } = await toCallback(w);
    const res = await new Browser(w).fetch(callbackUrl);
    expect(res.status).toBe(400);
    expect(w.supabase.calls.some((c) => c.path === "/auth/v1/oauth/token")).toBe(false);
  });

  it("si Supabase vuelve con error, Claude recibe access_denied con su state", async () => {
    const w = await world();
    const { b, callbackUrl } = await toCallback(w);
    const u = new URL(callbackUrl);
    u.searchParams.delete("code");
    u.searchParams.set("error", "access_denied");
    const res = await b.fetch(u.toString());
    const loc = new URL(res.headers.get("Location")!);
    expect(loc.searchParams.get("error")).toBe("access_denied");
    expect(loc.searchParams.get("state")).toBe("st-1");
  });

  it("canje rechazado → access_denied; Supabase caído → temporarily_unavailable", async () => {
    for (const [fail, expected] of [
      [{ status: 400, code: "invalid_grant" }, "access_denied"],
      [{ status: 503, code: "http_503" }, "temporarily_unavailable"],
    ] as const) {
      const w = await world();
      const { b, callbackUrl } = await toCallback(w);
      w.supabase.failExchange = fail;
      const res = await b.fetch(callbackUrl);
      expect(new URL(res.headers.get("Location")!).searchParams.get("error")).toBe(expected);
    }
  });

  it("si el hook está apagado (token que escribe) o el token es de otro cliente, no se entrega nada y se cierra", async () => {
    for (const tweak of [(w: World) => (w.supabase.roleForOAuth = "authenticated"), (w: World) => (w.supabase.clientIdInToken = "otro")]) {
      const w = await world();
      const { b, callbackUrl } = await toCallback(w);
      tweak(w);
      const res = await b.fetch(callbackUrl);
      const loc = new URL(res.headers.get("Location")!);
      expect(loc.searchParams.get("error")).toBe("server_error");
      expect(loc.searchParams.get("code")).toBeNull();
      expect(w.supabase.oauthSessions()).toEqual([]);
    }
  });
});

describe("piezas", () => {
  it("lista de vueltas EXACTA: el callback fijo de Claude y el loopback /callback; nada más", () => {
    // Lo que la doc de Claude declara.
    expect(isAllowedRedirect("https://claude.ai/api/mcp/auth_callback")).toBe(true);
    expect(isAllowedRedirect("https://claude.com/api/mcp/auth_callback")).toBe(true);
    expect(isAllowedRedirect("http://localhost:53682/callback")).toBe(true);
    expect(isAllowedRedirect("http://127.0.0.1:9/callback")).toBe(true);
    expect(isAllowedRedirect("http://[::1]:41000/callback")).toBe(true);
    for (const bad of [
      // Otra ruta o query en un dominio de Claude: aquí es donde vivía el agujero (open redirect en claude.ai).
      "https://claude.ai/x",
      "https://claude.ai/api/mcp/auth_callback?next=https://evil.example/",
      "https://claude.ai/api/mcp/auth_callback/extra",
      "https://claude.com/",
      // Loopback con otra ruta o con query.
      "http://localhost:53682/cb",
      "http://127.0.0.1:9/callback?x=1",
      "https://localhost:9/callback",
      // Formas no canónicas y trucos varios.
      "https:claude.ai/api/mcp/auth_callback",
      "http://claude.ai/api/mcp/auth_callback",
      "https://claude.ai.evil.example/api/mcp/auth_callback",
      "javascript:alert(1)",
      "https://u:p@claude.ai/api/mcp/auth_callback",
      undefined,
    ]) {
      expect(isAllowedRedirect(bad), String(bad)).toBe(false);
    }
  });

  it("Grok web y Grok Bot: sus cuatro vueltas exactas entran; sus primas no", () => {
    for (const ok of GROK_BOT_REDIRECTS) expect(isAllowedRedirect(ok), ok).toBe(true);
    for (const bad of [
      // Otra ruta, barra de más o de menos, otro host de Cursor.
      "https://www.cursor.com/agents/mcp/oauth/callback/",
      "https://www.cursor.com/otra/mcp/oauth/callback",
      "https://www.cursor.com/bot/mcp/oauth/callback?x=1",
      "https://cursor.com/bot/mcp/oauth/callback",
      "https://evil.cursor.com/bot/mcp/oauth/callback",
      "http://www.cursor.com/bot/mcp/oauth/callback",
      "https://grok.com/connectors-oauth-exchange-code",
      "https://grok.com/connectors-oauth-exchange-code/x",
      "https://grok.com/connectors-oauth-exchange-code/?next=https://evil.example/",
      // `cursor://`: solo la exacta. Otro host, otra ruta, query, fragmento, mayúsculas o forma no canónica.
      "cursor://anysphere.cursor-mcp/oauth/callback?code=x",
      "cursor://anysphere.cursor-mcp/oauth/callback#x",
      "cursor://anysphere.cursor-mcp/oauth/callback/",
      "cursor://anysphere.cursor-mcp/otra",
      "cursor://evil.example/oauth/callback",
      "cursor://ANYSPHERE.cursor-mcp/oauth/callback",
      "cursor://u:p@anysphere.cursor-mcp/oauth/callback",
      "cursor:anysphere.cursor-mcp/oauth/callback",
      "cursor://localhost/callback",
      "vscode://anysphere.cursor-mcp/oauth/callback",
    ]) {
      expect(isAllowedRedirect(bad), bad).toBe(false);
    }
  });

  it("EXTRA_REDIRECT_URIS sigue aceptando solo https exactas: un cursor:// ahí no abre nada", () => {
    expect([...extraRedirects("cursor://otra.cosa/cb, https://grok.com/cb")]).toEqual(["https://grok.com/cb"]);
    expect(isAllowedRedirect("cursor://otra.cosa/cb", extraRedirects("cursor://otra.cosa/cb"))).toBe(false);
  });

  it("escapeHtml cubre los cinco caracteres", () => {
    expect(escapeHtml(`<a href="x">'&'</a>`)).toBe("&lt;a href=&quot;x&quot;&gt;&#39;&amp;&#39;&lt;/a&gt;");
  });
});

describe("Grok Bot y Grok web se registran y vuelven", () => {
  const FULL = [...GROK_BOT_REDIRECTS, "http://localhost:8787/callback", "http://127.0.0.1:8787/callback"];

  it("el paquete entero de Grok Bot (https, cursor:// y loopback) se registra, y el de Grok web solo también", async () => {
    const w = await world();
    expect((await register(w, FULL, "Grok")).res.status).toBe(201);
    expect((await register(w, ["https://grok.com/connectors-oauth-exchange-code/"], "Grok")).res.status).toBe(201);
    expect((await register(w, ["cursor://anysphere.cursor-mcp/oauth/callback"], "Cursor")).res.status).toBe(201);
  });

  it("con UNA vuelta prima en el paquete, el alta entera se rechaza y la prima queda en el log", async () => {
    const logs: string[] = [];
    const original = console.log;
    console.log = (line: unknown) => void logs.push(String(line));
    const statuses: number[] = [];
    try {
      const w = await world();
      for (const bad of [
        "https://www.cursor.com/otra/mcp/oauth/callback",
        "cursor://otro.host/oauth/callback",
        "cursor://anysphere.cursor-mcp/oauth/callback?x=1",
        "cursor://anysphere.cursor-mcp/oauth/callback#x",
      ]) {
        statuses.push((await register(w, [...FULL, bad], "Grok")).res.status);
      }
    } finally {
      console.log = original;
    }
    expect(statuses).toEqual([400, 400, 400, 400]);
    const lines = logs.map((l) => JSON.parse(l) as Record<string, string>).filter((l) => l.motivo === "vuelta_no_permitida");
    expect(lines.map((l) => l.resultado)).toEqual([
      "https://www.cursor.com/otra/mcp/oauth/callback",
      "cursor://otro.host/oauth/callback",
      "cursor://anysphere.cursor-mcp/oauth/callback +query",
      "cursor://anysphere.cursor-mcp/oauth/callback",
    ]);
  });

  it("el permiso se pide como Grok, y sin PKCE el error vuelve a cursor:// con su state", async () => {
    const w = await world();
    const { body } = await register(w, FULL, "Grok Bot");
    const ok = await new Browser(w).fetch(authorizeUrl(body.client_id!, "x".repeat(43), "st", { redirect_uri: "https://www.cursor.com/bot/mcp/oauth/callback" }));
    expect(ok.status).toBe(200);
    expect(await ok.text()).toContain('<span class="ai">Grok</span>');

    const res = await w.call(
      `${BASE}/authorize?` +
        new URLSearchParams({ response_type: "code", client_id: body.client_id!, redirect_uri: "cursor://anysphere.cursor-mcp/oauth/callback", state: "s7" }),
    );
    expect(res.status).toBe(302);
    const loc = res.headers.get("Location")!;
    expect(loc.startsWith("cursor://anysphere.cursor-mcp/oauth/callback?")).toBe(true);
    const q = new URL(loc).searchParams;
    expect(q.get("error")).toBe("invalid_request");
    expect(q.get("state")).toBe("s7");
  });
});
