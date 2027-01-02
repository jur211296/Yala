/** YAL-857 · los préstamos con personas en la web: qué cuentan (EST-04), apuntarlos (PAGO-15) y seguirlos (PAGO-16). */
import { readdirSync, readFileSync } from "node:fs";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { SETTLEMENT_RECEIVED_NAMES, SETTLEMENT_SENT_NAMES } from "../../../shared-core/src/logic/groups";
import { pagosDePrestamo, prestamos, type PagoConElla } from "../../src/worker/lecturas/personas";
import { abrir, AHORROS, BCP, DIEGO, ENVIADA, PAGO, pagoDe, puente, RECIBIDA, WISE, YO, ZONA, type Prestamos } from "./nube";

const preste = pagoDe(PAGO.uno, YO, DIEGO, 500, "2027-01-03", { is_loan: true, note: "Pasaje" });
const NUEVO = "abababab-0000-4000-8000-000000000001";
const ABONO = "abababab-0000-4000-8000-000000000002";
const mes = async (n: Prestamos) => {
  const { ingresos, gastos } = (await n.leer("/api/estadisticas?periodo=mes")).resumen;
  return { ingresos, gastos };
};
const cuenta = (n: Prestamos, id: string) => n.vivas("tx_items").filter((t) => t.account_ref === id).reduce((s, t) => s + Number(t.amount), 0);
const persona = async (n: Prestamos, nombre = "Diego") => {
  const { personas } = await n.leer("/api/grupos");
  const { id } = [...personas.activas, ...personas.liquidadas].find((p: { nombre: string }) => p.nombre === nombre);
  return n.leer(`/api/grupos/detalle?id=${id}`);
};

describe("EST-04 · prestar no es gastar", () => {
  const conPuente = (pagos: ReturnType<typeof pagoDe>[], filas: ReturnType<typeof puente>, mas: Parameters<typeof abrir>[0] = {}) => abrir({ pagos, sembrarMas: (s, ana) => s.seed("tx_items", ana, filas), ...mas });

  it("prestas S/ 500 desde el iPhone: ni el gasto ni el ingreso del mes cambian", async () => {
    const antes = await mes(await abrir());
    expect(await mes(await conPuente([preste], puente(1, PAGO.uno, "2027-01-03", -500, BCP)))).toEqual(antes);
    // Sin la marca es un pago cualquiera: cuenta por los dos lados, como hasta ahora.
    const pago = await mes(await conPuente([{ ...preste, is_loan: false }], puente(1, PAGO.uno, "2027-01-03", -500, BCP)));
    expect(pago).toEqual({ ingresos: antes.ingresos + 500, gastos: antes.gastos + 500 });
  });

  it("la devolución entera tampoco cuenta; un abono que paga además otra cosa, sí", async () => {
    const antes = await mes(await abrir());
    const con = (importe: number) => conPuente([preste, pagoDe(PAGO.dos, DIEGO, YO, importe, "2027-01-10")], [...puente(1, PAGO.uno, "2027-01-03", -500, BCP), ...puente(2, PAGO.dos, "2027-01-10", importe, BCP)]);
    expect(await mes(await con(500))).toEqual(antes);
    expect(await mes(await con(600))).toEqual({ ingresos: antes.ingresos + 600, gastos: antes.gastos + 600 });
  });

  it("tampoco en la Comparativa, y los saldos no cambian", async () => {
    const base = await abrir();
    const n = await conPuente([preste], puente(1, PAGO.uno, "2027-01-03", -500, BCP));
    const comparativa = (x: Prestamos) => x.leer("/api/reportes/comparativa");
    expect(await comparativa(base)).toHaveProperty("periodo");
    expect(await comparativa(n)).toEqual(await comparativa(base));
    expect(cuenta(n, BCP)).toBe(cuenta(base, BCP) - 500);
  });

  it("sin las columnas del préstamo cuenta como antes; si Grupos no contesta, se aparta todo pago de grupo", async () => {
    const antes = await mes(await abrir());
    const filas = puente(1, PAGO.uno, "2027-01-03", -500, BCP);
    expect((await mes(await conPuente([preste], filas, { sinColumnas: true }))).gastos).toBe(antes.gastos + 500);
    const n = await conPuente([{ ...preste, is_loan: false }, { ...preste, sync_id: PAGO.dos }], filas);
    n.sinGrupos(true);
    expect(await mes(n)).toEqual(antes);
  });

  it("la regla: los préstamos y lo que devuelve uno entero", () => {
    const pago = (id: string, deMi: boolean, importe: number, dia: string, esPrestamo = false): PagoConElla => ({ id, deMi, importe, divisa: "PEN", fecha: `2027-01-${dia}T12:00:00Z`, esPrestamo, fechaAcordada: null, nota: null });
    const lista = [pago("viejo", false, 50, "01"), pago("p", true, 500, "03", true), pago("a", false, 200, "05"), pago("b", false, 400, "08"), pago("mio", true, 30, "09")];
    expect([...pagosDePrestamo(lista)].sort()).toEqual(["a", "p"]);
    expect(prestamos(lista)[0]!.abonos.map((x) => [x.pago, x.importe])).toEqual([["a", 200], ["b", 300]]);
    expect(pagosDePrestamo([pago("suelto", false, 200, "05")]).size).toBe(0);
  });
});

describe("PAGO-15 · apuntar un préstamo", () => {
  const datos = { grupo: ZONA.diego, id: NUEVO, de: YO, a: DIEGO, importe: 500, divisa: "PEN", fecha: "2027-01-15T17:00:00.000Z", nota: "Matrícula", para: "2027-02-01T17:00:00.000Z" };

  it("«Le presté» con cuenta: Diego te debe 500 más, sale de tu cuenta y el gasto del mes no cambia", async () => {
    const n = await abrir();
    const antes = { mes: await mes(n), bcp: cuenta(n, BCP) };
    expect(await n.pedir("/api/grupos/prestamo", datos)).toEqual([201, { estado: "hecho" }]);
    expect(await n.pedir("/api/personas/cuenta", { grupo: ZONA.diego, pago: NUEVO, cuenta: BCP })).toEqual([200, { pago: NUEVO }]);
    const d = await persona(n);
    expect(d.prestamos).toEqual([expect.objectContaining({ id: NUEVO, sentido: "lePreste", pendiente: 500, fechaAcordada: datos.para, nota: "Matrícula" })]);
    expect(d.filas).toEqual([{ divisa: "PEN", importe: 600, sentido: "teDebe" }]);
    expect(cuenta(n, BCP)).toBe(antes.bcp - 500);
    expect(await mes(n)).toEqual(antes.mes);
    const registro = n.vivas("tx_items").at(-1)!;
    expect(registro).toMatchObject({ amount: -500, note: "Matrícula", local_day: "2027-01-15", subcategory_ref: ENVIADA, split_settlement_id: null });
  });

  it("«Me prestó» entra a la cuenta, y no es un ingreso", async () => {
    const n = await abrir();
    const antes = await mes(n);
    await n.pedir("/api/grupos/prestamo", { ...datos, de: DIEGO, a: YO, para: null });
    await n.pedir("/api/personas/cuenta", { grupo: ZONA.diego, pago: NUEVO, cuenta: BCP });
    expect(n.vivas("tx_items").at(-1)).toMatchObject({ amount: 500, subcategory_ref: RECIBIDA });
    expect((await persona(n)).prestamos).toEqual([expect.objectContaining({ sentido: "mePresto", fechaAcordada: null })]);
    expect(await mes(n)).toEqual(antes);
  });

  it("repetirlo no duplica ni el préstamo ni el registro", async () => {
    const n = await abrir();
    for (const _ of [1, 2]) {
      await n.pedir("/api/grupos/prestamo", datos);
      await n.pedir("/api/personas/cuenta", { grupo: ZONA.diego, pago: NUEVO, cuenta: BCP });
    }
    expect(n.pagos()).toHaveLength(1);
    expect(n.vivas("tx_items").filter((t) => t.note === "Matrícula")).toHaveLength(1);
  });

  it("la cuenta tiene que ser tuya y de esa moneda; el pago, tuyo", async () => {
    const n = await abrir({ pagos: [preste] });
    for (const x of [WISE, "aaaaaaaa-0000-4000-8000-000000000009", "aaaaaaaa-0000-4000-8000-0000000000ff"]) {
      expect(await n.pedir("/api/personas/cuenta", { grupo: ZONA.diego, pago: PAGO.uno, cuenta: x })).toEqual([400, expect.objectContaining({ campo: "cuenta" })]);
    }
    expect((await n.pedir("/api/personas/cuenta", { grupo: "SplitGroup-ajeno", pago: PAGO.uno, cuenta: BCP }))[0]).toBe(403);
    expect((await n.pedir("/api/personas/cuenta", { grupo: ZONA.diego, pago: PAGO.dos, cuenta: BCP }))[0]).toBe(404);
  });

  it("sin web9_16 el préstamo queda y la cuenta se dice pendiente; y lo de antes sigue contando", async () => {
    const n = await abrir({ sin9_16: true });
    expect((await n.pedir("/api/grupos/prestamo", datos))[0]).toBe(201);
    expect(await n.pedir("/api/personas/cuenta", { grupo: ZONA.diego, pago: NUEVO, cuenta: BCP })).toEqual([409, expect.objectContaining({ error: "escritura_apagada" })]);
    expect((await persona(n)).prestamos).toHaveLength(1);
    expect((await n.leer("/api/estadisticas?periodo=mes")).resumen).toBeTruthy();
  });

  it("el formulario: una fecha ilegible no pasa, y un gateway que rechaza lo dice", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/grupos/prestamo", { ...datos, para: "pronto" })).toEqual([400, { error: "entrada", campo: "para" }]);
    n.rechazar({ ok: false, error: "not_allowed", detail: "person" });
    expect(await n.pedir("/api/grupos/prestamo", datos)).toEqual([403, { error: "no_permitido", motivo: "persona" }]);
    expect(n.pagos()).toEqual([]);
  });
});

describe("PAGO-16 · abonar, mover la fecha y recordar", () => {
  it("abona S/ 200 de 500: faltan 300, entran en Ahorros y no son ingreso", async () => {
    const n = await abrir({ pagos: [preste] });
    const antes = { mes: await mes(n), ahorros: cuenta(n, AHORROS) };
    await n.pedir("/api/grupos/pago", { grupo: ZONA.diego, id: ABONO, de: DIEGO, a: YO, importe: 200, divisa: "PEN", fecha: "2027-01-15T17:00:00.000Z", nota: "" });
    await n.pedir("/api/personas/cuenta", { grupo: ZONA.diego, pago: ABONO, cuenta: AHORROS });
    expect((await persona(n)).prestamos).toEqual([expect.objectContaining({ abonado: 200, pendiente: 300 })]);
    expect(cuenta(n, AHORROS)).toBe(antes.ahorros + 200);
    expect(await mes(n)).toEqual(antes.mes);
  });

  it("la fecha se mueve y se quita", async () => {
    const n = await abrir({ pagos: [preste] });
    const mover = (para: unknown) => n.pedir("/api/grupos/prestamo-fecha", { grupo: ZONA.diego, id: PAGO.uno, para });
    expect((await mover("2027-03-01T17:00:00.000Z"))[1]).toEqual({ estado: "hecho" });
    expect((await persona(n)).prestamos[0].fechaAcordada).toBe("2027-03-01T17:00:00.000Z");
    await mover(null);
    expect((await persona(n)).prestamos[0].fechaAcordada).toBeNull();
    expect((await mover(undefined))[0]).toBe(400);
  });
});

describe("la ficha", () => {
  const APP = new URL("../../src/client/app/", import.meta.url);
  const cargar = () => import(/* @vite-ignore */ new URL("PrestamosPersona.tsx", APP).href);
  const pinta = async (n: Prestamos, nombre?: string) => {
    const { Prestamos: Bloque } = await cargar();
    return renderToStaticMarkup(createElement(Bloque, { data: await persona(n, nombre), filtro: "todos" })).replace(/<[^>]+>/g, "|").replace(/\|+/g, "|").replace(/[\u00a0\u202f]/g, " ");
  };

  it("sin préstamos ofrece apuntar uno; con la persona archivada, nada", async () => {
    const n = await abrir();
    expect(await pinta(n, "Rosa")).toContain("Le presté|Me prestó");
    expect(await pinta(n, "Viejo")).toBe("");
  });

  it("lo que le prestaste se abona, se recuerda y se le mueve la fecha; lo que te prestó, solo se abona", async () => {
    const mio = await pinta(await abrir({ pagos: [preste] }));
    for (const x of ["Registrar abono", "Recordarle", "Fecha para devolver"]) expect(mio).toContain(x);
    const suyo = await pinta(await abrir({ pagos: [pagoDe(PAGO.uno, DIEGO, YO, 80, "2027-01-03", { is_loan: true })] }));
    expect(suyo).toContain("Registrar abono");
    expect(suyo).not.toContain("Recordarle");
  });

  it("con dos préstamos, el abono se ofrece en el más viejo, que es el que paga", async () => {
    const html = await pinta(await abrir({ pagos: [preste, pagoDe(PAGO.dos, YO, DIEGO, 90, "2027-01-08", { is_loan: true })] }));
    expect(html.match(/Registrar abono/g)).toHaveLength(1);
    expect(html.indexOf("Registrar abono")).toBeLessThan(html.indexOf("90.00"));
  });

  it("el recordatorio habla con el nombre de quien prestó", async () => {
    const { textoDeRecordatorio } = await cargar();
    const d = await persona(await abrir({ pagos: [preste, pagoDe(PAGO.dos, DIEGO, YO, 200, "2027-01-10")] }));
    const texto = textoDeRecordatorio(d.prestamos[0], "Ana").replace(/[\u00a0\u202f]/g, " ");
    expect(texto).toMatch(/^Ana te prestó S\/ 500\.00 · 3 ene\.? · Pasaje\nFaltan S\/ 300\.00\nAbonaste S\/ 200\.00 el 10 ene\.?$/);
    expect(textoDeRecordatorio(d.prestamos[0], "")).toBeNull();
  });
});

it("los nombres de «Liquidación enviada» y «recibida» son los de la app en sus idiomas", () => {
  const RES = new URL("../../../Yala/Resources/", import.meta.url);
  const de = (clave: string) => {
    const out = new Set<string>();
    for (const l of readdirSync(RES).filter((x) => x.endsWith(".lproj"))) {
      const v = new RegExp(`^"subcategory\\.system\\.${clave}" = "(.*)";`, "m").exec(readFileSync(new URL(`${l}/Localizable.strings`, RES), "utf8"))?.[1];
      if (v) out.add(v.toLowerCase());
    }
    return [...out].sort();
  };
  expect([...SETTLEMENT_SENT_NAMES].sort()).toEqual(de("settlementSent"));
  expect([...SETTLEMENT_RECEIVED_NAMES].sort()).toEqual(de("settlementReceived"));
});
