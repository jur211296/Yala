/**
 * Leer con IA sin perder nada (paridad, YAL-854). Cada bloque lleva el ejemplo de cierre de su diferencia. El último monta el
 * Worker entero con una nube falsa: ahí se fija también que ni el número de cuenta ni las reglas llegan al modelo.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { etiquetasDePropuesta, type AIGatewayBinding, type CatalogoDeCaptura, type RespuestaDeCaptura, type WebChatInput } from "../../src/worker/ia";
import { elegirCuenta, reglaParaRecordar, type CuentaLeible } from "../../src/worker/lecturas/cuentaSola";
import { esRepetido, sinRepetidos, type Comparable } from "../../src/worker/lecturas/repetidosDeCaptura";
import { escribirReglas, REGLAS_MAX, type CuentaConReglas, type Regla } from "../../src/worker/lecturas/reglasCaptura";
import { makeReaderVerifier } from "../../src/worker/verify";
import { alCerrar, borradorDe, cuerpoDeBandeja, recordarEn, type Borrador } from "../../src/client/app/apuntar/propuestas";
import type { Propuesta } from "../../src/client/app/api";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK } from "../fakes";

const EFECTIVO = "11111111-1111-4111-8111-111111111111";
const BCP = "22222222-2222-4222-8222-222222222222";
const DOLARES = "33333333-3333-4333-8333-333333333333";
const VISA = "44444444-4444-4444-8444-444444444444";
const MERCADO = "55555555-5555-4555-8555-555555555555";
const TAXI = "66666666-6666-4666-8666-666666666666";
const SUELDO = "77777777-7777-4777-8777-777777777777";

const regla = (valor: string, mas: Partial<Regla> = {}): Regla => ({ id: "AAAAAAAA-0000-4000-8000-000000000001", tipo: "text", valor, modo: "allWords", creada: "2026-12-01T00:00:00Z", ...mas });
const cuenta = (id: string, nombre: string, divisa: string, mas: Partial<CuentaLeible> = {}): CuentaLeible => ({ id, nombre, divisa, clase: "banco", ultimos4: null, reglas: [], lineaDe: null, ...mas });
const CUENTAS = [
  cuenta(EFECTIVO, "Efectivo", "PEN", { clase: "efectivo" }),
  cuenta(BCP, "BCP Ahorros", "PEN"),
  cuenta(DOLARES, "Ahorro viaje", "USD"),
  cuenta(VISA, "Tarjeta Oro", "PEN", { clase: "credito", ultimos4: "4821" }),
];
const elegir = (o: Partial<Parameters<typeof elegirCuenta>[0]>, cuentas = CUENTAS) => elegirCuenta({ mencion: null, comercio: null, divisa: null, ia: null, ...o }, cuentas);

const propuesta = (o: Partial<Propuesta> = {}): Propuesta => ({
  tipo: "gasto",
  importe: 10,
  divisa: "PEN",
  fecha: "2026-12-30",
  descripcion: "Tambo",
  cuenta: null,
  cuentaPor: null,
  pago: null,
  subcategoria: null,
  etiquetas: [],
  etiquetasNuevas: [],
  ...o,
});
const VISIBLES = { cuentas: new Set([EFECTIVO, BCP]), subcategorias: new Set([MERCADO]) };
const borrador = (clave: number, o: Partial<Propuesta> = {}): Borrador => borradorDe(propuesta(o), clave, VISIBLES, "2026-12-30");

describe("NUEVO-40: la cuenta que no se entiende no se inventa", () => {
  it("20 USD con «Efectivo» en soles primera va a la única en dólares", () => {
    expect(elegir({ divisa: "USD" })).toEqual({ cuenta: DOLARES, por: "moneda", detalle: "USD" });
  });
  it("con varias en esa moneda, o en ninguna, queda por elegir", () => {
    expect(elegir({ divisa: "PEN" }).cuenta).toBeNull();
    expect(elegir({ divisa: "EUR" }).cuenta).toBeNull();
    expect(elegir({}).cuenta).toBeNull();
    expect(elegir({}, [CUENTAS[1]!])).toMatchObject({ cuenta: BCP, por: "unica" });
  });
  it("la tarjeta nace vacía, no con la primera de la lista", () => {
    expect(borrador(0).cuenta).toBe("");
    expect(borrador(0, { cuenta: "archivada", cuentaPor: { motivo: "moneda", detalle: "USD" } })).toMatchObject({ cuenta: "", cuentaPor: null });
  });
});

describe("NUEVO-47: reglas, últimos 4 y recordar", () => {
  it("«VISA ****4821» va a la tarjeta que guarda ese número", () => {
    expect(elegir({ mencion: "VISA ****4821", divisa: "PEN" })).toEqual({ cuenta: VISA, por: "digitos", detalle: "4821" });
  });
  it("una regla tuya manda sobre los dígitos", () => {
    const con = CUENTAS.map((c) => (c.id === BCP ? { ...c, reglas: [regla("visa")] } : c));
    expect(elegir({ mencion: "VISA ****4821", divisa: "PEN" }, con)).toMatchObject({ cuenta: BCP, por: "regla", detalle: "visa" });
  });
  it("dos reglas iguales en cuentas distintas no eligen", () => {
    const con = CUENTAS.map((c) => (c.id === BCP || c.id === VISA ? { ...c, reglas: [regla("visa")] } : c));
    expect(elegir({ mencion: "visa", divisa: "PEN" }, con).cuenta).toBeNull();
  });
  it("lo que se recuerda no lleva los dígitos", () => {
    expect(reglaParaRecordar("VISA ****4821")).toMatchObject({ tipo: "text", valor: "VISA" });
    expect(reglaParaRecordar(null)).toBeNull();
  });

  const nueva = { tipo: "text", valor: "visa oro", modo: "together" } as const;
  const conReglas = (id: string, reglas: Regla[]): CuentaConReglas => ({ id, nombre: id === BCP ? "BCP" : "Oro", archivada: false, reglas });
  it("recordar conserva las reglas que ya había", () => {
    expect(recordarEn([conReglas(VISA, [regla("amex")])], VISA, nueva)).toEqual({
      que: "nueva",
      guardar: [{ cuenta: VISA, reglas: [{ id: regla("").id, tipo: "text", valor: "amex", modo: "allWords" }, nueva] }],
    });
  });
  it("si ya está no se repite; si está en otra cuenta, se pregunta y se quita primero de ahí", () => {
    const suya = regla("Visa Oro", { modo: "together" });
    expect(recordarEn([conReglas(VISA, [suya])], VISA, nueva)).toEqual({ que: "ya" });
    const r = recordarEn([conReglas(BCP, [suya]), conReglas(VISA, [])], VISA, nueva);
    expect(r).toMatchObject({ que: "enOtra", otra: "BCP" });
    expect(r.que === "enOtra" && r.guardar.map((g) => [g.cuenta, g.reglas.length])).toEqual([[BCP, 0], [VISA, 1]]);
  });
  it("con el tope de reglas lo dice", () => {
    expect(recordarEn([conReglas(VISA, Array.from({ length: REGLAS_MAX }, (_, i) => regla(`r${i}`)))], VISA, nueva)).toEqual({ que: "llena" });
  });
});

describe("NUEVO-41: cerrar no pierde nada", () => {
  it("de 8 leídos, con 3 guardados, los otros 5 van a la Bandeja", () => {
    const ocho = Array.from({ length: 8 }, (_, i) => ({ ...borrador(i), estado: i < 3 ? ("guardado" as const) : ("editando" as const) }));
    expect(alCerrar(ocho).aBandeja.map((b) => b.clave)).toEqual([3, 4, 5, 6, 7]);
  });
  it("lo que no tiene monto no cabe en la Bandeja y se dice aparte", () => {
    const r = alCerrar([borrador(0), borrador(1, { importe: null })]);
    expect([r.aBandeja.length, r.sinMonto.map((b) => b.clave)]).toEqual([1, [1]]);
  });
  it("lo que ya fue a la Bandeja no va dos veces", () => {
    expect(alCerrar([{ ...borrador(0), estado: "bandeja" }]).aBandeja).toEqual([]);
  });
  it("manda lo que dice la tarjeta, también sin cuenta", () => {
    expect(cuerpoDeBandeja({ ...borrador(0), descripcion: " Tambo ", importe: "12,50" }, "PEN")).toEqual({ tipo: "gasto", importe: 12.5, divisa: "PEN", descripcion: "Tambo", fecha: "2026-12-30", cuenta: null, subcategoria: null });
    expect(cuerpoDeBandeja({ ...borrador(0), importe: "" }, "PEN")).toBeNull();
  });
});

describe("NUEVO-43: repetidos", () => {
  const c = (o: Partial<Comparable> = {}): Comparable => ({ tipo: "gasto", importe: 35, divisa: "PEN", fecha: "2026-12-30", descripcion: "Bodega Rosa", ...o });
  it("el mismo cobro de 35 el mismo día dos veces queda una", () => {
    expect(sinRepetidos([c(), c({ descripcion: "BODEGA ROSA SAC" })], [])).toMatchObject({ unicos: [c()], repetidos: { lectura: 1, bandeja: 0 } });
  });
  it("lo que ya espera en la Bandeja no se propone", () => {
    expect(sinRepetidos([c()], [c({ divisa: null })])).toEqual({ unicos: [], repetidos: { lectura: 0, bandeja: 1 } });
  });
  it("otro día, otro monto, otra moneda, otro tipo u otro comercio no son repetidos", () => {
    for (const o of [{ fecha: "2026-12-29" }, { importe: 35.02 }, { divisa: "USD" }, { tipo: "ingreso" as const }, { descripcion: "Farmacia Universal" }]) expect(esRepetido(c(), c(o))).toBe(false);
  });
});

describe("NUEVO-45: las etiquetas dichas", () => {
  const cat = { cuentas: [], subcategorias: [], etiquetas: [{ id: "t1", nombre: "Viaje a Cusco" }], divisa: "PEN", zona: "America/Lima" } satisfies CatalogoDeCaptura;
  it("«taxi 15 etiqueta trabajo» propone crear Trabajo", () => {
    expect(etiquetasDePropuesta(["trabajo"], "taxi 15 etiqueta trabajo", cat)).toEqual({ etiquetas: [], etiquetasNuevas: ["Trabajo"] });
  });
  it("la que ya existe se reconoce, y la que nadie dijo no se inventa", () => {
    expect(etiquetasDePropuesta(["viaje"], "taxi del viaje", cat)).toEqual({ etiquetas: ["t1"], etiquetasNuevas: [] });
    expect(etiquetasDePropuesta(["negocios"], "taxi 15", cat)).toEqual({ etiquetas: [], etiquetasNuevas: [] });
  });
  it("una nueva se corta al máximo de la app", () => {
    const larga = "reunion con proveedores";
    expect(etiquetasDePropuesta([larga], larga, cat).etiquetasNuevas[0]!.length).toBeLessThanOrEqual(20);
  });
});

// ─── El Worker entero ───────────────────────────────────────────────────────────────────────────────────────────

const chat = (o: unknown) => ({ ok: true as const, status: 200, body: { choices: [{ message: { role: "assistant", content: JSON.stringify(o) } }] } });
const mov = (o: Record<string, unknown>) => ({ amount: -35, date: "2027-01-15", merchant: "Bodega Rosa", note: null, currency: "PEN", payment: null, account: null, merchantKind: "supermarket", ...o });

async function montar(respuesta: unknown) {
  const supabase = await FakeSupabase.create();
  const pedidos: WebChatInput[] = [];
  const binding: AIGatewayBinding = {
    runChatTask: async (_t, i) => (pedidos.push(i), chat(respuesta)),
    runTranscriptionTask: async () => ({ ok: true, status: 200, body: { text: "" } }),
  };
  const env = makeEnv({ GATEWAY_WEB_AI: binding });
  const clock = { now: Date.parse("2027-01-15T20:00:00Z") / 1000 };
  supabase.now = () => clock.now;
  const app = createApp({ fetcher: supabase.fetcher, verify: makeReaderVerifier(env, supabase.jwks), appVerify: makeAppVerifier(env, supabase.jwks), nowSec: () => clock.now });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana = supabase.darPermisoIA(supabase.addUser({ email: "ana@yala.test", kind: "complete" }));
  supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  supabase.seed("accounts", ana, [
    { sync_id: EFECTIVO, name: "Efectivo", currency_code: "PEN", type: "Efectivo", is_archived: false },
    { sync_id: BCP, name: "BCP Ahorros", currency_code: "PEN", type: "Cuenta de ahorros", is_archived: false, capture_rules_raw: escribirReglas([regla("plinazo secreto")]) },
    { sync_id: DOLARES, name: "Ahorro viaje", currency_code: "USD", type: "Cuenta de ahorros", is_archived: false },
    { sync_id: VISA, name: "Tarjeta Oro", currency_code: "PEN", type: "Tarjeta de crédito", is_archived: false, account_number: "4557 8800 1234 4821" },
  ]);
  supabase.seed("categories", ana, [
    { sync_id: "c1", name: "Comida", is_income: false, is_visible: true, sort_order: 0 },
    { sync_id: "c2", name: "Ingresos", is_income: true, is_visible: true, sort_order: 1 },
  ]);
  supabase.seed("subcategories", ana, [
    { sync_id: MERCADO, name: "Mercado", category_ref: "c1", is_visible: true, sort_order: 0 },
    { sync_id: TAXI, name: "Taxi", category_ref: "c1", is_visible: true, sort_order: 1 },
    { sync_id: SUELDO, name: "Honorarios", category_ref: "c2", is_visible: true, sort_order: 0 },
  ]);
  supabase.seed("tx_items", ana, [
    { sync_id: "a0000000-0000-4000-8000-000000000001", note: "Bodega Rosa", subcategory_ref: MERCADO, date: "2027-01-10T12:00:00Z", amount: -20, balance_adjustment_type: null },
    { sync_id: "a0000000-0000-4000-8000-000000000002", note: "Estudio Norte", subcategory_ref: SUELDO, date: "2027-01-05T12:00:00Z", amount: 900, balance_adjustment_type: null },
  ]);
  supabase.seed("inbox_drafts", ana, [{ sync_id: "b0000000-0000-4000-8000-000000000001", note: "Farmacia", amount: -18, date: "2027-01-15T15:00:00Z", cached_currency_code: "PEN", status_raw: "pending", created_at: "2027-01-15T15:00:00Z" }]);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  const leer = async (): Promise<RespuestaDeCaptura> => {
    const raw = JSON.stringify({ imagen: `data:image/jpeg;base64,${Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]).toString("base64")}`, idioma: "es" });
    const res = await browser.request("/api/ia/captura/foto", { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(raw.length), Origin: BASE } });
    expect(res.status).toBe(200);
    return (await res.json()) as RespuestaDeCaptura;
  };
  return { leer, pedidos };
}

describe("una foto, de punta a punta", () => {
  const LEIDO = {
    imageType: "list",
    transactions: [
      mov({ amount: -20, merchant: "Amazon", currency: "USD", merchantKind: null }),
      // Sin tipo de comercio: la categoría solo puede salir de lo que ya registró.
      mov({ merchantKind: null }),
      mov({ merchant: "BODEGA ROSA", merchantKind: null }),
      mov({ amount: -18, merchant: "Farmacia", merchantKind: "pharmacy" }),
      mov({ amount: -68.5, merchant: "Tambo", payment: "VISA ****4821" }),
      mov({ amount: 900, merchant: "Estudio Norte", merchantKind: null }),
    ],
  };

  it("elige cuenta y categoría, y quita lo repetido (NUEVO-40, 43, 44 y 47)", async () => {
    const { leer } = await montar(LEIDO);
    const r = await leer();
    expect(r.repetidos).toEqual({ lectura: 1, bandeja: 1 });
    expect(r.propuestas.map((p) => [p.descripcion, p.cuenta, p.cuentaPor?.motivo ?? null, p.subcategoria])).toEqual([
      ["Amazon", DOLARES, "moneda", null],
      ["Bodega Rosa", null, null, MERCADO],
      ["Tambo", VISA, "digitos", MERCADO],
      ["Estudio Norte", null, null, SUELDO],
    ]);
  });

  it("ni el número de cuenta, ni sus 4 dígitos, ni las reglas, ni lo registrado llegan al modelo", async () => {
    const { leer, pedidos } = await montar(LEIDO);
    await leer();
    const todo = JSON.stringify(pedidos);
    expect(pedidos).toHaveLength(1);
    expect(todo).toContain("Tarjeta Oro");
    for (const secreto of ["4821", "4557", "plinazo", VISA, "Bodega Rosa", "Farmacia"]) expect(todo).not.toContain(secreto);
  });
});
