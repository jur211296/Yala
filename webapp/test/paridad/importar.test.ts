/**
 * Importar registros desde CSV o Excel (paridad web 1/9).
 *
 * La parte pura (`client/app/importarArchivo.ts`): leer el CSV y el Excel (guardado y comprimido), sugerir columnas,
 * fechas, importes y tipo, preparar las filas con su cuenta y su subcategoría, los duplicados contando (como
 * `ImportDuplicateLogic` de la app) y los lotes bajo el tope de 4 KB del Worker.
 *
 * Y las dos rutas de punta a punta por `app.ts` (`worker/importar.ts`): previsualizar (columnas y huellas de lo que ya
 * hay) y confirmar (cada fila con `web_upsert_tx_item` y el grupo `money` entero; un id que ya existe no se reescribe;
 * la cuenta en reversa para limpio). La nube es el Supabase falso de `fakes.ts`; las funciones de web6_01 se imitan.
 */
import { describe, expect, it } from "vitest";
import {
  aTabla,
  armarLotes,
  duplicados,
  huella,
  LOTE_MAX_BYTES,
  LOTE_MAX_FILAS,
  leerCsv,
  leerFecha,
  leerImporte,
  leerTipo,
  leerXlsx,
  muestraParaSugerir,
  ordenDeFechas,
  prepararFilas,
  sugerirColumnas,
} from "../../src/client/app/importarArchivo";
import { buildXlsx } from "../../src/client/app/xlsx";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

// ─── Leer el archivo ────────────────────────────────────────────────────────────────────────────────────────────

describe("leer el CSV", () => {
  it("comas, comillas dobladas, saltos dentro de comillas, BOM y CRLF", () => {
    const csv = '\uFEFFdate,amount,note\r\n2027-01-15,-12.50,"Menú ""del día"", con coma"\r\n2027-01-16,100,"dos\nlíneas"\r\n';
    expect(leerCsv(csv)).toEqual([
      ["date", "amount", "note"],
      ["2027-01-15", "-12.50", 'Menú "del día", con coma'],
      ["2027-01-16", "100", "dos\nlíneas"],
    ]);
  });

  it("el punto y coma de los Excel en español y el tabulador", () => {
    expect(leerCsv("Fecha;Importe;Concepto\n15/01/2027;-12,50;Pan")).toEqual([
      ["Fecha", "Importe", "Concepto"],
      ["15/01/2027", "-12,50", "Pan"],
    ]);
    expect(leerCsv("a\tb\n1\t2")).toEqual([
      ["a", "b"],
      ["1", "2"],
    ]);
  });

  it("aTabla: fuera las filas vacías, la primera con algo son las cabeceras", () => {
    expect(aTabla([[""], [" date ", "amount"], ["", ""], ["2027-01-15", "5"]])).toEqual({ cabeceras: ["date", "amount"], filas: [["2027-01-15", "5"]] });
  });
});

/** Un ZIP con sus entradas comprimidas (`deflate`), como guardan Excel y Numbers. */
async function zipComprimido(entradas: [string, string][]): Promise<Uint8Array> {
  const enc = new TextEncoder();
  const partes: Uint8Array[] = [];
  const central: Uint8Array[] = [];
  let off = 0;
  for (const [nombre, texto] of entradas) {
    const crudo = enc.encode(texto);
    const comp = new Uint8Array(await new Response(new Blob([crudo]).stream().pipeThrough(new CompressionStream("deflate-raw"))).arrayBuffer());
    const n = enc.encode(nombre);
    const loc = new Uint8Array(30 + n.length);
    const lv = new DataView(loc.buffer);
    lv.setUint32(0, 0x04034b50, true);
    lv.setUint16(8, 8, true);
    lv.setUint32(18, comp.length, true);
    lv.setUint32(22, crudo.length, true);
    lv.setUint16(26, n.length, true);
    loc.set(n, 30);
    const cen = new Uint8Array(46 + n.length);
    const cv = new DataView(cen.buffer);
    cv.setUint32(0, 0x02014b50, true);
    cv.setUint16(10, 8, true);
    cv.setUint32(20, comp.length, true);
    cv.setUint32(24, crudo.length, true);
    cv.setUint16(28, n.length, true);
    cv.setUint32(42, off, true);
    cen.set(n, 46);
    partes.push(loc, comp);
    central.push(cen);
    off += loc.length + comp.length;
  }
  const tamCentral = central.reduce((a, c) => a + c.length, 0);
  const fin = new Uint8Array(22);
  const fv = new DataView(fin.buffer);
  fv.setUint32(0, 0x06054b50, true);
  fv.setUint16(8, entradas.length, true);
  fv.setUint16(10, entradas.length, true);
  fv.setUint32(12, tamCentral, true);
  fv.setUint32(16, off, true);
  const todo = [...partes, ...central, fin];
  const out = new Uint8Array(todo.reduce((a, c) => a + c.length, 0));
  let p = 0;
  for (const x of todo) {
    out.set(x, p);
    p += x.length;
  }
  return out;
}

describe("leer el Excel", () => {
  it("el que exporta Yala (sin comprimir): textos compartidos, números y fechas como número de días", async () => {
    const bytes = buildXlsx(["date", "amount", "note"], [["2027-01-15", "-12.5", "Pan & café"]], "Registros");
    const filas = await leerXlsx(bytes);
    expect(filas[0]).toEqual(["date", "amount", "note"]);
    expect(filas[1]![1]).toBe("-12.5");
    expect(filas[1]![2]).toBe("Pan & café");
    // La fecha viaja como número de días de Excel y se lee como fecha.
    expect(leerFecha(filas[1]![0]!, "dmy")).toBe("2027-01-15");
  });

  it("uno comprimido, con la hoja por su relación, celdas sueltas y texto en línea", async () => {
    const bytes = await zipComprimido([
      ["xl/workbook.xml", '<workbook><sheets><sheet name="Gastos" sheetId="1" r:id="rId7"/></sheets></workbook>'],
      ["xl/_rels/workbook.xml.rels", '<Relationships><Relationship Id="rId7" Target="worksheets/hoja.xml"/></Relationships>'],
      ["xl/sharedStrings.xml", "<sst><si><t>Fecha</t></si><si><r><t>Mon</t></r><r><t>to</t></r></si></sst>"],
      [
        "xl/worksheets/hoja.xml",
        '<worksheet><sheetData><row r="1"><c r="A1" t="s"><v>0</v></c><c r="C1" t="s"><v>1</v></c></row>' +
          '<row r="2"><c r="A2"><v>46402</v></c><c r="C2"><v>-8.25</v></c><c r="D2" t="inlineStr"><is><t>Taxi &lt;aeropuerto&gt;</t></is></c></row></sheetData></worksheet>',
      ],
    ]);
    expect(await leerXlsx(bytes)).toEqual([
      ["Fecha", "", "Monto"],
      ["46402", "", "-8.25", "Taxi <aeropuerto>"],
    ]);
  });

  it("lo que no es un Excel lanza", async () => {
    await expect(leerXlsx(new TextEncoder().encode("hola"))).rejects.toThrow();
  });
});

// ─── Columnas, fechas, importes y tipo ──────────────────────────────────────────────────────────────────────────

describe("qué columna es cada dato", () => {
  it("las cabeceras de «Exportar» de la app", () => {
    expect(sugerirColumnas(["date", "amount", "currency", "account", "category", "subcategory", "tags", "note", "kind"])).toEqual({
      fecha: 0,
      importe: 1,
      divisa: 2,
      cuenta: 3,
      categoria: 4,
      subcategoria: 5,
      etiquetas: 6,
      nota: 7,
      tipo: 8,
    });
  });

  it("un extracto de banco en español, con tildes y nombres largos", () => {
    expect(sugerirColumnas(["Fecha operación", "Descripción", "Importe (S/)", "Moneda"])).toEqual({ fecha: 0, nota: 1, importe: 2, divisa: 3 });
  });

  it("sin nombres que se entiendan: la fecha y el importe por lo que traen las celdas", () => {
    expect(sugerirColumnas(["A", "B", "C"], [["Pan", "15/01/2027", "-12,50"], ["Taxi", "16/01/2027", "8"]])).toEqual({ fecha: 1, importe: 2 });
  });
});

describe("fechas", () => {
  it("año-mes-día, con hora, día/mes y mes/día, año de 2 cifras y número de días de Excel", () => {
    expect(leerFecha("2027-01-15", "mdy")).toBe("2027-01-15");
    expect(leerFecha("2027-01-15T10:30:00Z", "dmy")).toBe("2027-01-15");
    expect(leerFecha("03/04/2027", "dmy")).toBe("2027-04-03");
    expect(leerFecha("03/04/2027", "mdy")).toBe("2027-03-04");
    expect(leerFecha("3.4.27", "dmy", 2027)).toBe("2027-04-03");
    expect(leerFecha("46402", "dmy")).toBe("2027-01-15");
    expect(leerFecha("31/02/2027", "dmy")).toBeNull();
    expect(leerFecha("ayer", "dmy")).toBeNull();
  });

  it("el orden lo dice un número de más de 12; si ninguno, el del idioma", () => {
    expect(ordenDeFechas(["01/02/2027", "25/02/2027"], "mdy")).toBe("dmy");
    expect(ordenDeFechas(["01/02/2027", "02/25/2027"], "dmy")).toBe("mdy");
    expect(ordenDeFechas(["01/02/2027"], "dmy")).toBe("dmy");
  });
});

describe("importes", () => {
  it.each([
    ["-12.50", -12.5],
    ["-12,50", -12.5],
    ["1,234.56", 1234.56],
    ["1.234,56", 1234.56],
    ["1.234.567", 1234567],
    ["1.500", 1500],
    ["0.500", 0.5],
    ["S/ 45.90", 45.9],
    ["-S/ 45.90", -45.9],
    ["$1,200", 1200],
    ["(30.00)", -30],
    ["30.00-", -30],
    ["12 €", 12],
    ["+7", 7],
  ])("%s → %d", (texto, n) => {
    expect(leerImporte(texto)).toBe(n);
  });

  it.each(["", "abc", "1.2.3", "--"])("«%s» no es un importe", (texto) => {
    expect(leerImporte(texto)).toBeNull();
  });

  it("el tipo de la columna `kind` y de los bancos", () => {
    expect(leerTipo("expense")).toBe("gasto");
    expect(leerTipo("Cargo")).toBe("gasto");
    expect(leerTipo("Ingreso")).toBe("ingreso");
    expect(leerTipo("abono")).toBe("ingreso");
    expect(leerTipo("transfer")).toBe("transferencia");
    expect(leerTipo("")).toBeNull();
  });
});

// ─── Las filas, los duplicados y los lotes ──────────────────────────────────────────────────────────────────────

const SOLES = "aaaaaaaa-0000-4000-8000-000000000001";
const DOLARES = "aaaaaaaa-0000-4000-8000-000000000002";
const ARCHIVADA = "aaaaaaaa-0000-4000-8000-000000000003";
const CAT_COMIDA = "bbbbbbbb-0000-4000-8000-000000000001";
const CAT_SUELDO = "bbbbbbbb-0000-4000-8000-000000000002";
const SUB_MERCADO = "cccccccc-0000-4000-8000-000000000001";
const SUB_SUELDO = "cccccccc-0000-4000-8000-000000000002";

const CUENTAS = [
  { id: SOLES, nombre: "BCP Soles", divisa: "PEN", archivada: false },
  { id: DOLARES, nombre: "Ahorro USD", divisa: "USD", archivada: false },
  { id: ARCHIVADA, nombre: "Vieja", divisa: "PEN", archivada: true },
];
const CATS = [
  { id: CAT_COMIDA, nombre: "Comida", es_ingreso: false, subcategorias: [{ id: SUB_MERCADO, nombre: "Mercado" }] },
  { id: CAT_SUELDO, nombre: "Sueldo", es_ingreso: true, subcategorias: [{ id: SUB_SUELDO, nombre: "Sueldo" }] },
];

describe("preparar las filas", () => {
  const tabla = {
    cabeceras: ["Fecha", "Monto", "Tipo", "Cuenta", "Categoría", "Subcategoría", "Nota"],
    filas: [
      ["15/01/2027", "12,50", "gasto", "", "comida", "MERCADO", "Pan  del\u202E día"],
      ["16/01/2027", "1.500", "ingreso", "ahorro usd", "Sueldo", "", "Enero"],
      ["17/01/2027", "-30", "", "Vieja", "", "", ""],
      ["18/01/2027", "-20", "", "Otra", "", "", ""],
      ["ayer", "-5", "", "", "", "", ""],
      ["19/01/2027", "cinco", "", "", "", "", ""],
      ["20/01/2027", "100", "transferencia", "", "", "", ""],
      ["21/01/2027", "-8", "", "", "Viajes", "", "Taxi"],
    ],
  };
  const filas = prepararFilas(tabla, sugerirColumnas(tabla.cabeceras), {
    orden: "dmy",
    cuentaPorDefecto: SOLES,
    cuentas: CUENTAS,
    categorias: CATS,
    divisaPorDefecto: "PEN",
  });

  it("el signo lo pone el tipo; la cuenta por su nombre o la elegida; la subcategoría del lado del importe", () => {
    expect(filas[0]).toEqual({ n: 2, fecha: "2027-01-15", importe: -12.5, divisa: "PEN", cuenta: SOLES, subcategoria: SUB_MERCADO, nota: "Pan del día" });
    // Solo la categoría «Sueldo»: su subcategoría del mismo nombre. La moneda, la de la cuenta.
    expect(filas[1]).toEqual({ n: 3, fecha: "2027-01-16", importe: 1500, divisa: "USD", cuenta: DOLARES, subcategoria: SUB_SUELDO, nota: "Enero" });
  });

  it("no entran: cuenta archivada o que no tienes, fecha o importe que no se entienden", () => {
    expect(filas.slice(2, 6).map((f) => f.error)).toEqual([
      { motivo: "cuenta", valor: "Vieja" },
      { motivo: "cuenta", valor: "Otra" },
      { motivo: "fecha", valor: "ayer" },
      { motivo: "importe", valor: "cinco" },
    ]);
    // Una transferencia sí (YAL-822): se empareja con su otra parte (`transferenciasDe`).
    expect(filas[6]).toMatchObject({ clase: "transferencia", importe: 100 });
    expect(filas[6]!.error).toBeUndefined();
  });

  it("una categoría que no tienes: entra sin categoría y se avisa", () => {
    expect(filas[7]).toMatchObject({ subcategoria: null, sinCategoria: true, importe: -8 });
    expect(filas[7]!.error).toBeUndefined();
  });
});

describe("duplicados", () => {
  const cafe = huella({ dia: "2027-01-15", importe: -4.5, divisa: "pen", cuenta: SOLES.toUpperCase(), nota: "  Café   de la  mañana " });

  it("la huella no distingue mayúsculas ni espacios de la nota, la moneda ni el id de la cuenta", () => {
    expect(cafe).toBe(huella({ dia: "2027-01-15", importe: -4.5, divisa: "PEN", cuenta: SOLES, nota: "café de la mañana" }));
    expect(cafe).not.toBe(huella({ dia: "2027-01-15", importe: -4.51, divisa: "PEN", cuenta: SOLES, nota: "café de la mañana" }));
  });

  it("cuenta: dos cafés iguales en el archivo y uno en la cuenta → uno es duplicado y el otro entra", () => {
    const otro = huella({ dia: "2027-01-16", importe: -10, divisa: "PEN", cuenta: SOLES, nota: null });
    expect([...duplicados([cafe, otro, cafe], [cafe])]).toEqual([0]);
    expect([...duplicados([cafe, cafe], [cafe, cafe, cafe])]).toEqual([0, 1]);
  });
});

describe("los lotes", () => {
  it("hasta 25 filas y bajo el tope de 4 KB; cuentas y subcategorías por posición", () => {
    const nota = "x".repeat(120);
    const filas = Array.from({ length: 60 }, (_, i) => ({
      id: crypto.randomUUID(),
      n: i + 2,
      fecha: "2027-01-15",
      importe: -i - 1,
      divisa: "PEN",
      cuenta: i % 2 ? SOLES : DOLARES,
      subcategoria: i % 3 ? SUB_MERCADO : null,
      nota,
    }));
    const lotes = armarLotes(filas);
    expect(lotes.flatMap((l) => l.filas).map((f) => f[0])).toEqual(filas.map((f) => f.id));
    for (const l of lotes) {
      expect(l.filas.length).toBeLessThanOrEqual(LOTE_MAX_FILAS);
      expect(new TextEncoder().encode(JSON.stringify(l)).length).toBeLessThanOrEqual(LOTE_MAX_BYTES);
      for (const f of l.filas) {
        expect(l.cuentas[f[3]]).toBeDefined();
        expect(f[4] === -1 || l.subs[f[4]] !== undefined).toBe(true);
      }
    }
  });

  it("la muestra para sugerir se recorta hasta caber", () => {
    const larga = { cabeceras: Array.from({ length: 30 }, (_, i) => `columna ${i}`), filas: Array.from({ length: 5 }, () => Array.from({ length: 30 }, () => "y".repeat(60))) };
    const m = muestraParaSugerir(larga);
    expect(new TextEncoder().encode(JSON.stringify(m)).length).toBeLessThanOrEqual(LOTE_MAX_BYTES);
    expect(m.cabeceras).toHaveLength(30);
  });
});

// ─── Las rutas, de punta a punta ────────────────────────────────────────────────────────────────────────────────

type Llamada = { fn: string; args: Record<string, unknown> };

/** El reloj de la sesión: 15-ene-2027 a las 08:00 UTC, en Lima las 03:00 del mismo día. */
const AHORA_MS = 1_800_000_000_000;
const TX_PAN = "dddddddd-0000-4000-8000-000000000001";

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  sb.seed("accounts", ana, [
    { sync_id: SOLES, name: "BCP Soles", currency_code: "PEN", is_archived: false },
    { sync_id: DOLARES, name: "Ahorro USD", currency_code: "USD", is_archived: false },
    { sync_id: ARCHIVADA, name: "Vieja", currency_code: "PEN", is_archived: true },
  ]);
  sb.seed("categories", ana, [
    { sync_id: CAT_COMIDA, name: "Comida", is_income: false },
    { sync_id: CAT_SUELDO, name: "Sueldo", is_income: true },
  ]);
  sb.seed("subcategories", ana, [
    { sync_id: SUB_MERCADO, name: "Mercado", category_ref: CAT_COMIDA },
    { sync_id: SUB_SUELDO, name: "Sueldo", category_ref: CAT_SUELDO },
  ]);
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-14", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-01-14T06:00:00Z" }]);
  sb.seed("tx_items", ana, [
    { sync_id: TX_PAN, date: "2027-01-14T17:00:00.000Z", local_day: "2027-01-14", amount: -12.5, currency_code: "PEN", note: "Pan del día", account_ref: SOLES },
    // Del día 10, fuera del rango que se pide.
    { sync_id: "dddddddd-0000-4000-8000-000000000002", date: "2027-01-10T17:00:00.000Z", local_day: "2027-01-10", amount: -3, currency_code: "PEN", note: "Viejo", account_ref: SOLES },
  ]);
}

async function montar(responder?: (l: Llamada, n: number) => Response | undefined) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  const clock = { now: AHORA_MS / 1000 };
  supabase.now = () => clock.now;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      const propia = responder?.(l, llamadas.length);
      if (propia) return propia;
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id, hlc: l.args.p_row_hlc, noop: false, created: true });
    }
    return supabase.fetcher(input, init);
  };
  const app = createApp({
    fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => clock.now,
    nowMs: () => AHORA_MS,
  });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana: TestUser = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  sembrar(supabase, ana);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { browser, llamadas };
}

async function post(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

const plano = (campos: unknown) => Object.assign({}, ...Object.values(campos as Record<string, Record<string, unknown>>)) as Record<string, unknown>;

describe("previsualizar", () => {
  it("sugiere columnas con la misma función de la página y no escribe nada", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/importar/previsualizar", { cabeceras: ["Fecha", "Concepto", "Importe"], muestra: [["15/01/2027", "Pan", "-12,50"]] });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ sugerencia: { fecha: 0, nota: 1, importe: 2 } });
    expect(llamadas).toEqual([]);
  });

  it("con rango: las huellas de lo que ya hay en esos días, como las calcula la página", async () => {
    const { browser } = await montar();
    const res = await post(browser, "/api/importar/previsualizar", { cabeceras: [], muestra: [], desde: "2027-01-14", hasta: "2027-01-15" });
    expect(res.status).toBe(200);
    const body = (await res.json()) as { huellas: string[]; truncado: boolean };
    expect(body.truncado).toBe(false);
    expect(body.huellas).toEqual([huella({ dia: "2027-01-14", importe: -12.5, divisa: "PEN", cuenta: SOLES, nota: "pan del día" })]);
  });

  it("un rango mal formado o al revés es 400", async () => {
    const { browser } = await montar();
    expect((await post(browser, "/api/importar/previsualizar", { desde: "2027-01-15", hasta: "2027-01-14" })).status).toBe(400);
    expect((await post(browser, "/api/importar/previsualizar", { desde: "ayer", hasta: "2027-01-14" })).status).toBe(400);
  });
});

describe("confirmar un lote", () => {
  const ID1 = "eeeeeeee-0000-4000-8000-000000000001";
  const ID2 = "eeeeeeee-0000-4000-8000-000000000002";
  const ID3 = "eeeeeeee-0000-4000-8000-000000000003";

  it("cada fila con `web_upsert_tx_item`: su id, el grupo `money` entero, la categoría de su subcategoría y la fecha a mediodía", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/importar/confirmar", {
      cuentas: [SOLES, DOLARES],
      subs: [SUB_MERCADO, SUB_SUELDO],
      filas: [
        [ID1, "2027-01-14", -12.5, 0, 0, "Mercado del lunes", ""],
        [ID2, "2027-01-14", 100, 1, 1, "", ""],
      ],
    });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      resultados: [
        { id: ID1, estado: "creado" },
        { id: ID2, estado: "creado" },
      ],
      creados: 2,
      ya_estaban: 0,
      errores: 0,
    });
    expect(llamadas.map((l) => [l.fn, l.args.p_sync_id])).toEqual([
      ["web_upsert_tx_item", ID1],
      ["web_upsert_tx_item", ID2],
    ]);
    const a = llamadas[0]!.args.p_fields as Record<string, Record<string, unknown>>;
    expect(a.money).toEqual({ amount: "-12.5000", amount_in_preferred_currency: "-12.5000", preferred_currency_code: "PEN", exchange_rate: "1.00000000", is_exchange_rate_provisional: false });
    expect(plano(a)).toMatchObject({ date: "2027-01-14T17:00:00.000Z", local_day: "2027-01-14", currency_code: "PEN", note: "Mercado del lunes", category_ref: CAT_COMIDA, subcategory_ref: SUB_MERCADO, account_ref: SOLES });
    // Un ingreso en dólares a tu divisa con la tasa del día: 100 USD = 375 PEN.
    const b = llamadas[1]!.args.p_fields as Record<string, Record<string, unknown>>;
    expect(b.money).toMatchObject({ amount: "100.0000", amount_in_preferred_currency: "375.0000", preferred_currency_code: "PEN" });
    expect(plano(b)).toMatchObject({ currency_code: "USD", category_ref: CAT_SUELDO, note: null });
    expect(llamadas[0]!.args.p_row_hlc).not.toBe(llamadas[1]!.args.p_row_hlc);
    // Registros ordena el día por cuándo se apuntó: cada fila, un instante después de la anterior del archivo (YAL-866).
    expect(Date.parse(String(plano(b).created_at)) - Date.parse(String(plano(a).created_at))).toBe(1);
  });

  it("un id que ya existe (lote reintentado) no se reescribe; una fila que no vale no para las demás", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/importar/confirmar", {
      cuentas: [SOLES, ARCHIVADA],
      subs: ["cccccccc-0000-4000-8000-000000000099"],
      filas: [
        [TX_PAN, "2027-01-14", -12.5, 0, -1, "Pan del día", ""],
        [ID1, "2027-01-14", -5, 1, -1, "", ""],
        [ID2, "2027-01-14", -5, 0, 0, "", ""],
        [ID3, "2027-02-01", -5, 0, -1, "", ""],
        ["eeeeeeee-0000-4000-8000-000000000004", "2027-01-14", -5, 0, -1, "", "XXX"],
        ["eeeeeeee-0000-4000-8000-000000000005", "2027-01-15", -7, 0, -1, "Taxi", ""],
      ],
    });
    expect(res.status).toBe(200);
    const body = (await res.json()) as { resultados: { estado: string; campo?: string }[]; creados: number; ya_estaban: number; errores: number };
    expect(body.resultados.map((r) => [r.estado, r.campo])).toEqual([
      ["ya_estaba", undefined],
      ["error", "cuenta"],
      ["error", "subcategoria"],
      ["error", "fecha"],
      ["error", "divisa"],
      ["creado", undefined],
    ]);
    expect([body.creados, body.ya_estaban, body.errores]).toEqual([1, 1, 4]);
    expect(llamadas).toHaveLength(1);
  });

  it("la cuenta volviendo a iCloud al primer registro: 409 limpio, nada guardado", async () => {
    const { browser } = await montar(() => Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }));
    const res = await post(browser, "/api/importar/confirmar", { cuentas: [SOLES], subs: [], filas: [[ID1, "2027-01-14", -5, 0, -1, "", ""]] });
    expect(res.status).toBe(409);
    expect(await res.json()).toEqual({ error: "cuenta_en_reversa" });
  });

  it("si se corta a mitad, 200 con lo hecho y el motivo, y no sigue", async () => {
    const { browser, llamadas } = await montar((_, n) => (n === 2 ? Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }) : undefined));
    const res = await post(browser, "/api/importar/confirmar", {
      cuentas: [SOLES],
      subs: [],
      filas: [
        [ID1, "2027-01-14", -5, 0, -1, "", ""],
        [ID2, "2027-01-14", -6, 0, -1, "", ""],
        [ID3, "2027-01-14", -7, 0, -1, "", ""],
      ],
    });
    expect(res.status).toBe(200);
    const body = (await res.json()) as { creados: number; detenido: string; resultados: unknown[] };
    expect(body).toMatchObject({ creados: 1, detenido: "cuenta_en_reversa" });
    expect(body.resultados).toHaveLength(1);
    expect(llamadas).toHaveLength(2);
  });

  it("la forma del lote: más de 25 filas, índices fuera, ids repetidos o una nota larga son 400", async () => {
    const { browser, llamadas } = await montar();
    const fila = (id: string, extra: Partial<Record<number, unknown>> = {}) => Object.assign([id, "2027-01-14", -5, 0, -1, "", ""], extra);
    const mal = [
      { cuentas: [SOLES], filas: Array.from({ length: 26 }, (_, i) => fila(`eeeeeeee-0000-4000-8000-${String(i).padStart(12, "0")}`)) },
      { cuentas: [SOLES], filas: [fila(ID1, { 3: 1 })] },
      { cuentas: [SOLES], filas: [fila(ID1, { 4: 0 })] },
      { cuentas: [SOLES], filas: [fila(ID1), fila(ID1)] },
      { cuentas: ["no-es-uuid"], filas: [fila(ID1)] },
      { cuentas: [SOLES], filas: [fila(ID1, { 5: "x".repeat(121) })] },
    ];
    for (const cuerpo of mal) expect((await post(browser, "/api/importar/confirmar", cuerpo)).status, JSON.stringify(cuerpo).slice(0, 80)).toBe(400);
    expect(llamadas).toEqual([]);
  });
});
