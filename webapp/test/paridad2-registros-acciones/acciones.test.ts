/**
 * Qué ofrece el menú de un registro (REG-21), con los casos de `RecordContextActionLogicTests` de la app; lo que lleva una copia
 * (REG-12) y con qué se rellenan el gasto del grupo y el pago planificado.
 */
import { describe, expect, it } from "vitest";
import type { DatosPago, PagoDesdeRegistro } from "../../src/client/app/api";
import { accionesDe } from "../../src/client/app/registros/acciones";
import type { DetalleRegistro, EdicionDeRegistro } from "../../src/worker/lecturas/registros";
import { plano } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { T } from "../paridad2-registros/datos";
import { abrir, BCP, G, pedir, SUB, VIAJE } from "./nube";

// Con la ruta en una variable: `tsconfig.json`, el del servidor, no compila JSX.
const APP = new URL("../../src/client/app/", import.meta.url);
const { nombreDelGasto } = (await import(/* @vite-ignore */ new URL("apuntar/PasarAGrupo.tsx", APP).href)) as {
  nombreDelGasto: (m: { nota: string | null; subcategoria: string | null }) => string;
};
interface Borrador {
  cuenta: string;
}
const { borradorDeRegistro, datosDePago } = (await import(/* @vite-ignore */ new URL("PagoDetalle.tsx", APP).href)) as {
  borradorDeRegistro: (r: PagoDesdeRegistro) => Borrador;
  datosDePago: (b: Borrador, antes: null, hoy?: string) => DatosPago | string;
};

const detalle = (clase: EdicionDeRegistro["clase"], o: { receta?: boolean; pago?: string } = {}) =>
  ({ edicion: { clase, receta: o.receta ?? false } as EdicionDeRegistro, pago_planificado: o.pago ?? null }) satisfies Pick<DetalleRegistro, "edicion" | "pago_planificado">;
const gasto = { tipo: "gasto", gasto_de_grupo: false } as const;
const deGrupo = { tipo: "gasto", gasto_de_grupo: true } as const;

describe("el menú de la fila", () => {
  it("un gasto tuyo: editar, duplicar, repetir, cambiar la categoría y eliminar", () => {
    expect(accionesDe(gasto, detalle("todo"))).toEqual({ editar: true, duplicar: true, recurrente: true, categoria: true, eliminar: "si" });
  });
  it("lo que ya es de un recurrente no se repite", () => {
    expect(accionesDe(gasto, detalle("todo", { pago: "Netflix" }))!.recurrente).toBe(false);
  });
  it("de un grupo: ni se duplica, ni se repite, ni se borra aquí; con tu parte en líneas, tampoco la categoría", () => {
    for (const clase of ["pagado", "parte"] as const) expect(accionesDe(deGrupo, detalle(clase))).toEqual({ editar: true, duplicar: false, recurrente: false, categoria: true, eliminar: "grupo" });
    expect(accionesDe(deGrupo, detalle("pagado", { receta: true }))!.categoria).toBe(false);
    expect(accionesDe(deGrupo, detalle("nada"))).toEqual({ editar: false, duplicar: false, recurrente: false, categoria: false, eliminar: "grupo" });
  });
  it("una transferencia se duplica, sin categoría ni repetición; un ajuste solo se edita y se borra", () => {
    expect(accionesDe({ tipo: "transferencia", gasto_de_grupo: false }, detalle("transferencia"))).toEqual({ editar: true, duplicar: true, recurrente: false, categoria: false, eliminar: "si" });
    expect(accionesDe({ tipo: "ajuste_de_saldo", gasto_de_grupo: false }, detalle("ajuste"))).toEqual({ editar: true, duplicar: false, recurrente: false, categoria: false, eliminar: "si" });
  });
  it("antes de que llegue el detalle solo se adelanta lo de un gasto o un ingreso tuyo", () => {
    expect(accionesDe(gasto, null)).toEqual({ editar: true, duplicar: true, recurrente: false, categoria: true, eliminar: "si" });
    expect(accionesDe(deGrupo, null)).toBeNull();
    expect(accionesDe({ tipo: "transferencia", gasto_de_grupo: false }, null)).toBeNull();
  });
});

describe("corregir la categoría de un registro", () => {
  it("se guarda al elegirla y «Deshacer» la devuelve", async () => {
    const m = await abrir();
    const [estado, r] = await pedir(m, "/api/movimientos/varios/editar", { ids: [T.viaje], cambios: { subcategoria: SUB.taxi } });
    expect([estado, r.cambiados, m.fila(T.viaje).subcategory_ref]).toEqual([200, 1, SUB.taxi]);
    await pedir(m, "/api/movimientos/varios/deshacer", { registros: r.deshacer });
    expect(m.fila(T.viaje).subcategory_ref).toBe(SUB.otros);
  });
  it("también la de tu parte de un gasto de grupo", async () => {
    const m = await abrir();
    expect((await pedir(m, "/api/movimientos/varios/editar", { ids: [G.pia], cambios: { subcategoria: SUB.taxi } }))[0]).toBe(200);
    expect(m.fila(G.pia).subcategory_ref).toBe(SUB.taxi);
  });
});

describe("duplicar", () => {
  it("la copia se crea de una vez con sus etiquetas, su necesidad y «Mi parte»", async () => {
    const m = await abrir();
    const parte = { tipo: "equal", total: 120, valor: 3, de: null };
    expect((await pedir(m, "/api/movimientos/crear", { tipo: "gasto", importe: 40, divisa: "PEN", cuenta: BCP, subcategoria: SUB.otros, nota: "Pizza", fecha: "2027-01-15", etiquetas: [VIAJE], necesidad: "esencial", parte }))[0]).toBe(201);
    const l = m.llamadas.find((x) => x.fn === "web_upsert_tx_item")!;
    expect(l.args.p_sync_id).not.toBe(T.miParte);
    expect(plano(l.args.p_fields)).toMatchObject({ note: "Pizza", local_day: "2027-01-15", tag_refs: [VIAJE], need_override: "esencial", split_type: "equal", split_total_amount: "120.0000", split_my_value: "3.0000" });
  });
});

describe("con qué se rellena", () => {
  it("el gasto del grupo se llama como la nota y, sin ella, como la subcategoría", () => {
    expect(nombreDelGasto({ nota: " Cena \n con Pía ", subcategoria: "Restaurantes" })).toBe("Cena con Pía");
    expect(nombreDelGasto({ nota: null, subcategoria: "Restaurantes" })).toBe("Restaurantes");
    expect(nombreDelGasto({ nota: "", subcategoria: null })).toBe("");
  });
  it("el pago planificado sale cada mes el día del registro, aunque esa fecha ya pasara", () => {
    const b = borradorDeRegistro({ nombre: "Netflix", monto: 44.9, divisa: "PEN", tipo: "expense", cuenta: BCP, subcategoria: SUB.otros, nota: "Netflix", fecha: "2026-11-20" });
    expect(b).toMatchObject({ monto: "44.90", recurrente: true, frecuencia: "monthly", cada: 1, fecha: "2026-11-20", dia_del_mes: 20 });
    expect(datosDePago(b, null)).toMatchObject({ monto: 44.9, fecha: "2026-11-20", dia_del_mes: 20 });
    expect(datosDePago(b, null, "2027-01-15")).toBe("fechaPasada");
    expect(datosDePago({ ...b, cuenta: "" }, null)).toBe("cuenta");
  });
});
