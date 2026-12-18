/**
 * El aviso de un envío de grupo que falla con la hoja ya cerrada (YAL-564). Antes, el error se quedaba en la hoja cerrada
 * y nadie lo veía: la persona creía que el gasto o el pago se había guardado.
 */
import { readFileSync } from "node:fs";
import { afterEach, describe, expect, it, vi } from "vitest";
import { cerrarAvisoDeEnvio, enviarDesdeHoja, envioFallidoActual } from "../../src/client/app/envioDesdeHoja";

afterEach(() => cerrarAvisoDeEnvio());

const falla = (msg = "red") => () => Promise.reject(new Error(msg));
const texto = (err: unknown) => `No se pudo: ${(err as Error).message}`;

describe("enviarDesdeHoja", () => {
  it("con la hoja abierta, el error va a la hoja como siempre y no sale aviso", async () => {
    const enLaHoja = vi.fn();
    await enviarDesdeHoja({ viva: { current: true }, titulo: "Nuevo gasto", enviar: falla(), alFallar: enLaHoja, textoDe: texto });
    expect(enLaHoja).toHaveBeenCalledOnce();
    expect(envioFallidoActual()).toBeNull();
  });

  it("con la hoja cerrada, sale el aviso con qué era y por qué falló (sin el arreglo, no salía nada)", async () => {
    const enLaHoja = vi.fn();
    await enviarDesdeHoja({ viva: { current: false }, titulo: "Nuevo gasto", detalle: "Cena · S/ 86.40", enviar: falla(), alFallar: enLaHoja, textoDe: texto });
    expect(enLaHoja).not.toHaveBeenCalled();
    expect(envioFallidoActual()).toMatchObject({ titulo: "Nuevo gasto", detalle: "Cena · S/ 86.40", error: "No se pudo: red", reintentando: false, hecho: null });
    expect(envioFallidoActual()?.reintentar).toBeTypeOf("function");
  });

  it("reintentar reenvía lo mismo: si sale bien, dice lo de la hoja; si vuelve a fallar, el aviso sigue con el error nuevo", async () => {
    let intentos = 0;
    const onDone = vi.fn();
    const enviar = async () => {
      intentos += 1;
      if (intentos < 3) throw new Error(`intento ${intentos}`);
      onDone("Gasto añadido");
    };
    await enviarDesdeHoja({ viva: { current: false }, titulo: "Nuevo gasto", enviar, alFallar: vi.fn(), textoDe: texto, hecho: "Gasto añadido" });
    await envioFallidoActual()!.reintentar!();
    expect(envioFallidoActual()).toMatchObject({ error: "No se pudo: intento 2", hecho: null, reintentando: false });
    await envioFallidoActual()!.reintentar!();
    expect(onDone).toHaveBeenCalledWith("Gasto añadido");
    expect(envioFallidoActual()).toMatchObject({ hecho: "Gasto añadido" });
    expect(intentos).toBe(3);
  });

  it("lo que no lleva id propio (el borrador de la boleta) avisa sin ofrecer reintentar", async () => {
    await enviarDesdeHoja({ viva: { current: false }, titulo: "Dividir una boleta", enviar: falla(), alFallar: vi.fn(), textoDe: texto, reintentable: false });
    expect(envioFallidoActual()).toMatchObject({ reintentar: null });
  });

  it("si sale bien con la hoja cerrada, no hay aviso", async () => {
    const onDone = vi.fn();
    await enviarDesdeHoja({ viva: { current: false }, titulo: "Saldar", enviar: async () => onDone(), alFallar: vi.fn(), textoDe: texto });
    expect(onDone).toHaveBeenCalledOnce();
    expect(envioFallidoActual()).toBeNull();
  });
});

describe("todas las hojas que guardan y se pueden cerrar pasan por el aviso", () => {
  const leer = (f: string) => readFileSync(new URL(`../../src/client/app/${f}`, import.meta.url), "utf8");
  const cuerpo = (src: string, desde: string) => {
    const i = src.indexOf(desde);
    expect(i, desde).toBeGreaterThan(-1);
    const j = src.indexOf("\nexport function ", i + desde.length);
    const k = src.indexOf("\nfunction ", i + desde.length);
    return src.slice(i, Math.min(...[j, k].filter((x) => x > 0), src.length));
  };
  it.each([
    ["Grupos.tsx", "function ExpenseSheet(", "/api/grupos/gasto"],
    ["Grupos.tsx", "export function SettleSheet(", "/api/grupos/pago"],
    ["GrupoGestion.tsx", "export function NuevoGrupoHoja(", "/api/grupos/nuevo"],
    ["GrupoGestion.tsx", "export function AjustesHoja(", "/api/grupos/ajustes"],
    ["GrupoGestion.tsx", "export function EditarGastoHoja(", "/api/grupos/gasto-editar"],
    ["GrupoGestion.tsx", "export function AccionesDeGasto(", "/api/grupos/gasto-borrar"],
    ["DividirBoleta.tsx", "export function DividirBoleta(", "/api/grupos/gasto-exacto"],
    ["DividirBoleta.tsx", "export function DividirBoleta(", "/api/borradores"],
  ])("%s · %s → %s", (f, desde, ruta) => {
    const src = cuerpo(leer(f), desde);
    expect(src).toContain(ruta);
    expect(src).toContain("useHojaViva()");
    expect(src).toContain("enviarDesdeHoja(");
  });
  it("el aviso lo pinta el Shell, en cualquier pantalla", () => {
    expect(leer("Shell.tsx")).toContain("<AvisoDeEnvio />");
    expect(leer("Grupos.tsx")).toMatch(/export function AvisoDeEnvio\(\)[\s\S]*?role="alert"/);
  });
});
