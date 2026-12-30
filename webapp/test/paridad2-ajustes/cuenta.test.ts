/**
 * AJU-06, AJU-22 y AJU-31: eliminar la cuenta, pasar de solo Grupos a Yala completo y cerrar las demás sesiones web, como en el
 * iPhone y con sus confirmaciones. Lo que hace la base al eliminar: `sql/correr.sh`; el gateway: `gateway/test/web.accountDelete.test.ts`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import type { Env } from "../../src/worker/env";
import { ApiError } from "../../src/client/app/api";
import { LANGS } from "../../src/client/i18n";
import { TEXTOS } from "../../src/client/i18n/areas/cuenta-yala";
import { Browser, MemoryKV, TURNSTILE_OK } from "../fakes";
import { abrir, type Nube, type Opciones } from "./nube";

const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const ELIMINAR = "/api/cuenta/eliminar";
const SI = { confirmado: true };

async function conKV(o: Opciones = {}): Promise<{ n: Nube; kv: MemoryKV }> {
  const kv = new MemoryKV();
  return { n: await abrir({ ...o, env: { WEB_KV: kv as unknown as Env["WEB_KV"] } }), kv };
}

/** Ana entra en otro navegador, con la misma nube. */
async function otroNavegador(n: Nube): Promise<Browser> {
  const b = new Browser((n.browser as unknown as { call: (r: Request) => Promise<Response> }).call);
  const start = await b.request("/auth/start", { form: { provider: "google", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location")!);
  const back = new URL(to.searchParams.get("redirect_to")!);
  back.searchParams.set("code", n.supabase.socialCode(n.ana, to.searchParams.get("code_challenge")!));
  await b.request(back.toString());
  return b;
}

describe("eliminar la cuenta", () => {
  it.each(["complete", "groups_only"] as const)("cuenta %s: una sola llamada al gateway, y todas sus sesiones web se cierran", async (kind) => {
    const { n, kv } = await conKV({ kind });
    const otro = await otroNavegador(n);
    expect([kv.sessionCount(), (await otro.request("/api/me")).status]).toEqual([2, 200]);
    expect(await n.pedir(ELIMINAR, SI)).toEqual([200, { estado: "eliminada" }]);
    expect([n.eliminadas.length, n.existe(), kv.sessionCount(), n.browser.jar.has("__Host-yala-web")]).toEqual([1, false, 0, false]);
    expect((await n.browser.request("/api/me")).status).toBe(401);
    expect((await otro.request("/api/me")).status).toBe(401);
  });

  it("sin la confirmación no se pide nada", async () => {
    const n = await abrir();
    for (const cuerpo of [{}, { confirmado: "true" }, { confirmado: 1 }]) expect(await n.pedir(ELIMINAR, cuerpo)).toEqual([400, { error: "entrada", campo: "confirmado" }]);
    expect([n.eliminadas, n.existe()]).toEqual([[], true]);
  });

  it("sin web9_18, con el gateway anterior o sin él: no está disponible y la sesión sigue", async () => {
    for (const o of [{ sin9_18: true }, { gatewayViejo: true }, { env: { GATEWAY_GROUPS_WRITER: undefined } }] satisfies Opciones[]) {
      const n = await abrir(o);
      expect(await n.pedir(ELIMINAR, SI), JSON.stringify(o)).toEqual([409, { error: "escritura_apagada" }]);
      expect([n.existe(), (await n.leer("/api/me"))[0]]).toEqual([true, 200]);
    }
  });

  it("si un iPhone está pasando los datos, se rechaza y se pide esperar", async () => {
    const n = await abrir();
    n.alEliminar(() => ({ ok: false, error: "conflict" }));
    const [status, body] = await n.pedir(ELIMINAR, SI);
    expect([status, body.error, n.existe(), (await n.leer("/api/me"))[0]]).toEqual([409, "conflicto", true, 200]);
  });

  it("si la respuesta se pierde, manda lo que pasó con la cuenta", async () => {
    const hecha = await abrir();
    hecha.alEliminar(() => {
      hecha.borrarCuenta();
      throw new Error("Network connection lost.");
    });
    expect(await hecha.pedir(ELIMINAR, SI)).toEqual([200, { estado: "eliminada" }]);
    const intacta = await abrir();
    intacta.alEliminar(() => {
      throw new Error("Network connection lost.");
    });
    expect((await intacta.pedir(ELIMINAR, SI))[0]).toBe(503);
    expect((await intacta.leer("/api/me"))[0]).toBe(200);
  });

  it("un permiso de antes se renueva una vez y se repite", async () => {
    const n = await abrir();
    let veces = 0;
    n.alEliminar(() => (veces++ === 0 ? { ok: false, error: "role" } : (n.borrarCuenta(), { ok: true, status: "applied" })));
    expect((await n.pedir(ELIMINAR, SI))[0]).toBe(200);
    expect([n.eliminadas.length, new Set(n.eliminadas).size]).toEqual([2, 2]);
  });

  it("avisa de lo pendiente en grupos y dice por qué no se pudo", async () => {
    const { haySaldos, falloAlEliminar } = await cargar("CuentaYala.tsx");
    const g = (estado: string, activas: unknown[] = []) => ({ grupos: [{ banda: { estado }, personas: [] }], personas: { activas, liquidadas: [], conArchivados: false } });
    expect([haySaldos(g("settled")), haySaldos(g("iOwe")), haySaldos(g("theyOweMe")), haySaldos(g("settled", [{}]))]).toEqual([false, true, true, true]);
    const es = TEXTOS.es;
    expect([new ApiError(409, { error: "escritura_apagada" }), new ApiError(409, { error: "conflicto" }), new ApiError(503, {})].map(falloAlEliminar)).toEqual([es.eliApagado, es.eliOcupado, es.eliFallo]);
  });
});

describe("de solo Grupos a Yala completo", () => {
  it("abre el alta de siempre y, al terminar, el Panel", async () => {
    const { n, kv } = await conKV({ kind: "groups_only", proveedor: "apple" });
    expect((await n.leer("/api/me"))[1]).toMatchObject({ soloGrupos: true });
    expect((await n.leer("/api/panel"))[0]).toBe(409);
    expect(await n.pedir("/api/cuenta/activar-completo", {})).toEqual([200, { estado: "alta" }]);
    expect((await n.leer("/api/me"))[1]).toMatchObject({ soloGrupos: true, alta: true });
    // Hasta aquí nada tocó la cuenta.
    expect([n.ana.kind, n.llamadas.map((l) => l.fn)]).toEqual(["groups_only", ["web_onboarding_state"]]);

    expect((await n.pedir("/api/onboarding/activar", {}))[0]).toBe(200);
    expect(n.llamadas.at(-1)).toMatchObject({ fn: "web_activate_cloud_account", args: { p_provider: "apple" } });
    expect((await n.leer("/api/me"))[1]).toMatchObject({ soloGrupos: false, alta: true });
    expect((await n.pedir("/api/cuenta/seguir-en-grupos", {}))[0]).toBe(409);
    const alta = { divisa: "PEN", cuentas: [{ nombre: "BCP", tipo: "General", saldo: 100 }], categorias: true, idioma: "es", zona: "America/Lima" };
    expect((await n.pedir("/api/onboarding/completar", alta))[0]).toBe(201);
    const me = (await n.leer("/api/me"))[1];
    expect([me.soloGrupos, me.alta, kv.data.has(`alta:${n.ana.id}`)]).toEqual([false, undefined, false]);
    expect((await n.leer("/api/panel"))[0]).toBe(200);
  });

  it("«Ahora no» devuelve a Grupos sin haber creado nada", async () => {
    const n = await abrir({ kind: "groups_only" });
    await n.pedir("/api/cuenta/activar-completo", {});
    expect(await n.pedir("/api/cuenta/seguir-en-grupos", {})).toEqual([200, { estado: "grupos" }]);
    const me = (await n.leer("/api/me"))[1];
    expect([me.soloGrupos, me.alta, n.ana.kind]).toEqual([true, undefined, "groups_only"]);
  });

  it("si la cuenta ya se completó en otro aparato, entra directo", async () => {
    const n = await abrir({ kind: "groups_only" });
    n.ana.kind = "complete";
    expect(await n.pedir("/api/cuenta/activar-completo", {})).toEqual([200, { estado: "completa" }]);
    expect((await n.leer("/api/panel"))[0]).toBe(200);
  });

  it("sin web7_05 no está disponible y sigue en Grupos", async () => {
    const n = await abrir({ kind: "groups_only" });
    n.forzar("web_onboarding_state", () => Response.json({ code: "PGRST202" }, { status: 404 }));
    expect(await n.pedir("/api/cuenta/activar-completo", {})).toEqual([409, { error: "escritura_apagada" }]);
    expect((await n.leer("/api/me"))[1].alta).toBeUndefined();
  });

  it("avisa a quien ya lleva sus finanzas en un iPhone con iCloud, con los nombres de la app en cada idioma", () => {
    for (const { code } of LANGS) {
      const app = readFileSync(new URL(`../../../Yala/Resources/${code}.lproj/Localizable.strings`, import.meta.url), "utf8");
      const de = (k: string) => new RegExp(`^"${k.replace(/\./g, "\\.")}"\\s*=\\s*"(.*)";`, "m").exec(app)![1]!;
      expect(TEXTOS[code].actICloud, code).toContain(de("storage.title"));
      expect(TEXTOS[code].actICloud, code).toContain(de("storage.migrate.title"));
    }
  });
});

describe("cerrar las demás sesiones web", () => {
  it("el botón pregunta y solo «Cerrar las demás» las cierra", () => {
    const src = readFileSync(new URL("Configurar.tsx", APP), "utf8");
    // La única llamada que cierra todas está dentro de la respuesta afirmativa de la pregunta.
    expect(src.match(/close\(null\)/g)).toHaveLength(1);
    expect(src).toMatch(/<PreguntaCerrarDemas[\s\S]{0,200}onSi=\{\(\) => \{[\s\S]{0,80}close\(null\)/);
    expect(src).toMatch(/onClick=\{\(\) => setPreguntaCerrar\(true\)\}>\s*\{t\.app\.cerrarLasDemas\}/);
  });

  it("al confirmar se cierran las otras y esta sigue", async () => {
    const n = await abrir();
    const otro = await otroNavegador(n);
    expect(await n.pedir("/api/sesiones/cerrar-otras", {})).toEqual([200, { cerradas: 1 }]);
    expect([(await otro.request("/api/me")).status, (await n.leer("/api/me"))[0]]).toEqual([401, 200]);
  });
});
