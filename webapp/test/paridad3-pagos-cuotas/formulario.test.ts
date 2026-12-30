/** Lo que decide el formulario de un pago (YAL-872, `2026-12-29-paridad-pagos-formulario` y `…-avisos-logo-y-grupo`). */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import type { DatosPago, PagoEditable } from "../../src/client/app/api";
import { armarBanco, comercioPorNombre, logoDePago, MARCAS, type Comercio } from "../../src/client/app/logos/comercios";
import { fechaDicha, primerDia, resumenDePago } from "../../src/client/app/pagos/resumen";
import { CADA_MAX as CADA_DEL_SERVIDOR } from "../../src/worker/escrituraPlanificacion";
import type { TipoDeReparto } from "../../src/worker/repartoDePago";
import { DEPA, LUIS, PIA, YO } from "./montaje";

(globalThis as { React?: unknown }).React = (await import("react")).default;
// Con la ruta en una variable: `tsconfig.json`, el del servidor, no compila JSX ni conoce la página.
const cargar = (f: string) => import(/* @vite-ignore */ new URL(`../../src/client/app/${f}`, import.meta.url).href);
interface CompartidoEscrito {
  grupo: string;
  divisa: string;
  tipo: TipoDeReparto;
  participantes: string[];
  valores: Record<string, string>;
}
const { partesEscritas } = (await cargar("pagos/compartido.ts")) as { partesEscritas(c: CompartidoEscrito, total: number | null): Map<string, number> | null };
const { cuadradoDelCentro } = (await cargar("logos/foto.ts")) as { cuadradoDelCentro(ancho: number, alto: number): object };
type Borrador = Record<string, unknown> & { compartido: CompartidoEscrito | null };
const { borradorDePago, CADA_MAX, datosDePago } = (await cargar("PagoDetalle.tsx")) as {
  borradorDePago(p: PagoEditable | null, divisa: string, hoy: string): Borrador;
  CADA_MAX: Record<string, number>;
  datosDePago(b: Borrador, antes: Borrador | null, hoy?: string): DatosPago | string;
};
const HOY = "2026-12-29";
const nuevo = (o: object = {}): Borrador => ({ ...borradorDePago(null, "PEN", HOY), nombre: "Netflix", monto: "45", cuenta: "bcp", subcategoria: "casa", fecha: "2027-01-05", dia_del_mes: 5, dias_elegidos: true, ...o });
const partes: CompartidoEscrito = { grupo: DEPA, divisa: "PEN", tipo: "equal", participantes: [YO, LUIS, PIA], valores: {} };
const guardado: PagoEditable = { id: "p", nombre: "Netflix", monto: 45, divisa: "PEN", tipo: "expense", cuenta: "bcp", subcategoria: "casa", nota: "", recurrente: true, frecuencia: "monthly", cada: 1, fecha: "2027-01-05", hasta: null, dia_del_mes: 5, dias_semana: [], mes_anual: null, dia_anual: null, activo: true, bloqueado: false, suscripcion: true, variable: false, aviso_el_dia: true, aviso_dias_antes: 3, etiquetas: ["t1"], logo: null, foto: null, compartido: null };

describe("el formulario", () => {
  it("PAGO-19, 20, 22 y 23 · una suscripción viaja como tal, y avisa el día y 3 días antes sin tocar nada", () => {
    expect(datosDePago(nuevo({ suscripcion: true, etiquetas: ["t1"] }), null, HOY)).toMatchObject({ suscripcion: true, variable: false, aviso_el_dia: true, aviso_dias_antes: 3, etiquetas: ["t1"], logo: null });
    expect(datosDePago(nuevo({ variable: true, aviso_dias_antes: 0 }), null, HOY)).toMatchObject({ variable: true, aviso_dias_antes: 0 });
    // Un ingreso no es una suscripción, aunque el interruptor quedara encendido.
    expect(datosDePago(nuevo({ suscripcion: true, tipo: "income" }), null, HOY)).toMatchObject({ suscripcion: false });
  });
  it("PAGO-28 · sin subcategoría no se guarda", () => expect(datosDePago(nuevo({ subcategoria: "" }), null, HOY)).toBe("subcategoria"));
  it("PAGO-30 · los mismos topes que la app, aquí y en el servidor", () => {
    expect(CADA_MAX).toEqual({ daily: 30, weekly: 12, monthly: 12, yearly: 5 });
    expect(CADA_DEL_SERVIDOR).toEqual(CADA_MAX);
  });
  it("al editar solo viaja lo que cambió", () => {
    const antes = borradorDePago(guardado, "PEN", HOY);
    expect(datosDePago({ ...antes }, antes)).toEqual({});
    expect(datosDePago({ ...antes, suscripcion: false, etiquetas: [] }, antes)).toEqual({ suscripcion: false, etiquetas: [] });
    expect(datosDePago({ ...antes, logo: "none", foto: "x.jpg" }, antes)).toEqual({ foto: "x.jpg" });
    const conFoto = { ...antes, logo: "none", foto: "x.jpg" };
    expect(datosDePago({ ...conFoto, logo: null, foto: null }, conFoto)).toEqual({ foto: null, logo: null });
  });
});

describe("PAGO-26 y 52 · la frase", () => {
  it("«S/ 45 cada mes, el día 5. Primer pago: 5 ene»", () => {
    const frase = resumenDePago(nuevo() as never, "S/ 45.00", false, HOY)!;
    expect(frase).toMatch(/^S\/ 45\.00 .*5.*5 ene/);
    expect(frase).not.toMatch(/\.\./);
    expect(resumenDePago(nuevo() as never, "S/ 45.00", true, HOY)).toMatch(/^≈ S\/ 45\.00/);
    expect(resumenDePago(nuevo() as never, null, false, HOY)).toBeNull();
  });
  it("el primer día es el del calendario, no el de la fecha elegida", () => {
    expect(primerDia(nuevo({ fecha: "2026-12-29", dia_del_mes: 5 }) as never)).toBe("2027-01-05");
    expect(primerDia(nuevo({ fecha: "2027-01-01", frecuencia: "weekly", dias_semana: [2] }) as never)).toBe("2027-01-04");
    expect(primerDia(nuevo({ recurrente: false, fecha: "2027-01-09" }) as never)).toBe("2027-01-09");
    expect(fechaDicha("2027-01-05", "2027-01-01")).toMatch(/^5 ene$/);
  });
});

describe("PAGO-24 · compartido", () => {
  it("Internet de S/ 120 entre 3 son S/ 40 tuyos; cuenta y subcategoría, opcionales", () => {
    expect([...partesEscritas(partes, 120)!]).toEqual([[YO, 4000], [LUIS, 4000], [PIA, 4000]]);
    const d = datosDePago(nuevo({ monto: "120", cuenta: "", subcategoria: "", comparte: true, compartido: partes }), null, HOY) as DatosPago;
    expect(d).toMatchObject({ monto: 120, compartido: { grupo: DEPA, divisa: "PEN", tipo: "equal", participantes: [YO, LUIS, PIA], valores: {} } });
    expect(d).not.toHaveProperty("cuenta");
    expect(d).not.toHaveProperty("etiquetas");
  });
  it("pide el grupo, y un reparto que cuadre", () => {
    expect(datosDePago(nuevo({ comparte: true }), null, HOY)).toBe("grupo");
    expect(datosDePago(nuevo({ comparte: true, compartido: { ...partes, tipo: "percentage", valores: { [YO]: "50", [LUIS]: "20" } } }), null, HOY)).toBe("reparto");
    expect([...partesEscritas({ ...partes, tipo: "percentage", valores: { [YO]: "50", [LUIS]: "50" } }, 120)!]).toEqual([[YO, 6000], [LUIS, 6000]]);
  });
  it("cambiar el total manda también el reparto; dejar de compartirlo vuelve al monto entero", () => {
    const antes: Borrador = { ...borradorDePago({ ...guardado, monto: 40, compartido: { grupo: DEPA, total: 120, tipo: "equal", participantes: [], valores: {} } }, "PEN", HOY), compartido: partes };
    expect(antes.monto).toBe("120");
    expect(datosDePago({ ...antes, nombre: "Fibra" }, antes)).toEqual({ nombre: "Fibra" });
    expect(datosDePago({ ...antes, monto: "150" }, antes)).toMatchObject({ monto: 150, compartido: { participantes: [YO, LUIS, PIA] } });
    expect(datosDePago({ ...antes, comparte: false, compartido: null }, antes)).toMatchObject({ monto: 120, compartido: null, cuenta: "bcp" });
  });
});

describe("PAGO-25 · el logo", () => {
  const app = (f: string) => readFileSync(new URL(`../../../Yala/App/Logic/${f}`, import.meta.url), "utf8");
  const banco = armarBanco(JSON.parse(app("MerchantLogos/MerchantCatalog.json")) as Comercio[]);
  it("Netflix sale con el suyo sin elegir nada; lo guardado manda", () => {
    expect(logoDePago(banco, null, "Netflix")).toMatchObject({ id: "netflix" });
    expect(logoDePago(banco, "none", "Netflix")).toBeNull();
    expect(logoDePago(banco, "spotify", "Netflix")).toMatchObject({ id: "spotify" });
    // Un comercio que ya no está en el banco: el automático.
    expect(logoDePago(banco, "no-existe", "Netflix")).toMatchObject({ id: "netflix" });
    expect(comercioPorNombre(banco, "Pago a mi hermana")).toBeNull();
  });
  it("todos los comercios con imagen la tienen en la app", () => {
    const falta = banco.lista.filter((c) => c.logo).filter((c) => {
      try {
        return !readFileSync(new URL(`../../../Yala/Assets.xcassets/${c.logo}.imageset/Contents.json`, import.meta.url)).length;
      } catch {
        return true;
      }
    });
    expect(falta.length).toBeLessThan(banco.lista.length);
    if (falta.length !== banco.lista.filter((c) => c.logo).length) expect(falta).toEqual([]);
  });
  it("las iniciales y el color de las suscripciones son los de la app", () => {
    const deLaApp = Object.fromEntries([...app("SubscriptionBrandCatalog.swift").matchAll(/id: "(\w+)"[^)]*?monogram: "([^"]+)"[^)]*?(?:colorHex|hex): "(#\w+)"/g)].map((m) => [m[1]!, [m[2]!, m[3]!]]));
    expect(Object.keys(deLaApp).length).toBeGreaterThan(10);
    expect(MARCAS).toEqual(deLaApp);
  });
  it("la foto se recorta al cuadrado del centro", () => expect(cuadradoDelCentro(900, 600)).toEqual({ x: 150, y: 0, lado: 600 }));
});
