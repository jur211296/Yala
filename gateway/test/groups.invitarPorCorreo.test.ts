/**
 * `POST /groups/invite-email` (YAL-40, opción B). Unit OFFLINE: `verifyUserToken` mockeado, PostgREST y el proveedor de
 * correo de mentira, y el `RateLimiter` de verdad sobre un almacén en memoria. Ningún correo sale de aquí.
 */
import { readFileSync } from "node:fs";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { RateLimiter } from "../src/rate_limiter";
import { componerCorreo, idiomaDePlantilla, nombreSeguro, TEXTOS } from "../src/groups/invitarPorCorreo/plantilla";
import { leerCorreos, normalizarCorreo } from "../src/groups/invitarPorCorreo/correos";
import { invitarPorCorreoEncendido } from "../src/groups/invitarPorCorreo/envio";

const SUB = "11111111-2222-3333-4444-555555555555";
const VALID = "valid-user-jwt";
const GID = "SplitGroup-prueba-0001";
const TOKEN = "0123456789abcdef0123456789abcdef";

vi.mock("../src/sync/userauth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../src/sync/userauth")>();
  return {
    ...actual,
    verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === VALID ? { sub: SUB, token } : null)),
  };
});

const { default: app } = await import("../src/index");

const NOOP_CTX = { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext;

function limitador() {
  const cubos = new Map<string, RateLimiter>();
  return {
    cubos,
    idFromName: (n: string) => n,
    get(n: string) {
      let l = cubos.get(n);
      if (!l) {
        const m = new Map<string, unknown>();
        const storage = {
          get: async (k: string) => structuredClone(m.get(k)),
          put: async (k: string, v: unknown) => void m.set(k, structuredClone(v)),
          deleteAll: async () => m.clear(),
        };
        l = new RateLimiter({ storage } as unknown as DurableObjectState, {} as Env);
        cubos.set(n, l);
      }
      const actual = l;
      return { fetch: (url: string, init: RequestInit) => actual.fetch(new Request(url, init)) };
    },
  };
}

interface Correo { to: string; from: { email: string; name: string }; subject: string; text: string; html: string }

function montar(extra: Record<string, unknown> = {}, falla: (to: string) => boolean = () => false) {
  const enviados: Correo[] = [];
  const env = {
    ENVIRONMENT: "staging",
    ENFORCE: "observe",
    SUPABASE_URL: "https://invitar-unit.local",
    SUPABASE_ANON_KEY: "anon",
    GROUPS_BACKEND_ROLLOUT_PERCENT: "100",
    GROUPS_ENC_KEY: "enc-key-unit-0123456789",
    RATE_LIMITER: limitador(),
    INVITE_EMAIL_MODE: "cloudflare",
    INVITE_EMAIL_FROM: "invitaciones@staging.example",
    INVITE_EMAIL: {
      async send(m: Correo) {
        if (falla(m.to)) throw Object.assign(new Error("no"), { code: "E_DELIVERY_FAILED" });
        enviados.push(m);
        return { messageId: "x" };
      },
    },
    ...extra,
  } as unknown as Env;
  return { env, enviados };
}

interface Base { role?: string; membersCanInvite?: boolean; miembro?: boolean; grupo?: string; quien?: string; rpc?: Response }

/** PostgREST de mentira. Devuelve los RPC llamados, con sus argumentos. */
function postgrest(b: Base = {}) {
  const llamadas: { fn: string; args: Record<string, unknown> }[] = [];
  vi.stubGlobal("fetch", vi.fn(async (input: unknown, init?: RequestInit) => {
    const url = String(input);
    const fn = url.split("/rest/v1/rpc/")[1] ?? url;
    llamadas.push({ fn, args: JSON.parse(String(init?.body ?? "{}")) });
    const dentro = b.miembro !== false;
    if (fn === "groups_pull_rows_split_groups") {
      return Response.json(dentro ? [{ group_id: GID, name: b.grupo ?? "Viaje a Cusco", icon_name: "airplane", color_hex: "#5B5EE4", members_can_invite: b.membersCanInvite ?? false }] : []);
    }
    if (fn === "groups_pull_rows_group_members") {
      return Response.json(dentro ? [{ group_id: GID, member_key: "k1", user_id: SUB, status: "active", role: b.role ?? "admin", display_name: b.quien ?? "Jürgen" }] : []);
    }
    if (fn === "create_group_invite") return b.rpc ?? Response.json(TOKEN);
    throw new Error(`llamada inesperada: ${url}`);
  }));
  return llamadas;
}

async function invitar(env: Env, emails: unknown, language: unknown = "es", auth: string | null = VALID): Promise<Response> {
  return await app.fetch(
    new Request("https://gw.local/groups/invite-email", {
      method: "POST",
      headers: { "Content-Type": "application/json", ...(auth ? { Authorization: `Bearer ${auth}` } : {}) },
      body: JSON.stringify({ group_id: GID, emails, language }),
    }), env, NOOP_CTX);
}
const tipo = async (r: Response) => ((await r.json()) as { error: { type: string } }).error.type;
const correos = (n: number, desde = 0) => Array.from({ length: n }, (_, i) => `prueba-${desde + i}@staging.example`);

afterEach(() => { vi.unstubAllGlobals(); vi.restoreAllMocks(); });

describe("enviar", () => {
  it("manda un correo por persona con quién invita, el grupo y el enlace de siempre", async () => {
    const rpcs = postgrest();
    const { env, enviados } = montar();
    const res = await invitar(env, ["Ana@Staging.example", "luis@staging.example"]);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ sent: ["ana@staging.example", "luis@staging.example"], failed: [] });
    expect(enviados.map((m) => m.to)).toEqual(["ana@staging.example", "luis@staging.example"]);
    expect(enviados[0]!.subject).toBe("Jürgen te invita a «Viaje a Cusco» en Yala");
    expect(enviados[0]!.from).toEqual({ email: "invitaciones@staging.example", name: "Yala" });
    const enlace = new URL(enviados[0]!.text.match(/https:\S+/)![0]);
    expect(enlace.origin + enlace.pathname).toBe("https://yala-app.pe/invite");
    expect(enlace.searchParams.get("g")).toBe(GID);
    expect(enlace.searchParams.get("t")).toBe(TOKEN);
    // Nadie ve a quién más se invitó.
    expect(enviados[0]!.text + enviados[0]!.html).not.toContain("luis@");
    // Un solo enlace por petición, de 7 días.
    const acunados = rpcs.filter((r) => r.fn === "create_group_invite");
    expect(acunados.map((r) => r.args)).toEqual([{ p_group_id: GID, p_ttl_seconds: 604800 }]);
  });

  it("los repetidos cuentan y salen una vez", async () => {
    postgrest();
    const { env, enviados } = montar();
    await invitar(env, ["ana@staging.example", " ANA@staging.example "]);
    expect(enviados).toHaveLength(1);
  });

  it("el idioma de la plantilla es el que manda la app", async () => {
    postgrest();
    const { env, enviados } = montar();
    await invitar(env, correos(1), "de");
    await invitar(env, correos(1), "pt-BR");
    await invitar(env, correos(1), "xx");
    expect(enviados.map((m) => m.subject)).toEqual([
      "Jürgen lädt dich zu „Viaje a Cusco“ in Yala ein",
      "Jürgen convidou você para “Viaje a Cusco” no Yala",
      "Jürgen invited you to “Viaje a Cusco” on Yala",
    ]);
  });
});

describe("tope de 20 al día por cuenta", () => {
  it("el 20 sale y el 21 se rechaza, también en observe", async () => {
    postgrest();
    const { env, enviados } = montar();
    for (let i = 0; i < 20; i++) expect((await invitar(env, correos(1, i))).status).toBe(200);
    const res = await invitar(env, correos(1, 20));
    expect(res.status).toBe(429);
    expect(res.headers.get("X-Yala-Remaining")).toBe("0");
    expect(await tipo(res)).toBe("yala_quota_daily");
    expect(enviados).toHaveLength(20);
  });

  it("si no caben todos no sale ninguno, dice cuántos caben y no gasta", async () => {
    const rpcs = postgrest();
    const { env, enviados } = montar();
    await invitar(env, correos(18));
    const res = await invitar(env, correos(3, 18));
    expect(res.status).toBe(429);
    expect(res.headers.get("X-Yala-Remaining")).toBe("2");
    expect(enviados).toHaveLength(18);
    expect(rpcs.filter((r) => r.fn === "create_group_invite")).toHaveLength(1);
    expect((await invitar(env, correos(2, 18))).status).toBe(200);
  });

  it("cuenta por cuenta: el cubo es el que se olvida al borrarla", async () => {
    postgrest();
    const { env } = montar();
    await invitar(env, correos(1));
    expect([...(env.RATE_LIMITER as unknown as ReturnType<typeof limitador>).cubos.keys()]).toEqual([`sub:${SUB}`]);
  });

  it("lo que el proveedor no acepta vuelve como fallido y no gasta cupo", async () => {
    postgrest();
    const { env, enviados } = montar({}, (to) => to.startsWith("malo"));
    const res = await invitar(env, ["malo@staging.example", ...correos(19)]);
    expect(await res.json()).toEqual({ sent: correos(19), failed: ["malo@staging.example"] });
    expect((await invitar(env, correos(1, 50))).status).toBe(200);
    expect((await invitar(env, correos(1, 51))).status).toBe(429);
    expect(enviados).toHaveLength(20);
  });

  it("si no sale ninguno es 502 y el cupo queda entero", async () => {
    postgrest();
    let caido = true;
    const { env } = montar({}, () => caido);
    expect((await invitar(env, correos(5))).status).toBe(502);
    caido = false;
    expect((await invitar(env, correos(20))).status).toBe(200);
  });
});

describe("no revela si un correo tiene cuenta", () => {
  it("nunca se consulta ningún correo: ni en la base ni en los logs, y la respuesta es la misma", async () => {
    const log = vi.spyOn(console, "log").mockImplementation(() => {});
    const rpcs = postgrest();
    const { env } = montar();
    const con = await invitar(env, ["con-cuenta@staging.example"]);
    const sin = await invitar(env, ["sin-cuenta@staging.example"]);
    expect(con.status).toBe(sin.status);
    expect((await con.text()).replace("con-cuenta", "X")).toBe((await sin.text()).replace("sin-cuenta", "X"));
    expect(JSON.stringify(rpcs)).not.toContain("-cuenta");
    expect(JSON.stringify(log.mock.calls)).not.toContain("@");
    expect(JSON.stringify(log.mock.calls)).not.toContain(TOKEN);
  });
});

describe("rechazos", () => {
  it("correo inválido, lista vacía o de más: 400 sin tocar la base", async () => {
    const rpcs = postgrest();
    const { env, enviados } = montar();
    for (const mala of [["no-es-correo"], ["ana@staging.example", "x@"], [], correos(21), "ana@staging.example", [null]]) {
      const res = await invitar(env, mala);
      expect(res.status, JSON.stringify(mala)).toBe(400);
      expect(await tipo(res)).toBe("yala_bad_input");
    }
    expect(rpcs).toHaveLength(0);
    expect(enviados).toHaveLength(0);
  });

  it("sin permiso en el grupo: 403 sin enlace, sin correo y sin gastar cupo", async () => {
    const { env, enviados } = montar();
    for (const b of [{ miembro: false }, { role: "member" }]) {
      const rpcs = postgrest(b);
      const res = await invitar(env, correos(20));
      expect(res.status).toBe(403);
      expect(await tipo(res)).toBe("yala_invite_not_allowed");
      expect(rpcs.some((r) => r.fn === "create_group_invite")).toBe(false);
    }
    expect(enviados).toHaveLength(0);
    postgrest();
    expect((await invitar(env, correos(20))).status).toBe(200);
  });

  it("un miembro invita si el grupo lo deja", async () => {
    postgrest({ role: "member", membersCanInvite: true });
    expect((await invitar(montar().env, correos(1))).status).toBe(200);
  });

  it("si la base rechaza el enlace: 403, sin correo y con el cupo devuelto", async () => {
    postgrest({ rpc: Response.json({ message: "yala_not_authorized" }, { status: 400 }) });
    const { env, enviados } = montar();
    expect((await invitar(env, correos(20))).status).toBe(403);
    expect(enviados).toHaveLength(0);
    postgrest();
    expect((await invitar(env, correos(20))).status).toBe(200);
  });

  it("misma puerta que el resto de Grupos: JWT, App Attest en enforce y kill-switch", async () => {
    postgrest();
    expect((await invitar(montar().env, correos(1), "es", null)).status).toBe(401);
    expect(await tipo(await invitar(montar({ ENFORCE: "enforce" }).env, correos(1)))).toBe("yala_attest_required");
    expect(await tipo(await invitar(montar({ GROUPS_BACKEND_ROLLOUT_PERCENT: "0" }).env, correos(1)))).toBe("yala_groups_disabled");
  });
});

describe("interruptor", () => {
  it("apagado por defecto, sin binding o sin remitente; simulado solo en staging", async () => {
    const on = (e: Record<string, unknown>) => invitarPorCorreoEncendido({ ENVIRONMENT: "staging", ...e } as unknown as Env);
    expect(on({})).toBe(false);
    expect(on({ INVITE_EMAIL_MODE: "off" })).toBe(false);
    expect(on({ INVITE_EMAIL_MODE: "cloudflare" })).toBe(false);
    expect(on({ INVITE_EMAIL_MODE: "cloudflare", INVITE_EMAIL: {} })).toBe(false);
    expect(on({ INVITE_EMAIL_MODE: "simulado" })).toBe(true);
    expect(on({ INVITE_EMAIL_MODE: "simulado", ENVIRONMENT: "production" })).toBe(false);
    postgrest();
    expect(await tipo(await invitar(montar({ INVITE_EMAIL_MODE: undefined }).env, correos(1)))).toBe("yala_feature_off");
  });

  it("simulado contesta como si saliera y no manda nada", async () => {
    postgrest();
    const { env, enviados } = montar({ INVITE_EMAIL_MODE: "simulado" });
    expect(await (await invitar(env, correos(1))).json()).toEqual({ sent: correos(1), failed: [] });
    expect(enviados).toHaveLength(0);
  });

  it("wrangler.toml: simulado en staging, nada en producción", () => {
    const [staging, prod] = readFileSync(new URL("../wrangler.toml", import.meta.url), "utf8").split("[env.production]");
    expect(staging).toMatch(/^INVITE_EMAIL_MODE = "simulado"$/m);
    expect(prod).not.toMatch(/^INVITE_EMAIL/m);
  });
});

describe("plantilla", () => {
  const idiomas = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR", "pt-PT", "zh-Hans"];

  it("está en los 16 idiomas, entera y sin marcas sueltas", () => {
    expect(Object.keys(TEXTOS).sort()).toEqual([...idiomas].sort());
    for (const idioma of idiomas) {
      const c = componerCorreo({ idioma, quien: "Ana", grupo: "Casa", enlace: "https://yala-app.pe/invite?g=1&t=2" });
      expect(c.idioma).toBe(idioma);
      for (const s of [c.asunto, c.texto, c.html]) {
        expect(s, idioma).toContain("Ana");
        expect(s, idioma).toContain("Casa");
        expect(s, idioma).not.toMatch(/\{\w+\}|undefined/);
      }
      expect(c.texto).toContain("https://yala-app.pe/invite?g=1&t=2");
      expect(c.html).toContain('href="https://yala-app.pe/invite?g=1&amp;t=2"');
      expect(c.texto, idioma).toContain("7");
    }
  });

  it("un idioma de la misma familia cae en el suyo; uno desconocido, en inglés", () => {
    expect(idiomaDePlantilla("es-MX")).toBe("es");
    expect(idiomaDePlantilla("PT_br")).toBe("pt-BR");
    expect(idiomaDePlantilla("zh-Hant")).toBe("zh-Hans");
    expect(idiomaDePlantilla("sv")).toBe("en");
    expect(idiomaDePlantilla(undefined)).toBe("en");
  });

  it("un nombre no mete enlaces, HTML, saltos de línea ni texto largo", () => {
    expect(nombreSeguro("Gana en https://evil.com/x\r\nBcc: a@b.co", 60)).toBe("Gana en https evil. com/x Bcc: a b. co");
    expect([...nombreSeguro("🎉".repeat(80), 40)]).toHaveLength(40);
    const c = componerCorreo({ idioma: "es", quien: "<b>Ana</b>$&", grupo: "{quien}", enlace: "https://yala-app.pe/invite" });
    expect(c.html).not.toContain("<b>");
    expect(c.html).toContain("&lt;b&gt;Ana&lt;/b&gt;$&amp;");
    expect(c.asunto).toBe("<b>Ana</b>$& te invita a «{quien}» en Yala");
    expect(componerCorreo({ idioma: "es", quien: " ", grupo: "Casa", enlace: "x" }).asunto).toMatch(/^Alguien te invita/);
  });
});

describe("correos", () => {
  it("acepta los normales y rechaza los que no lo son", () => {
    for (const ok of ["a@b.co", "ana.lopez+yala@sub.gmail.com", "o'neil@x-y.org"]) expect(normalizarCorreo(ok), ok).toBe(ok);
    for (const mal of ["a@b", "a b@c.co", "@c.co", "a@-c.co", ".a@c.co", "a..b@c.co", "a@c.co,b@c.co", "a@c.co\nBcc:x@y.co", `${"a".repeat(65)}@c.co`]) {
      expect(normalizarCorreo(mal), mal).toBeNull();
    }
    expect(leerCorreos(["B@c.co", "b@C.co"])).toEqual(["b@c.co"]);
  });
});
