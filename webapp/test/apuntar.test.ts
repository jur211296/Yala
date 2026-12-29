/**
 * Lote 18 de la auditoría del 16-dic-2026: «Nuevo registro» más rápido. El cálculo en el monto, las descripciones
 * sugeridas (los casos de `YalaTests/DescriptionSuggestionLogicTests.swift`, con los mismos resultados), el buscador de
 * categorías, los días a un toque, las 54 divisas, el cupo de 30 al día con el día de la persona y la forma del borrador.
 */
import { describe, expect, it } from "vitest";
import { BASE, world, type Browser, type World } from "./fakes";
import { evaluarImporte, importeDeLaCuenta, importeValido } from "../src/client/app/importe";
import { indice, normalizar, sugerir, type FilaParaSugerir } from "../src/client/app/apuntar/sugerencias";
import { diaDelCupo, WEB_DRAFTS_PER_DAY } from "../src/worker/drafts";

const CARPETA = new URL("../src/client/app/", import.meta.url);

/** Con JSX: se cargan por su dirección, como `Hoja.tsx` en `hoja.test.ts`. */
async function apuntar() {
  return (await import(/* @vite-ignore */ new URL("Apuntar.tsx", CARPETA).href)) as { haceDias: (n: number, desde?: Date) => string; DIVISAS: readonly string[] };
}
async function selector() {
  return (await import(/* @vite-ignore */ new URL("apuntar/SelectorCategoria.tsx", CARPETA).href)) as {
    opcionesDe: (g: unknown[]) => { id: string; nombre: string; grupo: string; icono: string | null; color: string | null }[];
    filtrar: <T extends { nombre: string; grupo: string }>(o: T[], q: string) => T[];
  };
}

// ─── Sumar y restar en el monto ────────────────────────────────────────────────────────────────────────────────

describe("el monto suma y resta", () => {
  it("«12+8,50» son 20,50, y se escribe con las reglas de siempre en cada término", () => {
    expect(evaluarImporte("12+8,50")).toEqual({ valor: 20.5, cuenta: true });
    expect(evaluarImporte("100 - 15")).toEqual({ valor: 85, cuenta: true });
    expect(evaluarImporte("1.234,50+10")).toEqual({ valor: 1244.5, cuenta: true });
    expect(evaluarImporte("0,10+0,20")).toEqual({ valor: 0.3, cuenta: true });
    expect(evaluarImporte("50−20")).toEqual({ valor: 30, cuenta: true });
    expect(importeDeLaCuenta("12+8,50")).toBe(20.5);
  });

  it("sin signos es un importe normal, igual que antes", () => {
    expect(evaluarImporte("25")).toEqual({ valor: 25, cuenta: false });
    for (const x of ["25", "1.234,50", "S/ 20", "0,125", "", "abc"]) expect(importeDeLaCuenta(x)).toBe(importeValido(x));
  });

  it("un signo al final no rompe lo escrito: se lee lo de delante", () => {
    expect(evaluarImporte("12+")).toEqual({ valor: 12, cuenta: true });
    expect(importeDeLaCuenta("12+")).toBe(12);
  });

  it("no se guarda lo que no se entiende, lo que no llega a cero ni un término con tres decimales", () => {
    for (const x of ["-20", "5+-3", "5++3", "5*3", "10-10", "10-20", "0,125+1", "12+abc"]) expect(importeDeLaCuenta(x)).toBeNull();
  });
});

// ─── Descripciones que ya usaste ───────────────────────────────────────────────────────────────────────────────

const dia = (n: number) => new Date(Date.UTC(2026, 5, 1 + n)).toISOString();
const fila = (nota: string, n: number, ingreso = false, extra: Partial<FilaParaSugerir> = {}): FilaParaSugerir => ({
  nota,
  fecha: dia(n),
  tipo: ingreso ? "ingreso" : "gasto",
  subcategoria_id: null,
  cuenta_id: null,
  ...extra,
});
/** El índice de `DescriptionSuggestionLogicTests.swift`. */
const IDX = indice([
  fila("Uber", 1),
  fila("uber", 2),
  fila("Uber", 3),
  fila("Uber Eats", 10),
  fila("Supermercado Plaza Vea", 4),
  fila("Café con Ana", 5),
  fila("Café con Ana", 6),
  fila("Cafetería", 9),
  fila("Sueldo", 7, true),
  fila("Sueldo", 8, true),
  fila("  ", 1),
]);
const sug = (q: string, ingreso = false) => sugerir(q, ingreso, IDX).map((s) => s.texto);

describe("descripciones sugeridas: los casos de la app", () => {
  it("una letra no sugiere nada; dos sí", () => {
    expect(sug("u")).toEqual([]);
    expect(sug("ub")).toEqual(["Uber", "Uber Eats"]);
  });
  it("propone la grafía más usada, sin repetir por mayúsculas", () => {
    expect(sug("UB")[0]).toBe("Uber");
    expect(sug("ub").filter((x) => x.toLowerCase() === "uber").length).toBe(1);
  });
  it("sin tildes ni mayúsculas: «cafe» encuentra «Café con Ana»", () => {
    expect(sug("cafe")).toEqual(["Café con Ana", "Cafetería"]);
  });
  it("lo más usado va primero; a igualdad, lo más reciente", () => {
    expect(sug("caf")).toEqual(["Café con Ana", "Cafetería"]);
    expect(sug("ube")).toEqual(["Uber", "Uber Eats"]);
  });
  it("empieza por una palabra antes que contener", () => {
    expect(sug("plaza")).toEqual(["Supermercado Plaza Vea"]);
    expect(sug("erca")).toEqual(["Supermercado Plaza Vea"]);
  });
  it("lo ya escrito igual no se repite", () => {
    expect(sug("uber")).toEqual(["Uber Eats"]);
    expect(sug("Uber Eats")).toEqual([]);
  });
  it("cada lado con lo suyo: un ingreso no sugiere gastos", () => {
    expect(sug("su", true)).toEqual(["Sueldo"]);
    expect(sug("su", false)).toEqual(["Supermercado Plaza Vea"]);
  });
  it("como mucho cinco", () => {
    const idx = indice([0, 1, 2, 3, 4, 5, 6, 7].map((n) => fila(`Taxi ${n}`, n)));
    expect(sugerir("tax", false, idx).length).toBe(5);
  });
  it("transferencias y ajustes no entran en el índice", () => {
    const idx = indice([fila("Pasaje", 1), { ...fila("Pasar a ahorros", 1), tipo: "transferencia" }, { ...fila("Pasado", 1), tipo: "ajuste_de_saldo" }]);
    expect(sugerir("pas", false, idx).map((s) => s.texto)).toEqual(["Pasaje"]);
  });
});

describe("descripciones sugeridas: lo que añade la web", () => {
  it("cada una trae lo que comparten todos sus registros, dato por dato", () => {
    const idx = indice([
      fila("Uber", 1, false, { subcategoria_id: "sub-taxi", cuenta_id: "cta-vieja" }),
      fila("uber", 5, false, { subcategoria_id: "sub-taxi", cuenta_id: "cta-bcp" }),
      fila("Uber", 3, false, { subcategoria_id: "sub-taxi", cuenta_id: "cta-otra" }),
    ]);
    const [s] = sugerir("ub", false, idx);
    expect(s).toMatchObject({ texto: "Uber", usos: 3, subcategoria: "sub-taxi", cuenta: null, etiquetas: null });
  });
  it("compara sin tildes, mayúsculas ni espacios de más", () => {
    expect(normalizar("  Café   CON  Ána ")).toBe("cafe con ana");
  });
});

// ─── Selector de categoría, días y divisas ─────────────────────────────────────────────────────────────────────

describe("el selector de categoría", () => {
  const grupos = [
    {
      id: "c1",
      nombre: "Comida",
      es_ingreso: false,
      oculta: false,
      icono: "fork.knife",
      color: "#FF9500",
      subcategorias: [
        { id: "s1", nombre: "Restaurantes", oculta: false, icono: null, color: null },
        { id: "s2", nombre: "Supermercado", oculta: false, icono: "cart", color: null },
        { id: "s3", nombre: "Oculta", oculta: true, icono: null, color: null },
      ],
    },
    { id: "c2", nombre: "Transporte", es_ingreso: false, oculta: false, icono: "car", color: "#007AFF", subcategorias: [{ id: "s4", nombre: "Taxi", oculta: false, icono: null, color: null }] },
  ];

  it("enseña las visibles con el ícono de la subcategoría o, sin él, el de su categoría, y el color de la categoría", async () => {
    const { opcionesDe } = await selector();
    expect(opcionesDe(grupos)).toEqual([
      { id: "s1", nombre: "Restaurantes", grupo: "Comida", icono: "fork.knife", color: "#FF9500" },
      { id: "s2", nombre: "Supermercado", grupo: "Comida", icono: "cart", color: "#FF9500" },
      { id: "s4", nombre: "Taxi", grupo: "Transporte", icono: "car", color: "#007AFF" },
    ]);
  });

  it("busca por la subcategoría o por su categoría, sin tildes", async () => {
    const { opcionesDe, filtrar } = await selector();
    const o = opcionesDe(grupos);
    expect(filtrar(o, "SUPER").map((x) => x.id)).toEqual(["s2"]);
    expect(filtrar(o, "transpórte").map((x) => x.id)).toEqual(["s4"]);
    expect(filtrar(o, "")).toHaveLength(3);
    expect(filtrar(o, "zzz")).toEqual([]);
  });
});

describe("días a un toque y divisas", () => {
  it("Hoy, Ayer y Anteayer son días del calendario, también al cambiar de mes o de año", async () => {
    const { haceDias } = await apuntar();
    expect([0, 1, 2].map((n) => haceDias(n, new Date(2027, 0, 1, 10)))).toEqual(["2027-01-01", "2026-12-31", "2026-12-30"]);
    expect([0, 1, 2].map((n) => haceDias(n, new Date(2026, 2, 1, 0, 30)))).toEqual(["2026-03-01", "2026-02-28", "2026-02-27"]);
  });

  it("se elige entre las 54 divisas de la app, las mismas que acepta el borrador", async () => {
    const { DIVISAS } = await apuntar();
    expect(DIVISAS).toHaveLength(54);
    expect(DIVISAS.slice(0, 2)).toEqual(["USD", "PEN"]);
    expect(new Set(DIVISAS).size).toBe(54);
  });
});

// ─── El servidor: el cupo con el día de la persona y la forma del borrador ─────────────────────────────────────

const ACC = "11111111-1111-4111-8111-111111111111";
const SUB = "44444444-4444-4444-8444-444444444444";

async function postJson(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

const draft = (over: Record<string, unknown> = {}) => ({
  tipo: "gasto",
  importe: 25,
  divisa: "PEN",
  descripcion: "Almuerzo",
  fecha: "2027-01-15",
  cuenta: ACC,
  subcategoria: SUB,
  ...over,
});

async function conZona(tz: string | null): Promise<World> {
  const w = await world();
  const ana = w.supabase.addUser({ email: "ana@yala.test" });
  if (tz) w.supabase.seed("user_preferences", ana, [{ key: "timeZoneIdentifier", value: tz }]);
  await w.socialLogin(ana);
  return w;
}

const enUtc = (iso: string) => Date.parse(iso) / 1000;

describe(`el cupo de ${WEB_DRAFTS_PER_DAY} al día cuenta con el día de la persona`, () => {
  it("en Lima: el 30 entra, el 31 no, y a las 7 p. m. (medianoche UTC) sigue sin entrar; a medianoche de Lima, sí", async () => {
    const w = await conZona("America/Lima");
    w.clock.now = enUtc("2027-01-15T23:30:00Z"); // 6:30 p. m. en Lima
    for (let i = 0; i < WEB_DRAFTS_PER_DAY; i++) expect((await postJson(w.browser, "/api/borradores", draft())).status).toBe(201);
    const over = await postJson(w.browser, "/api/borradores", draft());
    expect(over.status).toBe(429);
    expect(await over.json()).toEqual({ error: "tope_diario", tope: WEB_DRAFTS_PER_DAY });

    w.clock.now = enUtc("2027-01-16T00:30:00Z"); // 7:30 p. m. en Lima: ya es otro día en UTC, no en Lima
    expect((await postJson(w.browser, "/api/borradores", draft())).status).toBe(429);

    w.clock.now = enUtc("2027-01-16T05:01:00Z"); // 12:01 a. m. en Lima
    expect((await postJson(w.browser, "/api/borradores", draft({ fecha: "2027-01-16" }))).status).toBe(201);
  });

  it("usa la zona que subió el iPhone, no la de por defecto: en Madrid el día cambia antes que en UTC", async () => {
    const w = await conZona("Europe/Madrid");
    w.clock.now = enUtc("2027-01-15T22:30:00Z"); // 11:30 p. m. en Madrid
    for (let i = 0; i < WEB_DRAFTS_PER_DAY; i++) expect((await postJson(w.browser, "/api/borradores", draft())).status).toBe(201);
    expect((await postJson(w.browser, "/api/borradores", draft())).status).toBe(429);
    w.clock.now = enUtc("2027-01-15T23:30:00Z"); // 12:30 a. m. del 16 en Madrid, aún el 15 en UTC
    expect((await postJson(w.browser, "/api/borradores", draft({ fecha: "2027-01-16" }))).status).toBe(201);
  });

  it("sin zona guardada, la de por defecto del Worker (Lima)", async () => {
    const w = await conZona(null);
    w.clock.now = enUtc("2027-01-15T23:30:00Z");
    for (let i = 0; i < WEB_DRAFTS_PER_DAY; i++) expect((await postJson(w.browser, "/api/borradores", draft())).status).toBe(201);
    w.clock.now = enUtc("2027-01-16T00:30:00Z");
    expect((await postJson(w.browser, "/api/borradores", draft())).status).toBe(429);
  });

  it("el día del cupo es el de la zona, y con una zona que no existe, el de UTC", () => {
    const ms = Date.parse("2027-01-16T00:30:00Z");
    expect(diaDelCupo(ms, "America/Lima")).toBe("2027-01-15");
    expect(diaDelCupo(ms, "Asia/Tokyo")).toBe("2027-01-16");
    expect(diaDelCupo(ms, "No/Existe")).toBe("2027-01-16");
  });
});

describe("el borrador que llega al iPhone tiene la misma forma", () => {
  it("con otra divisa que la de su cuenta, solo cambia `currency`: ni un campo más", async () => {
    const w = await conZona("America/Lima");
    w.clock.now = enUtc("2027-01-15T15:00:00Z");
    expect((await postJson(w.browser, "/api/borradores", draft({ divisa: "USD", importe: 20.5 }))).status).toBe(201);
    expect(w.d1.rows()[0]!.payload).toEqual({
      kind: "expense",
      amount: 20.5,
      currency: "USD",
      merchant: "Almuerzo",
      date: "2027-01-15",
      bank: null,
      account_last4: null,
      source: "web",
      account_ref: ACC,
      subcategory_ref: SUB,
    });
  });
});
