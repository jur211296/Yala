/**
 * Lote 1 de la auditoría de la web contra la app (16-dic-2026): nada se queda colgado ni enseña cifras viejas.
 *
 * - Los importes: lo que no es un número escrito entero no se guarda como otro.
 * - Manda el último pedido, aunque el primero llegue después (Estadísticas, al cambiar rápido de período).
 * - Cada cuánto se vuelven a pedir los datos al volver a la pestaña.
 * - Los avisos del servidor se reconocen y salen en el idioma de la página.
 * - La Bandeja dice si hay más de los que enseña, la lista de Grupos si se puede escribir, y todas las lecturas están en
 *   `rutas.ts`.
 *
 * Lo que se ve (cada pantalla con su «Reintentar») se recorrió en un navegador: está en el PR.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { world } from "./fakes";
import { importeValido, parseAmount } from "../src/client/app/importe";
import { avisosAlPie, TEXTOS } from "../src/client/i18n/areas/comun";
import { ES } from "../src/client/i18n/es";
import { TOPE as BANDEJA_TOPE } from "../src/worker/lecturas/bandeja";
import { rutaDeLectura } from "../src/worker/rutas";
import { zoneNotice } from "../../shared-core/src/toolCore";

describe("importes", () => {
  it.each<[string, number | null]>([
    ["1.234,50", 1234.5],
    ["1,234.50", 1234.5],
    ["0,125", 0.125],
    ["12.345", 12345],
    ["-20", null],
    ["−20", null],
    ["5+5", null],
    ["12,5", 12.5],
    ["12.50", 12.5],
    [",50", 0.5],
    ["5.", 5],
    ["20", 20],
    ["1.234.567", 1234567],
    ["1,00,000.50", 100000.5],
    ["1 234,50", 1234.5],
    ["1 234,50", 1234.5],
    ["1'234.50", 1234.5],
    ["S/ 20", 20],
    ["S/20.50", 20.5],
    ["US$ 1,200", 1200],
    ["20 €", 20],
    ["20 PEN", 20],
    ["１２.５０", 12.5],
    ["1,2,3", null],
    ["1.234.50", null],
    ["5 5", null],
    ["1e5", null],
    ["10/2", null],
    ["(20)", null],
    ["", null],
    ["abc", null],
    [".", null],
  ])("«%s» se lee %s", (escrito, n) => {
    expect(parseAmount(escrito)).toBe(n);
  });

  it("solo se guarda lo mayor que cero y con dos decimales como mucho", () => {
    expect(["0,125", "-20", "5+5", "0", "0,00", "1234.567"].map(importeValido)).toEqual([null, null, null, null, null, null]);
    expect(["1.234,50", "0,01", "12.345", "19.99", "1.10"].map(importeValido)).toEqual([1234.5, 0.01, 12345, 19.99, 1.1]);
  });
});

/**
 * `Shell.tsx` tiene JSX y esta suite se compila sin él: se carga por su dirección, con los tipos de lo que se usa, y con
 * `React` a la vista (el compilador de las pruebas traduce el JSX a `React.createElement`).
 */
async function shell() {
  (globalThis as { React?: unknown }).React = await import("react");
  const url = new URL("../src/client/app/Shell.tsx", import.meta.url).href;
  return (await import(/* @vite-ignore */ url)) as {
    ultimoPedido: () => <T>(p: Promise<T>, llego: (v: T) => void, fallo: (err: unknown) => void) => () => void;
    tocaRefrescar: (ultimo: number, ahora: number) => boolean;
  };
}
const tras = <T>(ms: number, v: T) => new Promise<T>((r) => setTimeout(() => r(v), ms));

describe("manda el último pedido", () => {
  it("dos períodos seguidos y el primero llega tarde: queda el último", async () => {
    const pedir = (await shell()).ultimoPedido();
    const visto: string[] = [];
    const fallos: unknown[] = [];
    pedir(tras(30, "mes_pasado"), (v) => visto.push(v), (e) => fallos.push(e));
    pedir(tras(5, "anio_actual"), (v) => visto.push(v), (e) => fallos.push(e));
    await tras(60, null);
    expect(visto).toEqual(["anio_actual"]);
    expect(fallos).toEqual([]);
  });

  it("el fallo tardío del primero tampoco tapa la respuesta del último; uno cancelado no llega", async () => {
    const pedir = (await shell()).ultimoPedido();
    const visto: string[] = [];
    pedir(tras(20, null).then(() => Promise.reject(new Error("503"))), () => visto.push("ok"), () => visto.push("fallo"));
    pedir(tras(5, "nuevo"), (v) => visto.push(v), () => visto.push("fallo"));
    await tras(40, null);
    expect(visto).toEqual(["nuevo"]);
    const cancelar = pedir(tras(5, "tarde"), (v) => visto.push(v), () => visto.push("fallo"));
    cancelar();
    await tras(20, null);
    expect(visto).toEqual(["nuevo"]);
  });

  it("las pantallas que cambian de período o de grupo lo usan", () => {
    for (const f of ["Estadisticas", "Registros", "Grupos", "Shell"]) {
      expect(readFileSync(new URL(`../src/client/app/${f}.tsx`, import.meta.url), "utf8"), f).toMatch(/useState\(ultimoPedido\)/);
    }
  });

  it("al volver a la pestaña se piden los datos una vez por minuto como mucho", async () => {
    const { tocaRefrescar } = await shell();
    expect(tocaRefrescar(1_000, 60_999)).toBe(false);
    expect(tocaRefrescar(1_000, 61_000)).toBe(true);
  });
});

describe("los avisos del servidor", () => {
  const c = TEXTOS.es;

  it("los que escribe el núcleo se reconocen; los «aproximado» ya los dice la cifra", () => {
    expect(avisosAlPie(zoneNotice({ tz: "America/Lima", assumed: true }))).toEqual([c.zonaSupuesta("America/Lima")]);
    expect(
      avisosAlPie([
        "Hay más datos de los que esta versión lee de una vez: la cifra puede quedarse corta.",
        "Hay 3 movimientos con fecha posterior a hoy: no están en los saldos, igual que en la app.",
        "No hay divisa preferida guardada; se usa USD, la más frecuente en tus cuentas.",
        "El total es aproximado: alguna divisa se convirtió sin la cotización exacta de hoy. La app lo marca igual, con «≈».",
        "Parte de estas cifras se convirtió sin la cotización exacta de su día: son aproximadas, y la app las marca igual, con «≈».",
        "Algunas divisas no son de las que la app reconoce y su saldo no está en el total.",
        "2 movimiento(s) en una divisa que la app no reconoce no están sumados.",
        "4 movimiento(s) no tienen categoría: cuentan como ingreso o gasto por su signo, como en la app.",
      ]),
    ).toEqual([ES.est.incompleto, c.futuros(3), c.divisaSupuesta("USD"), c.saldoSinConvertir, c.movSinConvertir(2), ES.est.sinCategoriaAviso(4)]);
  });

  it("uno desconocido no se calla, y no se repiten", () => {
    expect(avisosAlPie(["Algo nuevo del núcleo.", "Otra cosa."])).toEqual([c.otroAviso]);
    const corto = "Hay más datos de los que esta versión lee de una vez: la cifra puede quedarse corta.";
    expect(avisosAlPie([corto, corto], true)).toEqual([ES.est.incompleto]);
    expect(avisosAlPie([], false)).toEqual([]);
  });

  it("el núcleo sigue escribiendo lo que aquí se busca", () => {
    const nucleo = ["toolCore.ts", "logic/summary.ts", "logic/budgets.ts"].map((f) => readFileSync(new URL(`../../shared-core/src/${f}`, import.meta.url), "utf8")).join("\n");
    for (const s of ["Hay más datos", "No se indicó zona horaria: se usa ${", "No hay divisa preferida guardada; se usa ${", "con fecha posterior a hoy", "su saldo no está en el total", "no están sumados", "no tienen categoría"]) {
      expect(nucleo, s).toContain(s);
    }
  });
});

describe("el servidor", () => {
  async function dentro(env: Record<string, unknown> = {}) {
    const w = await world(env as Parameters<typeof world>[0]);
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    await w.socialLogin(ana);
    return { w, ana };
  }

  it.each([
    [BANDEJA_TOPE - 1, BANDEJA_TOPE - 1, false],
    [BANDEJA_TOPE, BANDEJA_TOPE, false],
    [BANDEJA_TOPE + 1, BANDEJA_TOPE, true],
  ])("con %i pendientes, la Bandeja enseña %i y «hay más» es %s", async (hay, salen, mas) => {
    const { w, ana } = await dentro();
    w.supabase.seed("inbox_drafts", ana, Array.from({ length: hay }, (_, i) => ({ sync_id: `b${i}`, amount: -1, status_raw: "pending", source_type_raw: "voice" })));
    const body = (await (await w.browser.request("/api/bandeja")).json()) as { pendientes: unknown[]; hayMas: boolean };
    expect([body.pendientes.length, body.hayMas]).toEqual([salen, mas]);
  });

  it("todas las lecturas de la nube están en el registro, y piden la nube completa", () => {
    for (const r of ["panel", "registros", "categorias", "bandeja", "estadisticas", "pagos", "presupuestos"]) {
      expect(rutaDeLectura(`/api/${r}`)?.alcance, r).toBe("completa");
    }
    expect(rutaDeLectura("/api/grupos")).toBeUndefined();
    expect(rutaDeLectura("constructor")).toBeUndefined();
  });

  it.each([true, false])("la lista de Grupos dice si la web puede escribir (%s)", async (puede) => {
    const { w } = await dentro({
      GATEWAY_GROUPS: { snapshot: async () => ({ ok: true, groups: [], truncated: false }) },
      ...(puede ? { GATEWAY_GROUPS_WRITER: {} } : {}),
    });
    const body = (await (await w.browser.request("/api/grupos")).json()) as { grupos: unknown[]; puedeEscribir: boolean };
    expect([body.grupos, body.puedeEscribir]).toEqual([[], puede]);
  });

  it("una ruta que no está en ningún sitio es 404; sin sesión, una que sí está es 401", async () => {
    const { w } = await dentro();
    expect((await w.browser.request("/api/no-existe")).status).toBe(404);
    expect((await (await world()).browser.request("/api/panel")).status).toBe(401);
  });
});
