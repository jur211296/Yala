/**
 * Importar en la web con el mismo resultado que en el iPhone (YAL-822): los ejemplos de los tickets
 * `paridad-importar-sin-descuadrar-1` y `-2`. Los mismos casos, en la app: `YalaTests/ParidadImportarConciliar`.
 */
import { describe, expect, it } from "vitest";
import {
  armarLotes,
  aTabla,
  divisasSinCuenta,
  emparejar,
  leerCsv,
  leerEtiquetas,
  leerFecha,
  leerHora,
  leerNecesidad,
  leerTasa,
  leerTipo,
  LOTE_MAX_BYTES,
  LOTE_MAX_FILAS,
  prepararFilas,
  registrosDe,
  revisarSaldos,
  sugerirColumnas,
  transferenciasDe,
  type OpcionesDeFilas,
  type Pata,
} from "../../src/client/app/importarArchivo";
import { montar, plano, post, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";
import type { FakeSupabase, TestUser } from "../fakes";

const BCP = "aaaaaaaa-0000-4000-8000-000000000001";
const INTERBANK = "aaaaaaaa-0000-4000-8000-000000000002";
const AHORRO_USD = "aaaaaaaa-0000-4000-8000-000000000003";
const VISA = "aaaaaaaa-0000-4000-8000-000000000004";
const VISA_USD = "aaaaaaaa-0000-4000-8000-000000000005";
const RESTAURANTES = "cccccccc-0000-4000-8000-000000000001";
const SUELDO = "cccccccc-0000-4000-8000-000000000002";
const CUENTAS = [
  { id: BCP, nombre: "BCP", divisa: "PEN", archivada: false },
  { id: INTERBANK, nombre: "Interbank", divisa: "PEN", archivada: false },
  { id: AHORRO_USD, nombre: "Ahorro USD", divisa: "USD", archivada: false },
  { id: VISA, nombre: "Visa", divisa: "PEN", archivada: false },
  { id: VISA_USD, nombre: "Visa dólares", divisa: "USD", archivada: false },
];
const CATS = [
  { id: "c1", nombre: "Comida", es_ingreso: false, subcategorias: [{ id: RESTAURANTES, nombre: "Restaurantes" }] },
  { id: "c2", nombre: "Sueldo", es_ingreso: true, subcategorias: [{ id: SUELDO, nombre: "Sueldo" }] },
];
const O: OpcionesDeFilas = { orden: "dmy", cuentaPorDefecto: BCP, cuentas: CUENTAS, categorias: CATS, divisaPorDefecto: "PEN", tarjetas: [[VISA, VISA_USD]], esteAnio: 2026 };
const CAB = "date,amount,currency,account,category,subcategory,tags,note,time,exchange_rate,rate_currency,need,kind,transfer_id";
const leer = (csv: string, o: Partial<OpcionesDeFilas> = {}) => {
  const t = aTabla(leerCsv(csv));
  return prepararFilas(t, sugerirColumnas(t.cabeceras, t.filas), { ...O, ...o });
};

describe("las columnas de un archivo de Yala", () => {
  it("todas las que escribe «Exportar» se reconocen", () => {
    expect(sugerirColumnas(CAB.split(","))).toEqual({
      fecha: 0, importe: 1, divisa: 2, cuenta: 3, categoria: 4, subcategoria: 5, etiquetas: 6, nota: 7, hora: 8, tasa: 9, divisaTasa: 10, necesidad: 11, tipo: 12, pareja: 13,
    });
  });
});

describe("REG-01 · el saldo inicial y los ajustes", () => {
  const [saldo, ajuste, porCobrar] = leer(`${CAB}\n2026-11-01,5000.00,PEN,BCP,,,,Saldo inicial,,,,,initial_balance,\n2026-11-09,-12.00,PEN,BCP,,,,Ajuste,,,,,adjustment,\n2026-11-09,30.00,PEN,BCP,,,,Venta,,,,,receivable,`);

  it("S/ 5,000.00 de saldo inicial es un saldo inicial, no un ingreso; el ajuste es un ajuste y lo de Grupos no entra", () => {
    expect(saldo).toMatchObject({ clase: "saldo", importe: 5000, cuenta: BCP });
    expect(saldo!.error).toBeUndefined();
    expect(ajuste).toMatchObject({ clase: "ajuste", importe: -12 });
    expect(porCobrar!.error?.motivo).toBe("grupo");
  });

  it("uno por cuenta: el mismo ya está, otro distinto no se pisa, y el segundo del archivo tampoco entra", () => {
    expect(revisarSaldos([saldo!], {}).filas[0]!.error).toBeUndefined();
    expect([...revisarSaldos([saldo!], { [BCP]: 5000 }).yaEstan]).toEqual([0]);
    expect(revisarSaldos([saldo!], { [BCP]: 100 }).filas[0]!.error?.motivo).toBe("saldo");
    expect(revisarSaldos([saldo!, { ...saldo!, n: 9 }], {}).filas.map((f) => f.error?.motivo)).toEqual([undefined, "saldo"]);
  });
});

describe("REG-02 · una devolución conserva su signo", () => {
  it("+20.00 en Restaurantes exportado por Yala entra como +20.00 y en Restaurantes, aunque sea la única fila", () => {
    const [f] = leer(`${CAB}\n2026-11-05,20.00,PEN,BCP,Comida,Restaurantes,,La Mar,,,,,expense,`);
    expect(f).toMatchObject({ importe: 20, subcategoria: RESTAURANTES });
  });

  it("en el archivo de un banco: todo en positivo, el signo lo pone el tipo; con los gastos en negativo, el archivo", () => {
    expect(leer("Fecha,Monto,Tipo\n05/11/2026,50.00,Cargo\n06/11/2026,30.00,Abono").map((f) => f.importe)).toEqual([-50, 30]);
    expect(leer("Fecha,Monto,Tipo\n05/11/2026,-50.00,Cargo\n06/11/2026,-30.00,Cargo\n07/11/2026,20.00,Cargo").map((f) => f.importe)).toEqual([-50, -30, 20]);
    // Un extorno suelto en un archivo en positivo no convierte los demás cargos en ingresos.
    expect(leer("Fecha,Monto,Tipo\n05/11/2026,50.00,Cargo\n06/11/2026,30.00,Cargo\n07/11/2026,-20.00,Cargo").map((f) => f.importe).slice(0, 2)).toEqual([-50, -30]);
  });
});

describe("REG-03 · las transferencias", () => {
  const pata = (id: number, importe: number, cuenta: string, mas: Partial<Pata> = {}): Pata => ({ id, dia: "2026-11-06", importe, divisa: "PEN", cuenta, nota: "", pareja: "", ...mas });

  it("S/ 500.00 de BCP a Interbank: las dos filas entran y son una transferencia", () => {
    const filas = leer(`${CAB}\n2026-11-06,-500.00,PEN,BCP,Otros,Transferencia entre cuentas,,Ahorro,,,,,transfer,A1\n2026-11-06,500.00,PEN,Interbank,Otros,Transferencia entre cuentas,,Ahorro,,,,,transfer,A1`);
    expect(filas.every((f) => !f.error && f.clase === "transferencia")).toBe(true);
    expect(transferenciasDe(filas)).toEqual([[0, 1]]);
  });

  it("sin columna de tipo, la subcategoría de Yala lo dice", () => {
    const filas = leer("date,amount,currency,account,category,subcategory\n2026-11-06,-500.00,PEN,BCP,Otros,Account transfer\n2026-11-06,500.00,PEN,Interbank,Otros,Account transfer\n2026-11-07,-3,PEN,BCP,Otros,Ajustes de saldo");
    expect(transferenciasDe(filas)).toEqual([[0, 1]]);
    expect(filas[2]!.clase).toBe("ajuste");
  });

  it("por la pareja del archivo, también en días y monedas distintas; una pareja imposible no decide", () => {
    expect(emparejar([pata(0, -375, BCP, { pareja: "X" }), pata(1, 100, AHORRO_USD, { pareja: "X", divisa: "USD", dia: "2026-11-08" })])).toEqual([[0, 1]]);
    expect(emparejar([pata(0, -10, BCP, { pareja: "X" }), pata(1, 10, BCP, { pareja: "X" })])).toEqual([]);
  });

  it("por día, importe y moneda: nunca en la misma cuenta; con varias candidatas decide la nota; si no se sabe, se deja", () => {
    expect(emparejar([pata(0, -50, BCP), pata(1, 50, BCP)])).toEqual([]);
    expect(emparejar([pata(0, -50, BCP, { nota: "luz" }), pata(1, 50, INTERBANK, { nota: "agua" }), pata(2, 50, VISA, { nota: "luz" })])).toEqual([[0, 2]]);
    expect(emparejar([pata(0, -50, BCP), pata(1, 50, INTERBANK), pata(2, 50, VISA)])).toEqual([]);
    // Dos salidas de cuentas distintas y una sola entrada: no dicen de cuál vino.
    expect(emparejar([pata(0, -50, BCP), pata(1, -50, VISA), pata(2, 50, INTERBANK)])).toEqual([]);
    expect(emparejar([pata(0, -50, BCP), pata(1, -50, BCP), pata(2, 50, INTERBANK), pata(3, 50, INTERBANK)])).toEqual([[0, 2], [1, 3]]);
  });

  it("con cambio de moneda: el único par suelto del día", () => {
    expect(emparejar([pata(0, -375, BCP), pata(1, 100, AHORRO_USD, { divisa: "USD" })])).toEqual([[0, 1]]);
    expect(emparejar([pata(0, -375, BCP), pata(1, 100, AHORRO_USD, { divisa: "USD" }), pata(2, 60, VISA_USD, { divisa: "USD" })])).toEqual([]);
  });
});

describe("REG-54 · etiquetas, hora, tasa y necesidad", () => {
  it("«Cena» con «viaje» a las 21:30 vuelve con su etiqueta y su hora", () => {
    const [f] = leer(`${CAB}\n2026-11-07,-25.00,USD,Ahorro USD,Comida,Restaurantes,viaje;Viaje; con Ana,Cena,21:30:00,3.751,PEN,priority,expense,`);
    expect(f).toMatchObject({ hora: { hora: "21:30:00" }, etiquetas: ["viaje", "con Ana"], tasa: { valor: 3.751, divisa: "PEN" }, necesidad: "prioritaria" });
    expect(f!.error).toBeUndefined();
  });

  it("la hora, en sus formas; la de la celda de la fecha también", () => {
    expect(leerHora("2:30 p. m.")).toEqual({ hora: "14:30:00" });
    expect(leerHora("12:05 AM")).toEqual({ hora: "00:05:00" });
    expect(leerHora("14:30:05.250-05:00")).toEqual({ hora: "14:30:05", zona: -300 });
    expect(leerHora("14:30Z")).toEqual({ hora: "14:30:00", zona: 0 });
    for (const x of ["25:00", "14:60", "0.30", "13:00 pm", "tarde"]) expect(leerHora(x)).toBeNull();
    expect(leer("date,amount\n2026-11-07T21:30:00,-5")[0]!.hora).toEqual({ hora: "21:30:00" });
  });

  it("una tasa ambigua no se adivina", () => {
    expect(leerTasa("3.751", null)).toBe(3.751);
    expect(leerTasa("3,75", null)).toBe(3.75);
    expect(leerTasa("1,350", null)).toBeNull();
    expect(leerTasa("1.350", true)).toBe(1350);
    expect(leerTasa("0.000063", null)).toBe(0.000063);
    expect(leerTasa("3.93E-05", null)).toBeCloseTo(0.0000393);
    for (const x of ["0", "-3", "abc"]) expect(leerTasa(x, null)).toBeNull();
  });

  it("lo que no se entiende deja la fila fuera con su motivo, no lo pierde en silencio", () => {
    const fila = (hora: string, tasa: string, need: string) => leer(`${CAB}\n2026-11-07,-25.00,USD,Ahorro USD,,,,x,${hora},${tasa},PEN,${need},expense,`)[0]!.error?.motivo;
    expect([fila("tarde", "", ""), fila("", "abc", ""), fila("", "", "lujo")]).toEqual(["hora", "tasa", "necesidad"]);
    expect(leerNecesidad("Essential")).toBe("esencial");
    expect(leerNecesidad("必需", { esencial: "必需" })).toBe("esencial");
    expect(leerEtiquetas(" ; ")).toEqual([]);
  });
});

describe("REG-56 · una categoría que no tienes", () => {
  it("«Mascotas › Veterinario» entra sin categoría y se avisa", () => {
    const [f] = leer(`${CAB}\n2026-11-08,-60.00,PEN,BCP,Mascotas,Veterinario,,,,,,,expense,`);
    expect(f).toMatchObject({ subcategoria: null, sinCategoria: true, importe: -60 });
    expect(f!.error).toBeUndefined();
  });
});

describe("REG-60 · una fila en otra moneda que la cuenta", () => {
  it("USD 50.00 con BCP en soles no entra en BCP", () => {
    expect(leer("date,amount,currency,account\n2026-11-08,-50.00,USD,BCP")[0]!.error).toEqual({ motivo: "moneda", valor: "BCP" });
    expect(leer("date,amount,currency\n2026-11-08,-50.00,USD")[0]!.error).toEqual({ motivo: "moneda", valor: "BCP" });
  });

  it("en una tarjeta, va a su línea en esa moneda", () => {
    expect(leer("date,amount,currency,account\n2026-11-08,-50.00,USD,Visa")[0]).toMatchObject({ cuenta: VISA_USD, divisa: "USD" });
  });

  it("sin columna de cuenta y con varias monedas, la cuenta elegida para cada una", () => {
    const csv = "date,amount,currency\n2026-11-08,-50.00,USD\n2026-11-08,-10.00,PEN";
    const t = aTabla(leerCsv(csv));
    expect(divisasSinCuenta(t, sugerirColumnas(t.cabeceras))).toEqual(["USD", "PEN"]);
    expect(leer(csv, { cuentaPorDivisa: { USD: AHORRO_USD, PEN: INTERBANK } }).map((f) => f.cuenta)).toEqual([AHORRO_USD, INTERBANK]);
  });
});

describe("REG-63 · un año de dos cifras", () => {
  it("«05/01/99» es 1999; el de este año, este año; el del año que viene, hace un siglo", () => {
    expect(leerFecha("05/01/99", "dmy", 2026)).toBe("1999-01-05");
    expect(leerFecha("05/01/26", "dmy", 2026)).toBe("2026-01-05");
    expect(leerFecha("05/01/27", "dmy", 2026)).toBe("1927-01-05");
  });
});

describe("los lotes", () => {
  it("las dos patas viajan juntas, nada pasa de 25 registros ni de 4 KB, y un gasto normal viaja como antes", () => {
    const base = { n: 2, fecha: "2026-11-06", divisa: "PEN", subcategoria: null, nota: "x".repeat(100) };
    const filas = Array.from({ length: 40 }, (_, i) => ({
      ...base,
      id: crypto.randomUUID(),
      importe: i % 2 ? 5 : -5,
      cuenta: i % 2 ? INTERBANK : BCP,
      ...(i < 30 ? { clase: "transferencia" as const } : { etiquetas: ["viaje"], hora: { hora: "21:30:00" } }),
    }));
    const parejas = Array.from({ length: 15 }, (_, i): [number, number] => [i * 2, i * 2 + 1]);
    const lotes = armarLotes(filas, parejas, () => "eeeeeeee-0000-4000-8000-000000000001");
    expect(lotes.reduce((a, l) => a + registrosDe(l), 0)).toBe(40);
    expect(lotes.flatMap((l) => l.transferencias ?? [])).toHaveLength(15);
    for (const l of lotes) {
      expect(registrosDe(l)).toBeLessThanOrEqual(LOTE_MAX_FILAS);
      expect(new TextEncoder().encode(JSON.stringify(l)).length).toBeLessThanOrEqual(LOTE_MAX_BYTES);
    }
    expect(lotes[0]!.filas[0]![7]).toEqual({ h: "21:30:00", e: [0] });
    const [simple] = armarLotes([{ ...base, id: "a", importe: -5, cuenta: BCP }]);
    expect(simple!.filas[0]).toHaveLength(7);
  });

  it("el tipo de Yala y el de los bancos", () => {
    expect(["initial_balance", "adjustment", "receivable", "transfer", "Cargo", "otra cosa"].map(leerTipo)).toEqual(["saldo", "ajuste", "grupo", "transferencia", "gasto", null]);
  });
});

// ─── El Worker ──────────────────────────────────────────────────────────────────────────────────────────────────

/** El reloj de la sesión: 15-ene-2027 a las 08:00 UTC, en Lima las 03:00 del mismo día. */
const AHORA = 1_800_000_000_000;
const VIAJE = "eeeeeeee-0000-4000-8000-000000000001";
const TRANSF_G = "cccccccc-0000-4000-8000-000000000010";
const TRANSF_I = "cccccccc-0000-4000-8000-000000000011";
const AJUSTES = "cccccccc-0000-4000-8000-000000000012";
const id = (n: number) => `ffffffff-0000-4000-8000-${String(n).padStart(12, "0")}`;

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  sb.seed("accounts", ana, [
    { sync_id: BCP, name: "BCP", currency_code: "PEN", is_archived: false },
    { sync_id: INTERBANK, name: "Interbank", currency_code: "PEN", is_archived: false },
    { sync_id: AHORRO_USD, name: "Ahorro USD", currency_code: "USD", is_archived: false },
    { sync_id: VISA, name: "Visa", currency_code: "PEN", type: "Tarjeta de crédito", is_archived: false },
    { sync_id: VISA_USD, name: "Visa dólares", currency_code: "USD", type: "Tarjeta de crédito", parent_account_id: VISA, is_archived: false },
  ]);
  const cat = (n: number) => `bbbbbbbb-0000-4000-8000-00000000000${n}`;
  sb.seed("categories", ana, [
    { sync_id: cat(1), name: "Comida", is_income: false },
    { sync_id: cat(2), name: "Otros", is_income: false },
    { sync_id: cat(3), name: "Otros ingresos", is_income: true },
  ]);
  sb.seed("subcategories", ana, [
    { sync_id: RESTAURANTES, name: "Restaurantes", category_ref: cat(1) },
    { sync_id: TRANSF_G, name: "Transferencia entre cuentas", category_ref: cat(2), is_default_seed: true },
    { sync_id: TRANSF_I, name: "Transferencia entre cuentas", category_ref: cat(3), is_default_seed: true },
    { sync_id: AJUSTES, name: "Ajustes de saldo", category_ref: cat(2), is_default_seed: true },
  ]);
  sb.seed("tags", ana, [{ sync_id: VIAJE, name: "viaje", is_active: true }]);
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2026-11-01", base: "USD", rates: { USD: 1, PEN: 3.4 }, timestamp: "2026-11-01T06:00:00Z" }]);
  sb.seed("tx_items", ana, [
    { sync_id: id(900), date: "2020-01-01T05:00:00.000Z", local_day: "2020-01-01", amount: 700, currency_code: "PEN", account_ref: INTERBANK, balance_adjustment_type: "initial_balance" },
  ]);
}
const abrir = (responder?: (l: Llamada) => Response | undefined) => montar({ ahoraMs: AHORA, sembrar, ...(responder ? { responder } : {}) });
const sinFuncion = () => Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });

describe("confirmar, en el Worker", () => {
  it("cada cosa con su función: saldo inicial, devolución, cena con etiqueta y hora, y la transferencia con sus dos patas", async () => {
    const { browser, llamadas } = await abrir();
    const res = await post(browser, "/api/importar/confirmar", {
      cuentas: [BCP, INTERBANK, AHORRO_USD],
      subs: [RESTAURANTES],
      etiquetas: [VIAJE],
      filas: [
        [id(1), "2026-11-01", 5000, 0, -1, "Saldo inicial", "PEN", { k: "saldo", h: "00:00:00" }],
        [id(2), "2026-11-05", 20, 0, 0, "La Mar", "PEN"],
        [id(3), "2026-11-07", -25, 2, 0, "Cena", "USD", { h: "21:30:00", e: [0], r: 3.751, m: "PEN", n: "prioritaria" }],
      ],
      transferencias: [[id(50), [id(4), "2026-11-06", -500, 0, -1, "Ahorro", "PEN"], [id(5), "2026-11-06", 500, 1, -1, "Ahorro", "PEN"]]],
    });
    expect(await res.json()).toMatchObject({ creados: 5, errores: 0 });
    expect(llamadas.map((l) => l.fn)).toEqual(["web_set_initial_balance", "web_upsert_tx_item", "web_upsert_tx_item", "web_create_transfer"]);
    expect(llamadas[0]!.args).toMatchObject({ p_account_id: BCP, p_tx_id: id(1) });
    expect(plano(llamadas[0]!.args.p_fields)).toMatchObject({ amount: "5000.0000", date: "2026-11-01T05:00:00.000Z", subcategory_ref: AJUSTES });
    expect(plano(llamadas[1]!.args.p_fields)).toMatchObject({ amount: "20.0000", subcategory_ref: RESTAURANTES });
    // Las 21:30 en Lima; la tasa del archivo y no la del día.
    expect(plano(llamadas[2]!.args.p_fields)).toMatchObject({
      date: "2026-11-08T02:30:00.000Z",
      local_day: "2026-11-07",
      tag_refs: [VIAJE],
      need_override: "prioritaria",
      amount_in_preferred_currency: "-93.7750",
      exchange_rate: "3.75100000",
      is_exchange_rate_provisional: false,
    });
    const t = llamadas[3]!.args;
    expect([t.p_pair_id, t.p_out_id, t.p_in_id]).toEqual([id(50).toUpperCase(), id(4), id(5)]);
    expect(plano(t.p_out_fields)).toMatchObject({ amount: "-500.0000", account_ref: BCP, subcategory_ref: TRANSF_G });
    expect(plano(t.p_in_fields)).toMatchObject({ amount: "500.0000", account_ref: INTERBANK, subcategory_ref: TRANSF_I });
  });

  it("un gasto de 1999 entra; uno de pasado mañana, no; la hora con zona cae en su día", async () => {
    const { browser, llamadas } = await abrir();
    const res = await post(browser, "/api/importar/confirmar", {
      cuentas: [BCP],
      subs: [],
      filas: [
        [id(1), "1999-01-05", -5, 0, -1, "", ""],
        [id(2), "2027-01-17", -5, 0, -1, "", ""],
        [id(3), "2026-11-10", -5, 0, -1, "", "", { h: "02:00:00", z: 0 }],
      ],
    });
    expect(((await res.json()) as { resultados: { estado: string }[] }).resultados.map((r) => r.estado)).toEqual(["creado", "error", "creado"]);
    expect(plano(llamadas[1]!.args.p_fields)).toMatchObject({ date: "2026-11-10T02:00:00.000Z", local_day: "2026-11-09" });
  });

  it("los ajustes y las transferencias sueltas, con web9_03; sin ella, esa fila falla y el resto entra", async () => {
    const lote = { cuentas: [BCP], subs: [], filas: [[id(1), "2026-11-09", -12, 0, -1, "Ajuste", "PEN", { k: "ajuste" }], [id(2), "2026-11-09", -8, 0, -1, "", "PEN", { k: "suelta" }], [id(3), "2026-11-09", -3, 0, -1, "Pan", "PEN"]] };
    const con = await abrir();
    expect(await (await post(con.browser, "/api/importar/confirmar", lote)).json()).toMatchObject({ creados: 3 });
    expect(con.llamadas.map((l) => [l.fn, l.args.p_type])).toEqual([["web_import_special", "adjustment"], ["web_import_special", "transfer"], ["web_upsert_tx_item", undefined]]);
    const sin = await abrir((l) => (l.fn === "web_import_special" ? sinFuncion() : undefined));
    expect(await (await post(sin.browser, "/api/importar/confirmar", lote)).json()).toMatchObject({ creados: 1, errores: 2 });
  });

  it("reintentar un lote no repite nada, y un lote mal hecho es 400", async () => {
    const { browser, llamadas } = await abrir();
    const res = await post(browser, "/api/importar/confirmar", { cuentas: [INTERBANK], subs: [], filas: [[id(900), "2020-01-01", 700, 0, -1, "", "PEN", { k: "saldo" }]] });
    expect(await res.json()).toMatchObject({ creados: 0, ya_estaban: 1 });
    expect(llamadas).toEqual([]);
    const fila = [id(1), "2026-11-09", -5, 0, -1, "", ""];
    for (const extras of [{ k: "otra" }, { h: "9:00" }, { e: [0] }, { r: -1 }, { n: "lujo" }, []]) {
      expect((await post(browser, "/api/importar/confirmar", { cuentas: [BCP], subs: [], filas: [[...fila, extras]] })).status).toBe(400);
    }
    // Las dos patas en la misma cuenta.
    expect((await post(browser, "/api/importar/confirmar", { cuentas: [BCP], subs: [], filas: [], transferencias: [[id(50), fila, [id(2), "2026-11-09", 5, 0, -1, "", ""]]] })).status).toBe(400);
  });
});

describe("previsualizar, en el Worker", () => {
  it("los saldos iniciales que ya hay, aunque estén fuera del rango; un rango de años enteros vale", async () => {
    const { browser } = await abrir();
    const res = await post(browser, "/api/importar/previsualizar", { desde: "1999-01-05", hasta: "2026-11-14" });
    expect(res.status).toBe(200);
    expect(((await res.json()) as { saldos: unknown }).saldos).toEqual({ [INTERBANK]: 700 });
  });

  it("las tarjetas con sus líneas y si la nube admite ajustes", async () => {
    const con = await abrir((l) => (l.fn === "web_import_special_ready" ? Response.json({ ready: true }) : undefined));
    expect(await (await post(con.browser, "/api/importar/previsualizar", { capacidades: true })).json()).toMatchObject({ tarjetas: [[VISA, VISA_USD]], especiales: true });
    const sin = await abrir(sinFuncion);
    expect(await (await post(sin.browser, "/api/importar/previsualizar", { capacidades: true })).json()).toMatchObject({ especiales: false });
  });
});
