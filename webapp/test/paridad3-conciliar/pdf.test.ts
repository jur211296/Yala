/**
 * CTA-09 y CTA-10 sin interfaz: abrir un PDF con contraseña y sacar las imágenes de uno escaneado. Los PDF de `pdfs.json` son de
 * mentira (dos gastos inventados), hechos con pypdf en cada cifrado de la norma y con el Quartz de macOS.
 */
import { describe, expect, it } from "vitest";
import { leerMovimientos, esEscaneo, hacenFalta, leerPdf, leerPdfConHuecos, paginasEscaneadas, PdfIlegible } from "../../src/client/app/estadoDeCuentaPdf";
import { md5, rc4 } from "../../src/client/app/pdfCifrado";
import pdfs from "./pdfs.json";

const bytes = (k: keyof typeof pdfs) => Uint8Array.from(atob(pdfs[k]), (c) => c.charCodeAt(0));
const hex = (b: Uint8Array) => [...b].map((x) => x.toString(16).padStart(2, "0")).join("");
const NOVIEMBRE = { desde: "2026-11-01", hasta: "2026-11-30" };
const leidas = async (k: keyof typeof pdfs, clave?: string) => leerMovimientos(await leerPdf(bytes(k), 60, clave), { periodo: NOVIEMBRE, tarjeta: false }).filas.map((f) => [f.dia, f.monto, f.crudo]);
const DOS = [["2026-11-03", -50, "WONG BENAVIDES"], ["2026-11-14", -22, "TAMBO MIRAFLORES"]];
const motivo = async (p: Promise<unknown>) => p.then(() => "abrió", (e) => (e instanceof PdfIlegible ? e.motivo : String(e)));

describe("CTA-10 · un PDF con contraseña", () => {
  it("MD5 y RC4 dan los valores de sus normas", () => {
    const t = new TextEncoder();
    expect(hex(md5(new Uint8Array(0)))).toBe("d41d8cd98f00b204e9800998ecf8427e");
    expect(hex(md5(t.encode("12345678901234567890123456789012345678901234567890123456789012345678901234567890")))).toBe("57edf4a22be3c955ac49da2e2107b67a");
    expect(hex(rc4(t.encode("Key"), t.encode("Plaintext")))).toBe("bbf316e8d940af0ad3");
  });

  it.each([["RC4-40", "clave1", "admin"], ["RC4-128", "clave1", "admin"], ["AES-128", "clave1", "admin"], ["quartz", "clave1", "admin"], ["AES-256-R5", "clave ñ1", "dueño"], ["AES-256", "clave ñ1", "dueño"]] as const)(
    "%s: pide la contraseña, dice si no es la suya y con ella lee los movimientos",
    async (k, clave, administrador) => {
      expect(await motivo(leerPdf(bytes(k)))).toBe("cifrado");
      expect(await motivo(leerPdf(bytes(k), 60, "otra"))).toBe("clave_incorrecta");
      expect(await leidas(k, clave)).toEqual(DOS);
      expect(await leidas(k, administrador)).toEqual(DOS);
    },
  );

  it("si solo restringe imprimir o copiar, se abre sin pedirla", async () => {
    expect(await leidas("solo_permisos")).toEqual(DOS);
  });
});

describe("CTA-09 · un PDF escaneado", () => {
  it("no trae texto, y sus páginas salen como imágenes: un JPEG tal cual y otra en puntos", async () => {
    expect(await motivo(leerPdf(bytes("escaneado")))).toBe("sin_texto");
    const { total, paginas } = await paginasEscaneadas(bytes("escaneado"), 10);
    expect([total, paginas.length, paginas[0]!.caja]).toEqual([2, 2, [0, 0, 400, 300]]);
    expect([...paginas[0]!.imagenes[0]!.jpeg!.slice(0, 3)]).toEqual([0xff, 0xd8, 0xff]);
    expect(paginas[0]!.imagenes[0]!.matriz).toEqual([400, 0, 0, 300, 0, 0]);
    const { ancho, alto, rgba } = paginas[1]!.imagenes[0]!.puntos!;
    const punto = (x: number, y: number) => [...rgba.slice((y * ancho + x) * 4, (y * ancho + x) * 4 + 4)];
    expect([ancho, alto, punto(0, 0), punto(20, 20)]).toEqual([80, 60, [255, 255, 255, 255], [200, 0, 0, 255]]);
  });

  it("con contraseña también, y como mucho las páginas que se piden", async () => {
    expect(await motivo(leerPdf(bytes("escaneado_clave")))).toBe("cifrado");
    const { total, paginas } = await paginasEscaneadas(bytes("escaneado_clave"), 1, "clave1");
    expect([total, paginas.length, paginas[0]!.imagenes[0]!.jpeg![0]]).toEqual([2, 1, 0xff]);
  });

  it("con páginas de texto y una escaneada en medio (con su «Página 2 de 4» en texto), dice cuál no leyó; la que solo lleva un logo no cuenta", async () => {
    const { paginas, sinLeer } = await leerPdfConHuecos(bytes("mixto"));
    expect([paginas.map((p) => p.length > 0), sinLeer]).toEqual([[true, true, true, false], [2]]);
    const suya = await paginasEscaneadas(bytes("mixto"), 60, undefined, sinLeer);
    expect(suya.paginas.map((p) => [p.numero, p.imagenes.length, esEscaneo(p)])).toEqual([[2, 1, true]]);
  });

  it("una imagen que no se sabe abrir no desaparece: la página cuenta como sin leer", async () => {
    const texto = Buffer.from(bytes("mixto")).toString("latin1").replaceAll("/DCTDecode", "/JPXDecode");
    const { paginas } = await paginasEscaneadas(new Uint8Array(Buffer.from(texto, "latin1")), 60);
    expect([paginas[1]!.imagenes.length, paginas[1]!.sinAbrir.length, esEscaneo(paginas[1]!), hacenFalta(paginas[1]!, paginas[1]!.sinAbrir)]).toEqual([0, 1, true, true]);
    expect(hacenFalta(paginas[3]!, paginas[3]!.sinAbrir)).toBe(false);
  });
});
