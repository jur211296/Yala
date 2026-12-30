/**
 * Exportar en la web da el mismo archivo que el iPhone (YAL-865): los ejemplos de `paridad-exportar-igual`. La app es
 * `ExportRecordsView`, `TransactionsExportService` y `GroupsExportBuilder`.
 */
import { beforeAll, describe, expect, it } from "vitest";
import type { GrupoDetalle, PaginaRegistros } from "../../src/client/app/api";
import { buildCsv, cabeceras, columnasQueSeOfrecen, COLUMNAS, leerParaExportar } from "../../src/client/app/csv";
import { consultaDelArchivo, csvDeMisGrupos, lineaDeCuantos } from "../../src/client/app/registros/exportar";
import type { CuantosSaldran } from "../../src/worker/lecturas/registros";
import { world, type World } from "../fakes";

/** Un `.tsx` se importa por dirección: las pruebas compilan sin JSX. */
const { csvDelGrupo } = (await import(/* @vite-ignore */ new URL("../../src/client/app/GrupoEstadisticas.tsx", import.meta.url).href)) as { csvDelGrupo: (g: GrupoDetalle) => string };

const id = (p: string, n: number) => `${p.repeat(8)}-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [BCP, NEGOCIO, VISA, VISA_USD, GRUPOS, VIEJA] = [1, 2, 3, 4, 5, 6].map((n) => id("a", n)) as [string, string, string, string, string, string];
const [COMIDA, SUELDO] = [id("b", 1), id("b", 2)];

/** Hoy es el 15 de enero de 2027 en Lima: 20 gastos y 1 sueldo este mes en BCP, 40 en «Negocio» (excluida) y uno de hace once años. */
function sembrar(w: World, ana: Parameters<World["supabase"]["seed"]>[1]) {
  const cuenta = (sync_id: string, name: string, over: object = {}) => ({ sync_id, name, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, icon_name: null, color_hex: null, ...over });
  w.supabase.seed("accounts", ana, [
    cuenta(BCP, "BCP"),
    cuenta(NEGOCIO, "Negocio", { exclude_from_statistics: true }),
    cuenta(VISA, "Visa"),
    cuenta(VISA_USD, "Visa dólares", { currency_code: "USD", parent_account_id: VISA }),
    cuenta(GRUPOS, "Grupos PEN", { is_system_account: true }),
    cuenta(VIEJA, "Vieja", { is_archived: true }),
  ]);
  const categoria = (sync_id: string, name: string, is_income = false) => ({ sync_id, name, is_income, is_visible: true, sort_order: 1, icon_name: null, color_hex: null });
  w.supabase.seed("categories", ana, [categoria(COMIDA, "Comida"), categoria(SUELDO, "Sueldo", true)]);
  w.supabase.seed("subcategories", ana, []);
  w.supabase.seed("tags", ana, []);
  w.supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
    // «Registros» de Compartido apagado: la lista esconde lo de los grupos; el archivo de la app, no.
    { key: "includeGroupTransactionsInRecords", value: "false" },
  ]);
  let n = 0;
  const tx = (dia: string, amount: number, account_ref: string, over: object = {}) => {
    n += 1;
    return {
      sync_id: id("d", n), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: `n${n}`, category_ref: COMIDA, subcategory_ref: null, account_ref, tag_refs: null,
      amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null,
      transfer_pair_id: null, split_expense_id: null, split_settlement_id: null, split_lines_raw: null, ...over,
    };
  };
  w.supabase.seed("tx_items", ana, [
    ...Array.from({ length: 20 }, (_, i) => tx(`2027-01-${String((i % 14) + 1).padStart(2, "0")}`, -10 - i, BCP)),
    tx("2027-01-05", 5000, BCP, { category_ref: SUELDO, note: "Sueldo" }),
    ...Array.from({ length: 40 }, (_, i) => tx(`2026-${String((i % 12) + 1).padStart(2, "0")}-10`, -1, NEGOCIO, { note: "negocio" })),
    tx("2015-03-01", -7, VIEJA, { note: "el más viejo" }),
    tx("2026-06-01", -9, VISA_USD, { currency_code: "USD", note: "en dólares" }),
    tx("2027-01-20", -3, BCP, { note: "futuro" }),
  ]);
}

let w: World;
beforeAll(async () => {
  w = await world();
  const ana = w.supabase.addUser({ email: "ana@yala.test" });
  sembrar(w, ana);
  await w.socialLogin(ana);
});

const pedir = async <T>(q: URLSearchParams): Promise<T> => {
  const res = await w.browser.request(`/api/registros?${q}`);
  expect(res.status, String(q)).toBe(200);
  return (await res.json()) as T;
};
const contar = (periodo: string, filtros: Record<string, string> | null = null) => {
  const q = consultaDelArchivo(periodo, filtros);
  q.set("contar", "1");
  return pedir<CuantosSaldran>(q);
};
const exportar = (periodo: string, filtros: Record<string, string> | null = null, limite = "50") =>
  leerParaExportar((cursor) => {
    const q = consultaDelArchivo(periodo, filtros);
    q.set("limite", limite);
    if (cursor) q.set("cursor", cursor);
    return pedir<PaginaRegistros>(q);
  });

describe("REG-06 · con «Solo gastos» el archivo lleva también los ingresos", () => {
  it("un mes con 20 gastos y 1 sueldo exporta 21", async () => {
    expect((await contar("mes")).registros).toBe(21);
    const filas = await exportar("mes");
    expect(filas).toHaveLength(21);
    expect(filas.filter((f) => f.nota === "Sueldo")).toHaveLength(1);
  });
});

describe("REG-07 · las cuentas excluidas de estadísticas también salen", () => {
  it("los 40 de «Negocio», que la lista no enseña", async () => {
    const lista = await pedir<PaginaRegistros>(new URLSearchParams({ periodo: "todo", limite: "200" }));
    expect(lista.movimientos.filter((m) => m.cuenta === "Negocio")).toHaveLength(0);
    expect((await exportar("todo", null, "200")).filter((m) => m.cuenta === "Negocio")).toHaveLength(40);
  });
});

describe("REG-49 · la hoja dice cuántos salen y de qué fechas", () => {
  it("«Todo» es todo el historial hasta hoy, también lo de hace más de diez años y sin lo de fecha futura", async () => {
    const c = await contar("todo");
    expect(c).toMatchObject({ registros: 63, desde: "2015-03-01", hasta: "2027-01-15", incompleto: false });
    expect(await exportar("todo")).toHaveLength(63);
  });

  it("cuenta lo mismo que exporta en cada período y con filtros", async () => {
    for (const [p, f] of [["anio", null], ["2026-01-01_2026-06-30", null], ["todo", { cuenta: BCP }], ["mes", { texto: "sueldo" }]] as const) {
      expect((await exportar(p, f)).length, p).toBe((await contar(p, f)).registros);
    }
    expect((await contar("todo", { cuenta: BCP })).registros).toBe(21);
  });

  it("la línea de abajo: a hoy, entre dos días o ninguno", () => {
    const hoy = "2027-01-15";
    expect(lineaDeCuantos({ registros: 21, desde: "2027-01-01", hasta: hoy, hoy })).toMatch(/^Saldrán 21 registros · del .*2027 a hoy$/);
    expect(lineaDeCuantos({ registros: 1, desde: "2026-06-01", hasta: "2026-06-30", hoy })).toMatch(/^Saldrá 1 registro · del .* al .*$/);
    expect(lineaDeCuantos({ registros: 0, desde: null, hasta: null, hoy })).toBe("Ninguno con estos filtros");
  });
});

describe("REG-50 y REG-52 · sin tope y del más antiguo al más reciente", () => {
  it("la primera fila es la más antigua y la última, la más reciente", async () => {
    const filas = await exportar("todo");
    expect(filas[0]!.fecha).toBe("2015-03-01");
    expect(filas.at(-1)!.fecha).toBe("2027-01-14");
    expect(filas.map((f) => f.fecha)).toEqual(filas.map((f) => f.fecha).sort());
  });

  it("8,200 registros salen todos, y si la nube pide esperar, espera y sigue sin repetir ninguno", async () => {
    const TOTAL = 8_200;
    const esperas: number[] = [];
    let falla = true;
    const filas = await leerParaExportar<{ id: string }>(
      async (cursor) => {
        const desde = Number(cursor ?? 0);
        if (desde === 4_000 && falla) {
          falla = false;
          throw new Error("429");
        }
        const hasta = Math.min(TOTAL, desde + 200);
        return { movimientos: Array.from({ length: hasta - desde }, (_, i) => ({ id: String(desde + i) })), siguiente_cursor: hasta < TOTAL ? String(hasta) : null };
      },
      { esperar: () => 20_000, dormir: async (ms) => void esperas.push(ms) },
    );
    expect(new Set(filas.map((f) => f.id)).size).toBe(TOTAL);
    expect(filas[0]!.id).toBe(String(TOTAL - 1));
    expect(esperas).toEqual([20_000]);
  });

  it("un error que no se arregla esperando corta, y esperar tiene fin", async () => {
    await expect(leerParaExportar(async () => Promise.reject(new Error("400")), { esperar: () => null })).rejects.toThrow("400");
    let intentos = 0;
    await expect(leerParaExportar(async () => (intentos++, Promise.reject(new Error("503"))), { esperar: () => 1, dormir: async () => undefined })).rejects.toThrow("503");
    expect(intentos).toBe(6);
  });
});

describe("REG-53 · la columna «Tarjeta»", () => {
  it("se ofrece con una tarjeta de varias monedas, detrás de la cuenta, y dice su nombre", async () => {
    expect((await contar("todo")).tarjetas).toBe(true);
    expect(columnasQueSeOfrecen(false)).not.toContain("card");
    expect(cabeceras(columnasQueSeOfrecen(true)).slice(3, 5)).toEqual(["account", "card"]);
    const filas = await exportar("todo");
    const de = (nota: string) => filas.find((f) => f.nota === nota)!.columnas!.card;
    expect(de("en dólares")).toBe("Visa");
    expect(de("Sueldo")).toBe("");
    expect(buildCsv(filas.filter((f) => f.nota === "en dólares"), ["account", "card"])).toBe("\uFEFFaccount,card\nVisa dólares,Visa");
    expect(COLUMNAS).toHaveLength(16);
  });
});

describe("REG-51 · «Incluir mis grupos»", () => {
  const grupo = (nombre: string, over: Partial<GrupoDetalle> = {}): GrupoDetalle =>
    ({
      id: nombre, nombre, archivado: false, yo: "yo",
      gastos: [
        { descripcion: "Cena", fecha: "2027-01-10T17:00:00Z", pagadoPor: "Ana", importe: 90, miParte: 30, divisa: "PEN" },
        { descripcion: "Taxi", fecha: "2027-01-02T17:00:00Z", pagadoPor: "Luis", importe: 20, miParte: 10, divisa: "PEN" },
      ],
      pagos: [{ de: "Luis", a: "Ana", fecha: "2027-01-12T17:00:00Z", importe: 15, divisa: "PEN" }],
      miBalance: [{ divisa: "PEN", neto: 35 }],
      ...over,
    }) as unknown as GrupoDetalle;

  it("un solo archivo con las columnas de la app: por nombre, del gasto más antiguo al más reciente, los pagos y mi balance", () => {
    const lineas = csvDeMisGrupos([grupo("Viaje"), grupo("Casa", { pagos: [], miBalance: [] }), grupo("Archivado", { archivado: true })], csvDelGrupo)!.split("\n");
    expect(lineas[0]).toBe("\uFEFFGrupo,Tipo,Fecha,Descripción,De,Para,Pagó,Monto,Mi parte,Moneda");
    expect(lineas.slice(1)).toEqual([
      "Casa,Gasto,2027-01-02,Taxi,,,Luis,20.00,10.00,PEN",
      "Casa,Gasto,2027-01-10,Cena,,,Ana,90.00,30.00,PEN",
      "Viaje,Gasto,2027-01-02,Taxi,,,Luis,20.00,10.00,PEN",
      "Viaje,Gasto,2027-01-10,Cena,,,Ana,90.00,30.00,PEN",
      "Viaje,Pago,2027-01-12,,Luis,Ana,,15.00,,PEN",
      "Viaje,Mi balance,,,,,,35.00,,PEN",
    ]);
  });

  it("sin grupos vivos no hay archivo", () => {
    expect(csvDeMisGrupos([grupo("X", { archivado: true })], csvDelGrupo)).toBeNull();
  });
});
