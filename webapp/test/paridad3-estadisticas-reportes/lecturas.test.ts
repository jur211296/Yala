/** La Comparativa con filtros (EST-49, YAL-876), por la ruta de verdad y contra la nube falsa: lo que suma una fila es lo que abre en Registros. */
import { expect, it } from "vitest";
import type { Comparativa } from "../../src/worker/lecturas/comparativa";
import { cta, id, leer, montar, mov } from "../paridad3-estadisticas-resumen/nube";

const visa = { account_ref: id("Visa") };
const txs = [
  mov("Mercado", "2026-11-10", -200, visa),
  mov("Cena", "2026-12-10", -350, visa),
  mov("Taxi", "2026-12-12", -40, { ...visa, category_ref: id("Transporte"), subcategory_ref: id("Taxi") }),
  mov("Con el BCP", "2026-11-11", -900),
  mov("Con el BCP", "2026-12-11", -800),
  mov("Sueldo", "2026-12-01", 3000),
];

it("solo la tarjeta Visa, de noviembre a diciembre", async () => {
  const w = await montar({ txs, extra: { accounts: [cta("Visa", { type: "Tarjeta de crédito" })] } });
  const d = await leer<Comparativa>(w, "/api/reportes/comparativa", { periodo: "mes", cuenta: id("Visa"), niveles: "tipo,categoria" });
  expect(d.neto).toMatchObject({ actual: -390, anterior: -200 });
  expect(d.arbol.map((n) => n.clave)).toEqual(["gasto"]);
  expect(Object.fromEntries(d.arbol[0]!.hijos.map((n) => [n.nombre, [n.importe, n.anterior]]))).toEqual({ Comida: [-350, -200], Transporte: [-40, null] });
  // «Comida» en Registros, con el filtro puesto: los mismos 350, no los 1 150 de todas las cuentas.
  const r = await leer<{ gastos?: number; resumen?: { gastos: number } }>(w, "/api/registros/resumen", { periodo: "mes", cuenta: id("Visa"), categoria: id("Comida") });
  expect((r.resumen ?? r).gastos).toBe(350);
});
