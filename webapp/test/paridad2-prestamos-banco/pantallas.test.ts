/** Lo que se ve de un préstamo del banco: el formulario, terminar, la fila de Planificados y los textos (PAGO-13, 14 y 68). */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { TEXTOS_PRESTAR } from "../../src/client/i18n/areas/cuotas";
import { calendarioDePrestamo, datosDePrestamo, type Prestamo } from "../../src/worker/lecturas/cuotasCalculo";

const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const HOY = "2027-01-15";
const datos = datosDePrestamo(5000, 0.35, 12, "2026-11-10", 500)!;
const LAPTOP: Prestamo = {
  id: "p", nombre: "Laptop", divisa: "PEN", monto: 5000, cuotas: 12, tea: 0.35, cuota: 500, otros_cargos: 11.61, tcea: 0.413, cuenta: "BCP", estado: "activo", pagadas: 2, actual: 3, debes: 4267.3, interes_total: 860.71,
  interes_que_falta: 616.63, proxima: { fecha: "2027-01-10", numero: 3 }, pagado: 1000, termina: "2027-10-10", terminado: null, calendario: calendarioDePrestamo(datos), cuenta_id: "c", subcategoria: "s", primera: "2026-11-10", dia_de_pago: 10,
  guardada: "2027-01-10",
};
const texto = (html: string) => html.replace(/<[^>]+>/g, "|").replace(/\|+/g, "|").replace(/[\u00a0\u202f]/g, " ");
const nada = () => undefined;

describe("lo que se va escribiendo", () => {
  it("uno nuevo empieza en 24 cuotas, con la primera dentro de un mes", async () => {
    const { borradorDePrestamo } = await cargar("Prestamos.tsx");
    expect(borradorDePrestamo(null, HOY, "sub")).toMatchObject({ cuotas: "24", primera: "2027-02-15", dia: 15, pagadas: 0, subcategoria: "sub", desembolso: false, fechaDesembolso: HOY });
  });

  it("el día de pago y la primera cuota van juntos, y las pagadas siguen a la fecha hasta que se tocan", async () => {
    const { borradorDePrestamo, conCuotas, conDia, conPrimera } = await cargar("Prestamos.tsx");
    const b = borradorDePrestamo(null, HOY);
    expect(conDia(b, 31, HOY)).toMatchObject({ dia: 31, primera: "2027-02-28" });
    // El 28 es el 31 recortado: el día de pago sigue siendo el 31.
    expect(conPrimera(conDia(b, 31, HOY), "2027-04-30", HOY).dia).toBe(31);
    const empezado = conPrimera(b, "2026-11-10", HOY);
    expect(empezado).toMatchObject({ dia: 10, pagadas: 3 });
    expect(conCuotas(empezado, "2", HOY).pagadas).toBe(1);
    expect(conCuotas({ ...empezado, pagadas: 1, pagadasTocadas: true }, "12", HOY).pagadas).toBe(1);
  });

  it("abrir uno guardado y guardarlo sin tocar nada manda lo mismo", async () => {
    const { borradorDePrestamo, datosDelPrestamo } = await cargar("Prestamos.tsx");
    expect(datosDelPrestamo(borradorDePrestamo(LAPTOP, HOY), LAPTOP, HOY)).toEqual({ nombre: "Laptop", monto: 5000, tea: 0.35, cuotas: 12, dia: 10, primera: "2026-11-10", pagadas: 2, cuota: 500, cuenta: "c", subcategoria: "s", visto: "2027-01-10" });
  });

  it("dice qué falta, y la cuota del banco igual a la calculada no cuenta como otra", async () => {
    const { borradorDePrestamo, datosDelPrestamo } = await cargar("Prestamos.tsx");
    const b = { ...borradorDePrestamo(null, HOY), nombre: "Crédito", monto: "10,000", tea: "18.5", cuenta: "c" };
    expect(datosDelPrestamo(b, null, HOY)).toMatchObject({ monto: 10000, tea: 0.185, cuota: null });
    expect(datosDelPrestamo({ ...b, cuotaBanco: "494.88" }, null, HOY).cuota).toBeNull();
    expect(datosDelPrestamo({ ...b, cuotaBanco: "510" }, null, HOY).cuota).toBe(510);
    expect(datosDelPrestamo({ ...b, desembolso: true }, null, HOY).desembolso).toEqual({ fecha: HOY, nota: "Desembolso · Crédito" });
    expect(datosDelPrestamo({ ...b, tea: "" }, null, HOY)).toBe("tea");
    expect(datosDelPrestamo({ ...b, tea: "", sinIntereses: true }, null, HOY).tea).toBe(0);
    expect(datosDelPrestamo({ ...b, cuotas: "361" }, null, HOY)).toBe("cuotas");
    expect(datosDelPrestamo({ ...b, cuenta: "" }, null, HOY)).toBe("faltan");
    expect(datosDelPrestamo({ ...b, cuotaBanco: "x" }, null, HOY)).toBe("faltan");
  });
});

describe("terminar y eliminar", () => {
  // La hoja mira quién la abrió: sin navegador, nadie.
  beforeAll(() => {
    vi.stubGlobal("document", { activeElement: null });
    vi.stubGlobal("HTMLElement", class {});
  });
  afterAll(() => void vi.unstubAllGlobals());
  const hoja = async (p: Prestamo) => texto(renderToStaticMarkup(createElement((await cargar("Prestamos.tsx")).HojaTerminarPrestamo, { p, onCerrar: nada, onEditar: nada, onTerminado: nada })));
  it("dice el gasto de hoy y el interés que se ahorra; sin intereses, solo el gasto", async () => {
    expect(await hoja(LAPTOP)).toContain("Yala registra hoy un gasto de S/ 4,267.30 por lo que debes y apaga el préstamo. Te ahorras S/ 616.63 de interés.");
    expect(await hoja({ ...LAPTOP, interes_que_falta: 0 })).not.toContain("Te ahorras");
  });
  it("sin categoría lleva a editarlo", async () => {
    const h = await hoja({ ...LAPTOP, subcategoria: null });
    expect(h).toContain("elige su categoría");
    expect(h).toContain("|Editar préstamo|");
    expect(h).not.toContain("|Terminar|");
  });
  it("eliminar dice cuántas van pagadas y que los registros se quedan", async () => {
    const h = texto(renderToStaticMarkup(createElement((await cargar("Prestamos.tsx")).HojaBorrarPrestamo, { p: LAPTOP, onCerrar: nada, onBorrado: nada })));
    expect(h).toContain("2 de 12 cuotas pagadas");
    expect(h).toContain("Los registros de las cuotas que ya pagaste se quedan.");
  });
});

describe("la fila de Planificados", () => {
  it("«Cuota 9 de 24 · Debes S/ 6,200.00»; fuera del préstamo, solo lo que debes; y terminado", async () => {
    const { textoDePrestamo } = await cargar("cuotasPiezas.tsx");
    const p = { cuota: 9, cuotas: 24, debes: 6200, fraccion: 8 / 24, terminado: false };
    const t = (x: object) => textoDePrestamo({ ...p, ...x }, "PEN").replace(/[\u00a0\u202f]/g, " ");
    expect([t({}), t({ cuota: null }), t({ terminado: true })]).toEqual(["Cuota 9 de 24 · Debes S/ 6,200.00", "Debes S/ 6,200.00", "Terminado"]);
  });
});

describe("los textos", () => {
  it("cada idioma dice los importes que recibe", () => {
    for (const [idioma, x] of Object.entries(TEXTOS_PRESTAR)) {
      const m = x.terminarMensaje("CAPITAL", "INTERES");
      expect(m, idioma).toContain("CAPITAL");
      expect(m, idioma).toContain("INTERES");
      for (const f of [x.terminarSinInteres, x.pagoFinal, x.debes, x.termina, x.tcea, x.desembolsoNota, x.desembolsoRegistro]) expect(f("DATO"), idioma).toContain("DATO");
    }
  });
});
