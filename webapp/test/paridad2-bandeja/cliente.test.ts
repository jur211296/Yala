/** La Bandeja en la página (YAL-852): qué se manda, qué falta, qué se ofrece y los textos de la app. */
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { afterEach, describe, expect, it, vi } from "vitest";
import { quitarElPendiente } from "../../src/client/app/compartirMotor";
import { aprobacionDe, completos, faltaAhora, sePuedeCompartir, transferenciaDe } from "../../src/client/app/bandejaMotor";
import { CLAVES, TEXTOS } from "../../src/client/i18n/areas/bandeja-grupos";
import type { Borrador } from "../../src/worker/lecturas/bandeja";

const HOY = "2026-12-29";
const b = (o: Partial<Borrador> = {}) =>
  ({ sync_id: "a", note: "Cena", amount: -500, date: "2026-12-28T12:00:00Z", dia: "2026-12-28", account_ref: "bcp", subcategory_ref: "sub", tag_refs: ["T1"], falta: [], estado: null, esDeGrupo: false, unidoCon: null, yaRegistrado: null, enlazado: false, sePuede: true, pago: null, archivo: null, source_type_raw: "applePay", ...o }) as unknown as Borrador;
const cats = [{ id: "c", nombre: "Comida", es_ingreso: false, oculta: false, subcategorias: [{ id: "sub", nombre: "Restaurantes", oculta: false }] }] as never;
const cuentas = [{ id: "bcp", nombre: "BCP", archivada: false }, { id: "aho", nombre: "Ahorros", archivada: false }] as never;

describe("lo que se manda", () => {
  it("etiquetas y necesidad, solo si se tocaron", () => {
    expect(aprobacionDe(b(), undefined, cats, HOY)).toEqual({ tipo: "gasto", importe: 500, cuenta: "bcp", subcategoria: "sub", fecha: "2026-12-28" });
    expect(aprobacionDe(b(), { etiquetas: [], necesidad: "esencial" }, cats, HOY)).toMatchObject({ etiquetas: [], necesidad: "esencial" });
    expect(aprobacionDe(b(), { etiquetas: ["t1"] }, cats, HOY)).not.toHaveProperty("etiquetas");
  });

  it("transferencia: un cargo sale de su cuenta y un abono entra en ella", () => {
    const ed = { tipo: "transferencia", sub: "", enfrente: "aho" } as const;
    expect(transferenciaDe(b(), ed, HOY)).toEqual({ importe: 500, cuenta: "bcp", cuenta_destino: "aho", fecha: "2026-12-28" });
    expect(transferenciaDe(b({ amount: 500 }), ed, HOY)).toMatchObject({ cuenta: "aho", cuenta_destino: "bcp" });
    expect(transferenciaDe(b(), { ...ed, enfrente: "" }, HOY)).toBeNull();
    expect(aprobacionDe(b(), ed, cats, HOY)).toBeNull();
  });

  it("a una transferencia no le falta categoría, sino la otra cuenta; y no entra en «Guardar los completos»", () => {
    expect(faltaAhora(b({ falta: ["categoria"] }), { tipo: "transferencia", sub: "" }, cats, HOY)).toEqual(["cuenta"]);
    const ed = { tipo: "transferencia", sub: "", enfrente: "aho" } as const;
    expect(faltaAhora(b({ falta: ["categoria"] }), ed, cats, HOY)).toEqual([]);
    expect(completos([b()], { a: ed }, cats, cuentas, HOY)).toEqual([]);
    expect(completos([b()], {}, cats, cuentas, HOY)).toHaveLength(1);
  });

  it("«Compartido»: un gasto que no vino de un grupo ni de un pago planificado", () => {
    expect(sePuedeCompartir(b(), "gasto")).toBe(true);
    expect(sePuedeCompartir(b(), "ingreso")).toBe(false);
    expect(sePuedeCompartir(b({ esDeGrupo: true }), "gasto")).toBe(false);
    expect(sePuedeCompartir(b({ source_type_raw: "bankStatement" }), "gasto")).toBe(false);
  });
});

describe("el gasto ya está en el grupo y falta quitar el pendiente", () => {
  afterEach(() => vi.unstubAllGlobals());
  const contestar = (...estados: [number, unknown][]) => {
    const pedidos: unknown[] = [];
    vi.stubGlobal("fetch", async (_u: string, init: RequestInit) => {
      pedidos.push(JSON.parse(String(init.body)));
      const [status, body] = estados[Math.min(pedidos.length, estados.length) - 1]!;
      return Response.json(body, { status });
    });
    return pedidos;
  };
  const ya = async () => undefined;
  it("un fallo de red se reintenta con el mismo gasto", async () => {
    const pedidos = contestar([503, { error: "no_disponible" }], [200, { id: "d" }]);
    expect(await quitarElPendiente("d", "g", "e", ya)).toBe(true);
    expect(pedidos).toEqual([{ id: "d", grupo: "g", gasto: "e" }, { id: "d", grupo: "g", gasto: "e" }]);
  });
  it("a la tercera se dice que sigue ahí; si otro lo resolvió, ya no está", async () => {
    const pedidos = contestar([503, { error: "no_disponible" }]);
    expect(await quitarElPendiente("d", "g", "e", ya)).toBe(false);
    expect(pedidos).toHaveLength(3);
    contestar([409, { error: "conflicto" }]);
    expect(await quitarElPendiente("d", "g", "e", ya)).toBe(true);
  });
});

describe("los textos", () => {
  const RES = new URL("../../../Yala/Resources/", import.meta.url);
  const deLaApp = (idioma: string) => {
    const dir = new URL(`${idioma}.lproj/`, RES);
    const out = new Map<string, string>();
    if (!existsSync(dir)) return out;
    for (const f of readdirSync(dir).filter((x) => x.endsWith(".strings")))
      for (const m of readFileSync(new URL(f, dir), "utf8").matchAll(/^\s*"([^"]+)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;/gm)) out.set(m[1]!, m[2]!.replace(/\\"/g, '"').replace(/\\'/g, "'"));
    return out;
  };
  it.each(Object.keys(TEXTOS))("%s: los de la app, con sus huecos en orden", (idioma) => {
    const app = deLaApp(idioma);
    const base = deLaApp(idioma.split("-")[0]!);
    const textos = TEXTOS[idioma as keyof typeof TEXTOS] as unknown as Record<string, string | ((...a: string[]) => string)>;
    for (const [k, clave] of Object.entries(CLAVES)) {
      const suyo = app.get(clave) ?? base.get(clave);
      expect(suyo, `${idioma} ${clave}`).toBeDefined();
      let n = 0;
      const huecos = suyo!.replace(/%(?:(\d)\$)?@/g, (_x, i) => `<${i ?? ++n}>`);
      const mio = textos[k]!;
      expect(typeof mio === "string" ? mio : mio("<1>", "<2>", "<3>", "<4>", "<5>", "<6>"), `${idioma} ${clave}`).toBe(huecos);
    }
  });
});
