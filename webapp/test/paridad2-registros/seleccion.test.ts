/** Elegir y cambiar varios, sin pantalla (YAL-849): los casos de `RecordBulkActionLogicTests` y `BulkEditLogic` de la app. */
import { describe, expect, it, vi } from "vitest";
import type { Elegible } from "../../src/worker/lecturas/registros";
import { ApiError, borrarRegistros, type LoElegido, type Movimiento } from "../../src/client/app/api";
import { parteEscrita, textoDeParte } from "../../src/client/app/apuntar/parteEscrita";
import { alternar, fechaEnLaFila, mensajeDeBorrado, monedaDelMonto, pendientes, porDia, porQueNo, queSeBorra, rutaDeRepetidos, textoDeFalloEnLote } from "../../src/client/app/registros/seleccion";

const r = (id: string, importe: number, o: Partial<Elegible> = {}): Elegible => ({ id, dia: "2027-01-14", importe, divisa: "PEN", en_preferida: importe, par: null, de_grupo: false, ...o });
const limpio = (s: string) => s.replace(/\u00a0/g, " ");

describe("marcar", () => {
  it("un día se marca entero y, si ya lo estaba, se quita; lo demás no cambia", () => {
    expect([...alternar(new Set(["x", "a"]), ["a", "b"])].sort()).toEqual(["a", "b", "x"]);
    expect([...alternar(new Set(["x", "a", "b"]), ["a", "b"])]).toEqual(["x"]);
    expect([...alternar(new Set(["x"]), [])]).toEqual(["x"]);
  });

  it("«Seleccionar día» conoce también los registros que aún no se cargaron", () => {
    expect(porDia([r("a", 1), r("b", 1, { dia: "2027-01-13" }), r("c", 1)]).get("2027-01-14")).toEqual(["a", "c"]);
  });
});

describe("la pregunta antes de borrar", () => {
  const sale = r("s", -100, { par: "P" });
  const entra = r("e", 100, { par: "P", dia: "2027-01-10" });

  it("una transferencia se va entera y en la cifra cuenta una vez", () => {
    const b = queSeBorra([sale, entra, r("a", -26)], [sale, entra, r("a", -26)], "PEN");
    expect(b).toMatchObject({ borrables: 3, de_grupo: 0, resumen: { desde: "2027-01-10", hasta: "2027-01-14", total: 126, divisa: "PEN", aprox: false } });
    expect(queSeBorra([sale], [sale, entra], "PEN").ids.sort()).toEqual(["e", "s"]);
    expect(queSeBorra([sale], [sale, entra], "PEN").resumen).toBeNull();
  });

  it("con varias monedas, en la tuya y con «≈»; lo de un grupo se queda y se dice", () => {
    const b = queSeBorra([r("a", -10), r("b", -10, { divisa: "USD", en_preferida: -40 }), r("g", -90, { de_grupo: true })], [], "PEN");
    expect(b).toMatchObject({ ids: ["a", "b"], de_grupo: 1, resumen: { total: 50, aprox: true } });
    const m = mensajeDeBorrado(b);
    expect(limpio(m.cifra!)).toMatch(/^El 14 .*2027 · ≈ S\/ ?50.* en total\.$/);
    expect(m.resto).toMatch(/^1 viene de un grupo y no se borra aquí.*Tendrás unos segundos para deshacerlo\.$/);
    expect(mensajeDeBorrado(queSeBorra([r("g", -90, { de_grupo: true })], [], "PEN"))).toEqual({ cifra: null, resto: "Se borran desde el grupo, para que las cuentas de todos sigan cuadrando." });
  });
});

describe("qué se puede aplicar", () => {
  const e: LoElegido = {
    n: 2, cuentas: ["a"], subcategorias: ["s"], nota: { igual: false }, monto: null, divisas: ["PEN"], divisas_de_grupo: [], lado: "gasto", etiquetas: { todas: [], algunas: [] },
    bloqueos: { cuenta: null, subcategoria: null, etiquetas: null, nota: "grupo", monto: "transferencia_monto" },
  };
  it("solo bloquea lo que se está cambiando", () => {
    expect(porQueNo(e, { subcategoria: "x" }, null)).toBeNull();
    expect(porQueNo(e, { subcategoria: "x", nota: "" }, null)).toBe("grupo");
    expect(porQueNo(e, { monto: 5 }, null)).toBe("transferencia_monto");
  });
  it("un gasto de grupo solo va a una cuenta en su moneda", () => {
    const g = { ...e, divisas_de_grupo: ["PEN"] };
    expect([porQueNo(g, { cuenta: "x" }, "PEN"), porQueNo(g, { cuenta: "x" }, "USD")]).toEqual([null, "grupo"]);
  });
  it("el monto se escribe en la moneda de la cuenta nueva o en la que comparten; si no, no se ofrece", () => {
    expect([monedaDelMonto(e, null), monedaDelMonto(e, "USD"), monedaDelMonto({ ...e, divisas: ["PEN", "USD"] }, null)]).toEqual(["PEN", "USD", null]);
  });
  it("sin nada elegido no hay cambios; la nota vacía sí lo es", () => {
    expect(pendientes({ cuenta: "", subcategoria: "", poner: [], quitar: [] })).toBeNull();
    expect(pendientes({ nota: "" })).toEqual({ nota: "" });
  });
  it("cada rechazo tiene su texto", () => {
    const fallo = (campo: string) => textoDeFalloEnLote(new ApiError(400, { error: "entrada", campo }));
    expect(fallo("transferencia_categoria")).toContain("categoría de transferencias");
    expect(fallo("tasa")).toContain("tipo de cambio");
    expect(textoDeFalloEnLote(new ApiError(409, { error: "escritura_apagada" }))).toContain("todavía no está activado");
  });
});

describe("repetidos", () => {
  const m = (fecha: string) => ({ fecha }) as Movimiento;
  it("la fila dice su fecha solo si el grupo junta días distintos", () => {
    expect(fechaEnLaFila([m("2027-01-14"), m("2027-01-13")], ["monto"])).toBe(true);
    expect(fechaEnLaFila([m("2027-01-14"), m("2027-01-14")], ["monto"])).toBe(false);
    expect(fechaEnLaFila([m("2027-01-14"), m("2027-01-13")], ["monto", "fecha"])).toBe(false);
  });
  it("mira dentro de los filtros puestos", () => {
    expect(rutaDeRepetidos("periodo=mes&cuenta=a", ["monto", "nota"])).toBe("/api/registros/repetidos?periodo=mes&cuenta=a&por=monto%2Cnota");
  });
});

describe("«Mi parte»", () => {
  it("lee lo escrito y dice de dónde sale", () => {
    const p = parteEscrita("equal", "120", "3", "")!;
    expect(p).toEqual({ tipo: "equal", total: 120, valor: 3, de: null });
    expect(limpio(textoDeParte(p, "PEN"))).toBe("Tu parte de S/ 120.00 · ÷ 3 personas");
    expect(parteEscrita("percentage", "120", "12,5", "")).toMatchObject({ valor: 12.5 });
    expect(parteEscrita("shares", "100", "2", "5")).toMatchObject({ valor: 2, de: 5 });
    for (const malo of [parteEscrita("equal", "120", "2,5", ""), parteEscrita("exact", "100", "120", ""), parteEscrita("shares", "100", "6", "5"), parteEscrita("equal", "", "3", "")]) expect(malo).toBeNull();
  });
});

describe("borrar", () => {
  const con = (status: number) => {
    const pedidos: string[] = [];
    vi.stubGlobal("fetch", async (ruta: string, init: { body: string }) => {
      pedidos.push(`${ruta} ${(JSON.parse(init.body) as { ids?: string[] }).ids?.length ?? 1}`);
      return new Response(JSON.stringify({ error: "no_existe" }), { status });
    });
    return pedidos;
  };
  it("uno va por la función de siempre; muchos, de mil en mil", async () => {
    const pedidos = con(200);
    await borrarRegistros(["a"]);
    await borrarRegistros(Array.from({ length: 2334 }, (_, i) => String(i)));
    expect(pedidos).toEqual(["/api/movimientos/borrar 1", "/api/movimientos/varios/borrar 1000", "/api/movimientos/varios/borrar 1000", "/api/movimientos/varios/borrar 334"]);
    vi.unstubAllGlobals();
  });
  it("si ya se borró en otro aparato, está hecho; otro fallo sí se dice", async () => {
    con(404);
    await expect(borrarRegistros(["a"])).resolves.toBeUndefined();
    con(503);
    await expect(borrarRegistros(["a"])).rejects.toBeInstanceOf(ApiError);
    vi.unstubAllGlobals();
  });
});
