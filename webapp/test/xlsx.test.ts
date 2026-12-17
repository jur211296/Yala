/**
 * El Excel de «Exportar», armado en el navegador (lote 15 de la auditoría del 16-dic-2026). Port de `XLSXWriter`: los casos
 * son los de `XLSXWriterTests` (las partes del libro, la cabecera en negrita, número y fecha por columna, lo que no se lee
 * como su tipo se queda en texto, el nombre de la hoja y el escape de XML) y el nombre de archivo de
 * `ExportRecordsLogicTests`. El ZIP se vuelve a abrir aquí, entrada por entrada, con su CRC.
 */
import { describe, expect, it } from "vitest";
import { buildXlsx, crc32, escaparXml, hoja, nombreDeHoja, nombreDelArchivo, serialDeExcel, tiposDeCelda, valorNumerico, zip } from "../src/client/app/xlsx";

/** Las entradas de un ZIP sin comprimir, leídas desde el directorio central como haría Excel. */
function abrir(bytes: Uint8Array): Map<string, string> {
  const v = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const fin = bytes.length - 22;
  expect(v.getUint32(fin, true)).toBe(0x06054b50);
  const n = v.getUint16(fin + 10, true);
  let p = v.getUint32(fin + 16, true);
  const dec = new TextDecoder();
  const out = new Map<string, string>();
  for (let i = 0; i < n; i++) {
    expect(v.getUint32(p, true)).toBe(0x02014b50);
    const metodo = v.getUint16(p + 10, true);
    const crc = v.getUint32(p + 16, true);
    const tam = v.getUint32(p + 20, true);
    const largo = v.getUint16(p + 28, true);
    const local = v.getUint32(p + 42, true);
    const nombre = dec.decode(bytes.subarray(p + 46, p + 46 + largo));
    expect(metodo).toBe(0);
    expect(v.getUint32(local, true)).toBe(0x04034b50);
    const inicio = local + 30 + v.getUint16(local + 26, true) + v.getUint16(local + 28, true);
    const datos = bytes.subarray(inicio, inicio + tam);
    expect(crc32(datos), nombre).toBe(crc);
    out.set(nombre, dec.decode(datos));
    p += 46 + largo;
  }
  return out;
}

describe("el ZIP", () => {
  it("el CRC-32 de siempre", () => {
    expect(crc32(new TextEncoder().encode("123456789"))).toBe(0xcbf43926);
    expect(crc32(new Uint8Array())).toBe(0);
  });

  it("vuelve a abrirse con sus nombres en UTF-8", () => {
    const enc = new TextEncoder();
    const z = abrir(zip([["a.txt", enc.encode("hola")], ["ñ/ü.xml", enc.encode("<x/>")]]));
    expect([...z.entries()]).toEqual([["a.txt", "hola"], ["ñ/ü.xml", "<x/>"]]);
  });
});

describe("el libro (`XLSXWriter`)", () => {
  const cab = ["date", "amount", "currency", "note", "exchange_rate", "split_total"];
  const filas = [
    ["2027-01-10", "-20.00", "USD", "Libro <usado> & \"caro\"", "3.75", ""],
    ["2027-01-11", "1.234.567", "PEN", "Ojo\u0001", "abc", "90.00"],
    ["no es fecha", "0.00", "PEN", "", "", ""],
  ];
  const libro = abrir(buildXlsx(cab, filas, "Registros"));

  it("las siete partes de la app", () => {
    expect([...libro.keys()].sort()).toEqual([
      "[Content_Types].xml", "_rels/.rels", "xl/_rels/workbook.xml.rels", "xl/sharedStrings.xml", "xl/styles.xml", "xl/workbook.xml", "xl/worksheets/sheet1.xml",
    ]);
    expect(libro.get("xl/workbook.xml")).toContain('<sheet name="Registros" sheetId="1" r:id="rId1"/>');
    expect(libro.get("xl/styles.xml")).toContain('<numFmt numFmtId="164" formatCode="yyyy\\-mm\\-dd"/>');
  });

  it("la cabecera en negrita, como texto compartido", () => {
    expect(libro.get("xl/worksheets/sheet1.xml")).toContain('<c r="A1" t="s" s="1"><v>0</v></c>');
  });

  it("importes y tasas como número, la fecha como fecha, el resto como texto", () => {
    const s = libro.get("xl/worksheets/sheet1.xml")!;
    expect(s).toContain('<c r="A2" s="2"><v>46397</v></c>');
    expect(s).toContain('<c r="B2"><v>-20</v></c>');
    expect(s).toContain('<c r="E2"><v>3.75</v></c>');
    expect(s).toMatch(/<c r="C2" t="s"><v>\d+<\/v><\/c>/);
    // Lo que no se lee como su tipo se queda como texto.
    expect(s).toMatch(/<c r="B3" t="s">/);
    expect(s).toMatch(/<c r="E3" t="s">/);
    expect(s).toMatch(/<c r="A4" t="s">/);
    expect(s).toContain('<c r="F3"><v>90</v></c>');
    expect(s).toContain('<c r="B4"><v>0</v></c>');
  });

  it("los textos, escapados y sin caracteres de control", () => {
    const sst = libro.get("xl/sharedStrings.xml")!;
    expect(sst).toContain("Libro &lt;usado&gt; &amp; &quot;caro&quot;");
    expect(sst).toContain(">Ojo</t>");
    expect(sst).not.toContain("\u0001");
  });

  it("una fila sin celdas de más ni de menos", () => {
    const { xml } = hoja(["a", "b"], [["1", "2", "3"]]);
    expect(xml).not.toContain('r="C2"');
  });
});

describe("las piezas", () => {
  it("el tipo de cada columna por su cabecera", () => {
    expect(tiposDeCelda(["date", "Amount ", "split_total", "exchange_rate", "rate_currency", "time"])).toEqual(["date", "number", "number", "number", "text", "text"]);
  });

  it("un número es el texto entero", () => {
    expect(valorNumerico("-12.50")).toBe("-12.5");
    expect(valorNumerico("0012")).toBe("12");
    expect(valorNumerico("-0.00")).toBe("0");
    expect(valorNumerico("0.0000408163265306")).toBe("0.0000408163265306");
    for (const t of ["", "1.234.567", "1,5", "1e5", "abc", "+5", "."]) expect(valorNumerico(t), t).toBeNull();
  });

  it("la fecha de Excel cuenta desde el 30-dic-1899", () => {
    expect(serialDeExcel("1900-03-01")).toBe(61);
    expect(serialDeExcel("2025-01-01")).toBe(45658);
    expect(serialDeExcel("2027-02-30")).toBeNull();
    expect(serialDeExcel("10/01/2027")).toBeNull();
  });

  it("el nombre de la hoja", () => {
    expect(nombreDeHoja("Reg[is]tros: 2027/01?")).toBe("Registros 202701");
    expect(nombreDeHoja("***")).toBe("Sheet1");
    expect(nombreDeHoja("x".repeat(40))).toHaveLength(31);
  });

  it("el escape de XML", () => {
    expect(escaparXml(`a<b>&"c"'\u0000\u0008\t`)).toBe("a&lt;b&gt;&amp;&quot;c&quot;&apos;\t");
  });

  it("el nombre del archivo (`ExportRecordsLogic.fileName`)", () => {
    expect(nombreDelArchivo("Registros", "2026-12-17", "es-PE", "xlsx")).toMatch(/^Yala_Registros_17-dic-2026\.xlsx$/);
    expect(nombreDelArchivo("Records", "2026-12-17", "en-US", "csv")).toBe("Yala_Records_Dec-17-2026.csv");
  });
});
