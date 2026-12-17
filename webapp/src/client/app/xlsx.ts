/**
 * El Excel de «Exportar», armado en el navegador (lote 15 de la auditoría del 16-dic-2026). Port de `XLSXWriter`
 * (`Yala/Utils/XLSXWriter.swift`), sin dependencias: un ZIP sin comprimir con sus CRC y seis XML.
 *
 * Lo mismo que la app: una hoja con el nombre «Registros» en el idioma, la cabecera en negrita, `amount`, `split_total`
 * y `exchange_rate` como número y `date` como fecha de Excel (estilo `yyyy-mm-dd`), para que la hoja sume y ordene sin
 * convertir. Una celda que no se lee como su tipo se queda como texto. Los textos van en `sharedStrings.xml`.
 *
 * Así vuelve a entrar por «Importar» de la app, que lee estas mismas cabeceras.
 */

export type TipoDeCelda = "text" | "number" | "date";

/** El tipo de cada columna por su cabecera (`XLSXWriter.cellKinds(forHeaders:)`). */
export function tiposDeCelda(cabeceras: readonly string[]): TipoDeCelda[] {
  return cabeceras.map((h) => {
    const k = h.trim().toLowerCase();
    if (k === "amount" || k === "split_total" || k === "exchange_rate") return "number";
    return k === "date" ? "date" : "text";
  });
}

/**
 * El valor de una celda numérica como lo guarda Excel («-12.5»), o `null`. El texto entero tiene que ser el número (signo
 * opcional, dígitos y como mucho un punto): «1.234.567» no lo es (`numberValue`).
 */
export function valorNumerico(texto: string): string | null {
  const m = /^(-?)(\d+)(?:\.(\d+))?$/.exec(texto.trim());
  if (!m) return null;
  const entero = m[2]!.replace(/^0+(?=\d)/, "");
  const decimales = (m[3] ?? "").replace(/0+$/, "");
  const cuerpo = decimales ? `${entero}.${decimales}` : entero;
  return cuerpo === "0" ? "0" : `${m[1]}${cuerpo}`;
}

/** Días desde el 30-dic-1899 de una fecha «AAAA-MM-DD», contados en UTC (es un día, no un instante), o `null`. */
export function serialDeExcel(texto: string): number | null {
  const m = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(texto.trim());
  if (!m) return null;
  const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
  const t = Date.UTC(y, mo - 1, d);
  const f = new Date(t);
  if (f.getUTCFullYear() !== y || f.getUTCMonth() !== mo - 1 || f.getUTCDate() !== d) return null;
  return Math.round((t - Date.UTC(1899, 11, 30)) / 86_400_000);
}

/** Excel rechaza el libro si el nombre de la hoja lleva `[ ] : * ? / \`, pasa de 31 caracteres o está vacío. */
export function nombreDeHoja(nombre: string): string {
  const limpio = [...nombre.replace(/[[\]:*?/\\]/g, "").trim()].slice(0, 31).join("");
  return limpio || "Sheet1";
}

/** Fuera los caracteres que XML 1.0 no admite, y escapados los cinco que significan algo. */
export function escaparXml(s: string): string {
  return s
    .replace(/[^\t\n\r\u0020-\uD7FF\uE000-\uFFFD\u{10000}-\u{10FFFF}]/gu, "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

function letraDeColumna(i: number): string {
  let out = "";
  for (let n = i; n >= 0; n = Math.floor(n / 26) - 1) out = String.fromCharCode(65 + (n % 26)) + out;
  return out;
}

const XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
const MAIN = "http://schemas.openxmlformats.org/spreadsheetml/2006/main";
const REL = "http://schemas.openxmlformats.org/officeDocument/2006/relationships";
const PKG = "http://schemas.openxmlformats.org/package/2006";

/** La hoja y sus textos compartidos (`XLSXWriter.worksheet`). */
export function hoja(cabeceras: readonly string[], filas: readonly (readonly string[])[], tipos = tiposDeCelda(cabeceras)): { xml: string; textos: string[] } {
  const textos: string[] = [];
  const texto = (ref: string, v: string, estilo = "") => {
    textos.push(v);
    return `<c r="${ref}" t="s"${estilo}><v>${textos.length - 1}</v></c>`;
  };
  let datos = `<row r="1">${cabeceras.map((h, i) => texto(`${letraDeColumna(i)}1`, h, ' s="1"')).join("")}</row>`;
  filas.forEach((fila, f) => {
    const r = f + 2;
    datos += `<row r="${r}">`;
    fila.forEach((v, i) => {
      if (i >= cabeceras.length) return;
      const ref = `${letraDeColumna(i)}${r}`;
      const tipo = tipos[i] ?? "text";
      const n = tipo === "number" ? valorNumerico(v) : null;
      const d = tipo === "date" ? serialDeExcel(v) : null;
      if (n !== null) datos += `<c r="${ref}"><v>${n}</v></c>`;
      else if (d !== null) datos += `<c r="${ref}" s="2"><v>${d}</v></c>`;
      else datos += texto(ref, v);
    });
    datos += "</row>";
  });
  return { xml: `${XML}<worksheet xmlns="${MAIN}"><sheetData>${datos}</sheetData></worksheet>`, textos };
}

function partes(cabeceras: readonly string[], filas: readonly (readonly string[])[], nombre: string): [string, string][] {
  const { xml, textos } = hoja(cabeceras, filas);
  return [
    [
      "[Content_Types].xml",
      `${XML}<Types xmlns="${PKG}/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/><Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/></Types>`,
    ],
    ["_rels/.rels", `${XML}<Relationships xmlns="${PKG}/relationships"><Relationship Id="rId1" Type="${REL}/officeDocument" Target="xl/workbook.xml"/></Relationships>`],
    [
      "xl/workbook.xml",
      `${XML}<workbook xmlns="${MAIN}" xmlns:r="${REL}"><sheets><sheet name="${escaparXml(nombreDeHoja(nombre))}" sheetId="1" r:id="rId1"/></sheets></workbook>`,
    ],
    [
      "xl/_rels/workbook.xml.rels",
      `${XML}<Relationships xmlns="${PKG}/relationships"><Relationship Id="rId1" Type="${REL}/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="${REL}/styles" Target="styles.xml"/><Relationship Id="rId3" Type="${REL}/sharedStrings" Target="sharedStrings.xml"/></Relationships>`,
    ],
    [
      "xl/styles.xml",
      `${XML}<styleSheet xmlns="${MAIN}"><numFmts count="1"><numFmt numFmtId="164" formatCode="yyyy\\-mm\\-dd"/></numFmts><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts><fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/><xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs></styleSheet>`,
    ],
    ["xl/worksheets/sheet1.xml", xml],
    [
      "xl/sharedStrings.xml",
      `${XML}<sst xmlns="${MAIN}" count="${textos.length}" uniqueCount="${textos.length}">${textos.map((t) => `<si><t xml:space="preserve">${escaparXml(t)}</t></si>`).join("")}</sst>`,
    ],
  ];
}

// ─── El ZIP, sin comprimir ─────────────────────────────────────────────────────────────────────────────────────

const TABLA_CRC = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();

export function crc32(bytes: Uint8Array): number {
  let c = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) c = TABLA_CRC[(c ^ bytes[i]!) & 0xff]! ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

/** Un ZIP con las entradas guardadas tal cual (método 0), que es lo más simple que Excel y Numbers abren. */
export function zip(entradas: readonly [string, Uint8Array][]): Uint8Array {
  const enc = new TextEncoder();
  const locales: Uint8Array[] = [];
  const centrales: Uint8Array[] = [];
  let desplazamiento = 0;
  // 1-ene-1980, la fecha más temprana de DOS: el archivo no lleva la hora en que se armó.
  const FECHA = (0 << 9) | (1 << 5) | 1;
  for (const [nombre, datos] of entradas) {
    const n = enc.encode(nombre);
    const crc = crc32(datos);
    const local = new DataView(new ArrayBuffer(30));
    local.setUint32(0, 0x04034b50, true);
    local.setUint16(4, 20, true);
    local.setUint16(6, 0x0800, true); // nombres en UTF-8
    local.setUint16(8, 0, true);
    local.setUint16(10, 0, true);
    local.setUint16(12, FECHA, true);
    local.setUint32(14, crc, true);
    local.setUint32(18, datos.length, true);
    local.setUint32(22, datos.length, true);
    local.setUint16(26, n.length, true);
    local.setUint16(28, 0, true);
    locales.push(new Uint8Array(local.buffer), n, datos);

    const central = new DataView(new ArrayBuffer(46));
    central.setUint32(0, 0x02014b50, true);
    central.setUint16(4, 20, true);
    central.setUint16(6, 20, true);
    central.setUint16(8, 0x0800, true);
    central.setUint16(10, 0, true);
    central.setUint16(12, 0, true);
    central.setUint16(14, FECHA, true);
    central.setUint32(16, crc, true);
    central.setUint32(20, datos.length, true);
    central.setUint32(24, datos.length, true);
    central.setUint16(28, n.length, true);
    central.setUint32(42, desplazamiento, true);
    centrales.push(new Uint8Array(central.buffer), n);
    desplazamiento += 30 + n.length + datos.length;
  }
  const tamCentral = centrales.reduce((s, b) => s + b.length, 0);
  const fin = new DataView(new ArrayBuffer(22));
  fin.setUint32(0, 0x06054b50, true);
  fin.setUint16(8, entradas.length, true);
  fin.setUint16(10, entradas.length, true);
  fin.setUint32(12, tamCentral, true);
  fin.setUint32(16, desplazamiento, true);
  const todo = [...locales, ...centrales, new Uint8Array(fin.buffer)];
  const out = new Uint8Array(todo.reduce((s, b) => s + b.length, 0));
  let i = 0;
  for (const b of todo) {
    out.set(b, i);
    i += b.length;
  }
  return out;
}

/** El libro entero: cabeceras, filas (texto sin escapar) y el nombre de la hoja. */
export function buildXlsx(cabeceras: readonly string[], filas: readonly (readonly string[])[], nombreDeLaHoja: string): Uint8Array {
  const enc = new TextEncoder();
  return zip(partes(cabeceras, filas, nombreDeLaHoja).map(([n, x]) => [n, enc.encode(x)] as [string, Uint8Array]));
}

/**
 * `Yala_Registros_17-dic-2026.xlsx` (`ExportRecordsLogic.fileName`): la palabra y la fecha corta del idioma, sin lo que un
 * nombre de archivo lleva mal (puntos, comas, barras, dos puntos y espacios).
 */
export function nombreDelArchivo(palabra: string, hoy: string, idioma: string, extension: string): string {
  const [y, m, d] = hoy.split("-").map(Number) as [number, number, number];
  const fecha = new Intl.DateTimeFormat(idioma, { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, d)));
  const limpio = (s: string) => s.split(/[ /\\:.,\u00A0\u202F]+/).filter(Boolean).join("-");
  return `Yala_${limpio(palabra)}_${limpio(fecha)}.${extension}`;
}
