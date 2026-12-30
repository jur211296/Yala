/**
 * Importar registros desde un archivo CSV o Excel (paridad web 1/9): lo que se decide sin navegador ni red, para probarlo
 * con `test/paridad/importar.test.ts`. El Worker (`worker/importar.ts`) usa de aquí `sugerirColumnas` y `huella`, así
 * que la página y el servidor cuentan los duplicados con la misma huella.
 *
 * El camino, como el de la app (`ImportPreviewService`, `ImportDuplicateLogic`):
 *  1. `leerCsv` / `leerXlsx` → una tabla de texto (`aTabla`: la primera fila con algo son las cabeceras).
 *  2. `sugerirColumnas`: qué columna es la fecha, el importe, la nota, la moneda, el tipo, la cuenta, la categoría y la
 *     subcategoría, por el nombre de la cabecera y, si no, por lo que traen las celdas.
 *  3. `prepararFilas`: cada fila, ya con su cuenta y su subcategoría de la nube, o con el motivo por el que no entra.
 *  4. `duplicados`: las filas que ya están (mismo día, importe, moneda, cuenta y nota), CONTANDO: dos cafés iguales en
 *     el archivo y uno en la cuenta → uno es duplicado y el otro entra.
 *  5. `armarLotes`: el envío al Worker en lotes que caben en su tope de 4 KB por petición.
 *
 * Desde YAL-822 un archivo exportado por Yala entra igual que en el iPhone (`TransactionCSVImportService`): el signo es el del
 * archivo (una devolución resta del gasto), el saldo inicial y los ajustes son lo que son, las transferencias se emparejan
 * (`emparejar`, port de `ImportTransferPairingLogic`), cada fila va a una cuenta de su moneda y viajan las etiquetas, la hora, la
 * tasa fija y la necesidad.
 *
 * Sin `window` ni DOM: el Excel se abre con `DecompressionStream`, que tienen los navegadores, Node y los Workers.
 */

// ─── Topes ──────────────────────────────────────────────────────────────────────────────────────────────────────

/** Filas por archivo. Más, se parte en varios: el envío va de 25 en 25 y el Worker limita 120 peticiones por minuto. */
export const IMPORTAR_MAX_FILAS = 2_000;
/** Tamaño del archivo. */
export const IMPORTAR_MAX_BYTES = 5 * 1024 * 1024;
/** Filas por lote al confirmar: cada una es una llamada a la nube y un Worker tiene 50 por petición. */
export const LOTE_MAX_FILAS = 25;
/** Bytes del JSON de un lote: el Worker no lee cuerpos de más de 4 KB. */
export const LOTE_MAX_BYTES = 3_800;
/** Lo que entra de una nota (como `NOTA_MAX` de la escritura de registros). */
export const NOTA_IMPORTADA_MAX = 120;

// ─── Leer el archivo ────────────────────────────────────────────────────────────────────────────────────────────

export type Tabla = { cabeceras: string[]; filas: string[][] };

/** El separador que más se repite fuera de comillas en la primera línea: coma, punto y coma o tabulador. */
function separadorDe(texto: string): string {
  const cuenta: Record<string, number> = { ",": 0, ";": 0, "\t": 0 };
  let comillas = false;
  for (const ch of texto) {
    if (ch === '"') comillas = !comillas;
    else if (!comillas && (ch === "\n" || ch === "\r")) break;
    else if (!comillas && ch in cuenta) cuenta[ch]! += 1;
  }
  const [sep, n] = Object.entries(cuenta).sort((a, b) => b[1] - a[1])[0]!;
  return n > 0 ? sep : ",";
}

/** CSV como lo escriben Excel, Numbers, Google Sheets y los bancos: comillas dobladas, saltos dentro de comillas, BOM. */
export function leerCsv(texto: string): string[][] {
  const t = texto.replace(/^\uFEFF/, "");
  const sep = separadorDe(t);
  const filas: string[][] = [];
  let fila: string[] = [];
  let celda = "";
  let comillas = false;
  for (let i = 0; i < t.length; i++) {
    const ch = t[i]!;
    if (comillas) {
      if (ch === '"') {
        if (t[i + 1] === '"') {
          celda += '"';
          i++;
        } else comillas = false;
      } else celda += ch;
    } else if (ch === '"' && celda === "") comillas = true;
    else if (ch === sep) {
      fila.push(celda);
      celda = "";
    } else if (ch === "\n" || ch === "\r") {
      if (ch === "\r" && t[i + 1] === "\n") i++;
      fila.push(celda);
      filas.push(fila);
      fila = [];
      celda = "";
    } else celda += ch;
  }
  if (celda !== "" || fila.length > 0) {
    fila.push(celda);
    filas.push(fila);
  }
  return filas;
}

/** De las filas crudas a cabeceras y filas: fuera las vacías; la primera con algo son las cabeceras. */
export function aTabla(crudas: string[][]): Tabla {
  const llenas = crudas.map((f) => f.map((c) => c.trim())).filter((f) => f.some((c) => c !== ""));
  const [cabeceras = [], ...filas] = llenas;
  return { cabeceras, filas };
}

const XML_ENT: Record<string, string> = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'" };
function desescapar(s: string): string {
  return s.replace(/&(#x[0-9a-f]+|#\d+|amp|lt|gt|quot|apos);/gi, (_, e: string) => {
    if (e[0] === "#") {
      const n = e[1] === "x" || e[1] === "X" ? parseInt(e.slice(2), 16) : parseInt(e.slice(1), 10);
      return Number.isFinite(n) && n >= 0 && n <= 0x10ffff ? String.fromCodePoint(n) : "";
    }
    return XML_ENT[e.toLowerCase()] ?? "";
  });
}

/** Las entradas que hacen falta de un ZIP (el `.xlsx` es un ZIP), leídas desde su directorio central. */
async function abrirZip(bytes: Uint8Array): Promise<Map<string, string>> {
  const v = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let fin = -1;
  for (let p = bytes.length - 22; p >= Math.max(0, bytes.length - 22 - 0xffff); p--) {
    if (v.getUint32(p, true) === 0x06054b50) {
      fin = p;
      break;
    }
  }
  if (fin < 0) throw new Error("zip");
  const n = v.getUint16(fin + 10, true);
  let p = v.getUint32(fin + 16, true);
  const dec = new TextDecoder();
  const out = new Map<string, string>();
  for (let i = 0; i < n; i++) {
    if (p + 46 > bytes.length || v.getUint32(p, true) !== 0x02014b50) throw new Error("zip");
    const metodo = v.getUint16(p + 10, true);
    const comprimido = v.getUint32(p + 20, true);
    const largo = v.getUint16(p + 28, true);
    const extra = v.getUint16(p + 30, true);
    const comentario = v.getUint16(p + 32, true);
    const local = v.getUint32(p + 42, true);
    const nombre = dec.decode(bytes.subarray(p + 46, p + 46 + largo));
    p += 46 + largo + extra + comentario;
    if (!/^(xl\/workbook\.xml|xl\/_rels\/workbook\.xml\.rels|xl\/sharedStrings\.xml|xl\/worksheets\/[^/]+\.xml)$/.test(nombre)) continue;
    if (local + 30 > bytes.length || v.getUint32(local, true) !== 0x04034b50) throw new Error("zip");
    const inicio = local + 30 + v.getUint16(local + 26, true) + v.getUint16(local + 28, true);
    const datos = bytes.subarray(inicio, inicio + comprimido);
    if (metodo === 0) out.set(nombre, dec.decode(datos));
    else if (metodo === 8) {
      const flujo = new Blob([datos as BlobPart]).stream().pipeThrough(new DecompressionStream("deflate-raw"));
      out.set(nombre, await new Response(flujo).text());
    } else throw new Error("zip");
  }
  return out;
}

/** «AB12» → 27 (la columna, desde 0). */
function columnaDe(ref: string): number {
  const letras = /^[A-Z]+/.exec(ref)?.[0] ?? "";
  let n = 0;
  for (const ch of letras) n = n * 26 + (ch.charCodeAt(0) - 64);
  return n - 1;
}

/** El texto de un `<si>` o de un `<is>`: todos sus `<t>` seguidos (el texto con formato viene troceado en `<r>`). */
function textoDe(xml: string): string {
  return [...xml.matchAll(/<t(?:\s[^>]*)?>([\s\S]*?)<\/t>/g)].map((m) => desescapar(m[1]!)).join("");
}

/**
 * La primera hoja de un `.xlsx`, como filas de texto. Los números van como los guarda Excel («-12.5», «46036»: una
 * fecha es un número de días y la lee `leerFecha`). Lanza si no es un Excel que se pueda abrir.
 */
export async function leerXlsx(bytes: Uint8Array): Promise<string[][]> {
  const zip = await abrirZip(bytes);
  let ruta = "xl/worksheets/sheet1.xml";
  const libro = zip.get("xl/workbook.xml");
  const rels = zip.get("xl/_rels/workbook.xml.rels");
  const primera = libro ? /<sheet\b[^>]*\br:id="([^"]+)"/.exec(libro)?.[1] : undefined;
  if (primera && rels) {
    const rel = new RegExp(`<Relationship\\b[^>]*\\bId="${primera.replace(/[^\w-]/g, "")}"[^>]*>`).exec(rels)?.[0];
    const destino = rel ? /\bTarget="([^"]+)"/.exec(rel)?.[1] : undefined;
    if (destino) ruta = destino.startsWith("/") ? destino.slice(1) : `xl/${destino.replace(/^\.\//, "")}`;
  }
  const hoja = zip.get(ruta) ?? [...zip.entries()].find(([k]) => k.startsWith("xl/worksheets/"))?.[1];
  if (!hoja) throw new Error("hoja");
  const compartidos = [...(zip.get("xl/sharedStrings.xml") ?? "").matchAll(/<si>([\s\S]*?)<\/si>/g)].map((m) => textoDe(m[1]!));
  const filas: string[][] = [];
  for (const f of hoja.matchAll(/<row\b[^>]*?(?:\/>|>([\s\S]*?)<\/row>)/g)) {
    const fila: string[] = [];
    for (const c of (f[1] ?? "").matchAll(/<c\b([^>]*?)(?:\/>|>([\s\S]*?)<\/c>)/g)) {
      const attrs = c[1] ?? "";
      const dentro = c[2] ?? "";
      const ref = /\br="([A-Z]+\d+)"/.exec(attrs)?.[1];
      const col = ref ? columnaDe(ref) : fila.length;
      if (col < 0 || col > 200) continue;
      const tipo = /\bt="(\w+)"/.exec(attrs)?.[1] ?? "n";
      const valor = /<v>([\s\S]*?)<\/v>/.exec(dentro)?.[1];
      let texto = "";
      if (tipo === "s") texto = compartidos[Number(valor)] ?? "";
      else if (tipo === "inlineStr") texto = textoDe(dentro);
      else if (valor !== undefined) texto = desescapar(valor);
      while (fila.length < col) fila.push("");
      fila[col] = texto;
    }
    filas.push(fila);
  }
  return filas;
}

// ─── Qué columna es cada dato ───────────────────────────────────────────────────────────────────────────────────

export const CAMPOS = ["fecha", "importe", "nota", "divisa", "tipo", "cuenta", "categoria", "subcategoria"] as const;
/** Lo que solo trae un archivo de Yala: la página lo enseña si el archivo lo tiene. */
export const CAMPOS_DE_YALA = ["etiquetas", "hora", "tasa", "divisaTasa", "necesidad", "pareja"] as const;
export const TODOS_LOS_CAMPOS = [...CAMPOS, ...CAMPOS_DE_YALA] as const;
export type Campo = (typeof TODOS_LOS_CAMPOS)[number];
/** Campo → índice de su columna en el archivo. Sin la clave: el archivo no lo trae. */
export type Mapeo = Partial<Record<Campo, number>>;

/** Sin tildes, en minúsculas, sin signos: «Descripción » → «descripcion». */
export function normal(s: string): string {
  return s
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();
}

/** Los nombres con que llega cada columna: los de «Exportar» de la app y la web (inglés) y los de los 16 idiomas. */
const SINONIMOS: Record<Campo, string[]> = {
  fecha: ["date", "fecha", "dia", "day", "data", "datum", "fecha operacion", "fecha valor", "booking date", "transaction date", "日付", "日期"],
  importe: ["amount", "importe", "monto", "valor", "cantidad", "betrag", "montant", "importo", "bedrag", "kwota", "quantia", "value", "金額", "金额"],
  nota: ["note", "nota", "descripcion", "description", "concepto", "detalle", "memo", "beschreibung", "notiz", "libelle", "descrizione", "omschrijving", "opis", "descricao", "payee", "comercio", "merchant", "メモ", "備考", "备注", "描述"],
  divisa: ["currency", "moneda", "divisa", "moeda", "wahrung", "devise", "valuta", "waluta", "通貨", "货币", "币种"],
  tipo: ["kind", "type", "tipo", "typ", "art", "soort", "rodzaj", "種類", "类型"],
  cuenta: ["account", "cuenta", "conta", "konto", "compte", "conto", "rekening", "口座", "账户"],
  categoria: ["category", "categoria", "kategorie", "categorie", "kategoria", "カテゴリ", "类别", "分类"],
  subcategoria: ["subcategory", "subcategoria", "unterkategorie", "sous categorie", "sottocategoria", "subcategorie", "podkategoria", "サブカテゴリ", "子类别", "子分类"],
  etiquetas: ["tags", "tag", "etiquetas", "etiqueta", "schlagworter", "etiquettes", "etichette", "tagi", "タグ", "标签"],
  hora: ["time", "hora", "uhrzeit", "heure", "ora", "tijd", "godzina", "時刻", "时间"],
  tasa: ["exchange rate", "tasa de cambio", "tipo de cambio", "wechselkurs", "taux de change", "tasso di cambio", "wisselkoers", "kurs wymiany", "taxa de cambio", "為替レート", "汇率"],
  divisaTasa: ["rate currency"],
  necesidad: ["need", "necesidad"],
  pareja: ["transfer id"],
};

/**
 * La columna de cada dato. Primero por la cabecera (exacta, luego que empiece por un sinónimo); la fecha y el importe,
 * si ninguna cabecera los nombra, por lo que traen las celdas de `muestra`. Una columna no se usa para dos datos.
 */
export function sugerirColumnas(cabeceras: readonly string[], muestra: readonly (readonly string[])[] = []): Mapeo {
  const out: Mapeo = {};
  const usadas = new Set<number>();
  const cab = cabeceras.map(normal);
  const poner = (campo: Campo, i: number) => {
    out[campo] = i;
    usadas.add(i);
  };
  for (const exacta of [true, false]) {
    for (const campo of TODOS_LOS_CAMPOS) {
      if (out[campo] !== undefined) continue;
      const nombres = SINONIMOS[campo].map(normal);
      const i = cab.findIndex((c, k) => !usadas.has(k) && c !== "" && nombres.some((n) => (exacta ? c === n : c.startsWith(`${n} `))));
      if (i >= 0) poner(campo, i);
    }
  }
  const porContenido = (campo: Campo, vale: (s: string) => boolean) => {
    if (out[campo] !== undefined || muestra.length === 0) return;
    for (let i = 0; i < cabeceras.length; i++) {
      if (usadas.has(i)) continue;
      const celdas = muestra.map((f) => f[i] ?? "").filter((c) => c.trim() !== "");
      if (celdas.length > 0 && celdas.every(vale)) return poner(campo, i);
    }
  };
  porContenido("fecha", (s) => /^\d{4}-\d{1,2}-\d{1,2}/.test(s.trim()) || /^\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}$/.test(s.trim()));
  porContenido("importe", (s) => leerImporte(s) !== null);
  return out;
}

// ─── Fechas, importes y tipo ───────────────────────────────────────────────────────────────────────────────────

export type OrdenDeFecha = "dmy" | "mdy";

function dia(y: number, m: number, d: number): string | null {
  if (y < 1900 || y > 2200 || m < 1 || m > 12 || d < 1 || d > 31) return null;
  const t = new Date(Date.UTC(y, m - 1, d));
  if (t.getUTCMonth() !== m - 1) return null;
  return t.toISOString().slice(0, 10);
}

/** Un año de dos cifras: el siglo que lo deja en el pasado o en el presente (`ImportDateLogic.expandYear`): en 2026, «99» es 1999. */
function siglo(corto: number, esteAnio: number): number {
  const anio = Math.floor(esteAnio / 100) * 100 + corto;
  return anio > esteAnio ? anio - 100 : anio;
}

/**
 * «AAAA-MM-DD» de una celda: año-mes-día (con hora detrás o no), día/mes/año o mes/día/año según `orden` (con «/», «-» o
 * «.» y el año en 2 o 4 cifras) o el número de días de Excel. `null` si no se entiende.
 */
export function leerFecha(texto: string, orden: OrdenDeFecha, esteAnio: number = new Date().getFullYear()): string | null {
  const s = texto.trim();
  let m = /^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[T\s].*)?$/.exec(s);
  if (m) return dia(Number(m[1]), Number(m[2]), Number(m[3]));
  m = /^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2}|\d{4})(?:\s.*)?$/.exec(s);
  if (m) {
    const a = Number(m[1]);
    const b = Number(m[2]);
    const y = m[3]!.length === 2 ? siglo(Number(m[3]), esteAnio) : Number(m[3]);
    return orden === "dmy" ? dia(y, b, a) : dia(y, a, b);
  }
  // El número de días desde el 30-dic-1899 con que Excel guarda una fecha (entre 1950 y 2150).
  if (/^\d{5}(\.\d+)?$/.test(s)) {
    const n = Math.floor(Number(s));
    if (n >= 18_264 && n <= 91_311) return new Date(Date.UTC(1899, 11, 30) + n * 86_400_000).toISOString().slice(0, 10);
  }
  return null;
}

/**
 * El orden de las fechas del archivo: si alguna trae un primer número de más de 12, es día/mes; si el segundo, mes/día;
 * si ninguna lo dice, `porDefecto` (el del idioma de la página, como la app usa el del teléfono).
 */
export function ordenDeFechas(valores: readonly string[], porDefecto: OrdenDeFecha): OrdenDeFecha {
  for (const v of valores) {
    const m = /^(\d{1,2})[-/.](\d{1,2})[-/.]\d{2,4}/.exec(v.trim());
    if (!m) continue;
    if (Number(m[1]) > 12) return "dmy";
    if (Number(m[2]) > 12) return "mdy";
  }
  return porDefecto;
}

/**
 * El número de una celda de importe: con símbolo de moneda o código delante o detrás, signo menos delante o detrás, o
 * entre paréntesis (negativo, como los extractos). Los separadores: si hay punto y coma, el último es el decimal; si
 * hay uno solo repetido, es de miles; uno solo seguido de 1 o 2 cifras es el decimal, y seguido de 3, de miles (1.500).
 */
export function leerImporte(texto: string): number | null {
  let s = texto.trim().replace(/[\s\u00a0\u202f']/g, "");
  if (!s) return null;
  let negativo = false;
  if (/^\(.*\)$/.test(s)) {
    negativo = true;
    s = s.slice(1, -1);
  }
  // Fuera el símbolo o el código de la moneda, delante o detrás («S/», «$», «USD», «€»).
  s = s.replace(/^[^\d+\-.,]+|[^\d+\-.,]+$/g, "");
  if (s.endsWith("-")) {
    negativo = !negativo;
    s = s.slice(0, -1);
  }
  if (s.startsWith("-")) {
    negativo = !negativo;
    s = s.slice(1);
  } else if (s.startsWith("+")) s = s.slice(1);
  s = s.replace(/^[^\d.,]+/, "");
  if (!/^[\d.,]+$/.test(s) || !/\d/.test(s)) return null;
  const puntos = (s.match(/\./g) ?? []).length;
  const comas = (s.match(/,/g) ?? []).length;
  let limpio: string;
  if (puntos && comas) {
    const dec = s.lastIndexOf(".") > s.lastIndexOf(",") ? "." : ",";
    const miles = dec === "." ? "," : ".";
    if (s.split(dec).length !== 2) return null;
    limpio = s.split(miles).join("").replace(dec, ".");
  } else if (puntos + comas === 0) limpio = s;
  else {
    const sep = puntos ? "." : ",";
    const partes = s.split(sep);
    if (partes.length > 2) {
      if (partes.slice(1).some((p) => p.length !== 3)) return null;
      limpio = partes.join("");
    } else limpio = partes[1]!.length === 3 && partes[0]!.length > 0 && partes[0] !== "0" ? partes.join("") : `${partes[0] || "0"}.${partes[1]}`;
  }
  const n = Number(limpio);
  if (!Number.isFinite(n)) return null;
  return negativo ? -n : n;
}

export type TipoImportado = "gasto" | "ingreso" | "transferencia" | "saldo" | "ajuste" | "grupo";

/** El tipo de una celda: los de la columna `kind` de «Exportar» y los nombres de los bancos. `null` si no lo dice. */
export function leerTipo(texto: string): TipoImportado | null {
  const s = normal(texto);
  if (!s) return null;
  // Los códigos que escribe «Exportar» (`ImportRecordFieldsLogic.RecordKind`).
  if (/^(initial balance|saldo inicial)$/.test(s)) return "saldo";
  if (/^(adjustment|ajuste|ajuste de saldo)$/.test(s)) return "ajuste";
  if (s === "receivable") return "grupo";
  if (/^(expense|gasto|egreso|cargo|debito|debit|despesa|ausgabe|depense|spesa|uitgave|wydatek|支出|出金)/.test(s)) return "gasto";
  if (/^(income|ingreso|abono|credito|credit|receita|einnahme|revenu|entrata|inkomst|przychod|収入|入金)/.test(s)) return "ingreso";
  if (/^(transfer|transferencia|uberweisung|virement|trasferimento|overschrijving|przelew|振替|转账)/.test(s)) return "transferencia";
  return null;
}

/**
 * Los nombres de las subcategorías de Yala para transferencias y ajustes en todos los idiomas (`Subcategory.transferNames`,
 * `seededTransferNames` y `balanceAdjustmentNames`): un archivo sin columna de tipo solo lo dice ahí.
 */
const SUB_DE_TRANSFERENCIA: ReadonlySet<string> = new Set([
  "Transferencia entre cuentas", "Transfer between accounts", "Überweisung zwischen Konten", "Virement entre comptes", "Trasferimento tra conti", "Transferência entre contas",
  "Transferencia entre contas", "Overschrijving tussen rekeningen", "Transfer między kontami", "口座間振替", "账户间转账", "Account transfer", "Kontoüberweisung", "Rekeningoverdracht", "口座振替", "账户转账",
]);
const SUB_DE_AJUSTE: ReadonlySet<string> = new Set([
  "Ajustes de saldo", "Balance adjustments", "Balance adjustment", "Saldoanpassungen", "Saldoanpassung", "Ajustements de solde", "Ajustement de solde", "Rettifiche del saldo",
  "Aggiustamento saldo", "Ajuste de saldo", "Saldo-aanpassing", "Korekta salda", "残高調整", "余额调整",
]);

/** Una hora del día. `zona`: minutos de desfase si el texto la traía («Z», «-05:00»); si no, la de la persona. */
export interface HoraLeida {
  /** «HH:MM:SS». */
  hora: string;
  zona?: number;
}

/** «14:30», «14:30:05.250», «2:30 PM», «2:30 p. m.», «14:30:05Z», «14:30:05-05:00» (`ImportRecordFieldsLogic.parseTime`). */
export function leerHora(texto: string): HoraLeida | null {
  const m = /^(\d{1,2}):(\d{2})(?::(\d{1,2})(?:\.\d*)?)?\s*([ap]\.?\s*m\.?)?\s*(z|[+-]\d{2}(?::?\d{2})?)?$/i.exec(texto.trim());
  if (!m) return null;
  let h = Number(m[1]);
  const mi = Number(m[2]);
  const s = Number(m[3] ?? 0);
  if (mi > 59 || s > 59) return null;
  if (m[4]) {
    if (h < 1 || h > 12) return null;
    h = (h % 12) + (/^p/i.test(m[4]) ? 12 : 0);
  }
  if (h > 23) return null;
  const hora = [h, mi, s].map((x) => String(x).padStart(2, "0")).join(":");
  if (!m[5]) return { hora };
  if (/^z$/i.test(m[5])) return { hora, zona: 0 };
  const cifras = m[5].slice(1).replace(":", "");
  const horas = Number(cifras.slice(0, 2));
  const minutos = Number(cifras.slice(2) || 0);
  if (horas > 14 || minutos > 59) return null;
  return { hora, zona: (horas * 60 + minutos) * (m[5].startsWith("-") ? -1 : 1) };
}

/** Si los importes del archivo llevan coma decimal («-12,50»): decide cómo se lee una tasa como «1.350». */
export function comaDecimal(importes: readonly string[]): boolean | null {
  let coma = 0;
  let punto = 0;
  for (const t of importes) {
    if (/,\d{1,2}\D*$/.test(t.trim())) coma += 1;
    else if (/\.\d{1,2}\D*$/.test(t.trim())) punto += 1;
  }
  return coma === punto ? null : coma > punto;
}

/**
 * Una tasa de cambio mayor que cero. Una ambigua («1,350» sin más pistas: 1350 o 1,35) no se adivina: mal leída cambia el
 * importe convertido mil veces (`ImportRecordFieldsLogic.parseRate`).
 */
export function leerTasa(texto: string, coma: boolean | null): number | null {
  const s = texto.trim();
  let n: number;
  if (/^\d+(\.\d+)?e[+-]?\d+$/i.test(s)) n = Number(s);
  else if (!/^[\d.,]+$/.test(s) || !/\d/.test(s)) return null;
  else {
    const seps = s.replace(/\d/g, "");
    if (seps.length === 0) n = Number(s);
    else if (seps.length > 1) return ((v) => (v !== null && v > 0 ? v : null))(leerImporte(s));
    else {
      const [entero = "", decimales = ""] = s.split(seps);
      const deMiles = decimales.length === 3 && entero.length >= 1 && entero.length <= 3 && !/^0/.test(entero);
      if (deMiles && coma === null && seps === ",") return null;
      n = deMiles && coma !== null && (seps === ",") !== coma ? Number(entero + decimales) : Number(`${entero || "0"}.${decimales}`);
    }
  }
  return Number.isFinite(n) && n > 0 ? n : null;
}

/** Los valores de la app (`SubcategoryNeed`). */
export const NECESIDADES = ["esencial", "prioritaria", "opcional", "sin_clasificacion"] as const;
export type NecesidadImportada = (typeof NECESIDADES)[number];
const CODIGO_DE_NECESIDAD: Record<string, NecesidadImportada> = { essential: "esencial", priority: "prioritaria", optional: "opcional", unclassified: "sin_clasificacion" };

/** El código de «Exportar», el valor interno o el nombre en el idioma de la página (`nombres`). `null` si no es ninguna. */
export function leerNecesidad(texto: string, nombres: Partial<Record<NecesidadImportada, string>> = {}): NecesidadImportada | null {
  const s = normal(texto);
  return CODIGO_DE_NECESIDAD[s] ?? NECESIDADES.find((n) => normal(n) === s || normal(nombres[n] ?? "") === s) ?? null;
}

/** La clave de un nombre de etiqueta: sin mayúsculas, tildes ni espacios de más; la «ñ» no se pliega (`ImportNameMatching`). */
export function claveDeEtiqueta(nombre: string): string {
  return nombre
    .normalize("NFC")
    .split(/\s+/)
    .filter(Boolean)
    .join(" ")
    .toLowerCase()
    .split("ñ")
    .map((x) => x.normalize("NFD").replace(/\p{M}/gu, ""))
    .join("ñ");
}

/** Las etiquetas de una celda («viaje; trabajo»), sin repetir. */
export function leerEtiquetas(texto: string): string[] {
  const vistas = new Map<string, string>();
  for (const n of texto.split(";").map((x) => notaLimpia(x)).filter(Boolean)) if (!vistas.has(claveDeEtiqueta(n))) vistas.set(claveDeEtiqueta(n), n);
  return [...vistas.values()].slice(0, ETIQUETAS_MAX);
}
/** Lo que admite un registro en la nube (`escrituraMovimientos.ts`). */
const ETIQUETAS_MAX = 20;

// ─── Las filas, listas para la nube ─────────────────────────────────────────────────────────────────────────────

/** Lo mínimo de una cuenta y de una categoría de la página (`Cuenta` y `Categoria` de `api.ts` lo cumplen). */
export interface CuentaImportable {
  id: string;
  nombre: string;
  divisa: string | null;
  archivada: boolean;
}
export interface CategoriaImportable {
  id: string;
  nombre: string;
  es_ingreso: boolean;
  subcategorias: { id: string; nombre: string }[];
}

/** `moneda`: la cuenta es de otra moneda; `saldo`: la cuenta ya tiene otro saldo inicial; `suelta`: transferencia sin pareja. */
export type MotivoFila = "fecha" | "importe" | "cuenta" | "divisa" | "moneda" | "hora" | "tasa" | "necesidad" | "ajuste" | "saldo" | "suelta" | "grupo";

/** Qué es una fila cuando no es un gasto o un ingreso. */
export type ClaseDeFila = "saldo" | "ajuste" | "transferencia";

export interface FilaPreparada {
  /** El número de la fila en el archivo (la de las cabeceras es la 1). */
  n: number;
  fecha: string;
  /** Con signo: negativo, gasto. */
  importe: number;
  divisa: string;
  cuenta: string;
  subcategoria: string | null;
  nota: string;
  /** Si no entra: por qué, y lo que traía la celda. */
  error?: { motivo: MotivoFila; valor: string };
  /** Traía categoría y no la encontramos: entra sin categoría. */
  sinCategoria?: boolean;
  /** Sin la clave: un gasto, un ingreso o una devolución. */
  clase?: ClaseDeFila;
  hora?: HoraLeida;
  etiquetas?: string[];
  /** La tasa que la persona fijó y a qué moneda es (vacía: a la suya). */
  tasa?: { valor: number; divisa: string };
  necesidad?: NecesidadImportada;
  /** La pareja que trae el archivo (`transfer_id`). */
  pareja?: string;
}

const CONTROLES = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
/** La nota como la guarda la web: sin controles, espacios juntos y hasta 120. */
export function notaLimpia(s: string): string {
  return [...s.replace(CONTROLES, " ").replace(/\s+/g, " ").trim()].slice(0, NOTA_IMPORTADA_MAX).join("").trim();
}

/**
 * La subcategoría por su nombre (y el de su categoría si el archivo lo trae): primero del lado del importe y, si no está, del
 * contrario, que es una devolución («Comida › Restaurantes» con +20) (`CategoryImportNatureLogic.choose`).
 */
function buscarSubcategoria(cats: readonly CategoriaImportable[], esIngreso: boolean, categoria: string, subcategoria: string): string | null {
  const nc = normal(categoria);
  const ns = normal(subcategoria);
  const buscado = ns || nc;
  for (const lado of [esIngreso, !esIngreso]) {
    for (const c of cats) {
      if (c.es_ingreso !== lado || (nc && normal(c.nombre) !== nc)) continue;
      // Solo la categoría: su subcategoría del mismo nombre, si la tiene («Sueldo» › «Sueldo»).
      const s = c.subcategorias.find((x) => normal(x.nombre) === buscado);
      if (s) return s.id;
    }
  }
  return null;
}

/**
 * Si el signo lo dice el archivo. En uno de Yala (columna `kind`), siempre, como en la app: una devolución es un gasto con
 * importe positivo. En el de un banco, solo si la mayoría de sus gastos ya vienen en negativo; si vienen en positivo, el signo lo
 * pone el tipo («Cargo 50.00»).
 */
export function respetaElSigno(tabla: Tabla, mapeo: Mapeo): boolean {
  if (mapeo.tipo === undefined || mapeo.importe === undefined) return true;
  if (normal(tabla.cabeceras[mapeo.tipo] ?? "") === "kind") return true;
  const gastos = tabla.filas.filter((f) => leerTipo(f[mapeo.tipo!] ?? "") === "gasto").map((f) => leerImporte(f[mapeo.importe!] ?? "") ?? 0);
  return gastos.filter((x) => x < 0).length > gastos.filter((x) => x > 0).length;
}

export interface OpcionesDeFilas {
  orden: OrdenDeFecha;
  cuentaPorDefecto: string;
  cuentas: readonly CuentaImportable[];
  categorias: readonly CategoriaImportable[];
  divisaPorDefecto: string;
  /** La cuenta elegida para las filas sin cuenta en cada moneda, cuando el archivo trae varias. */
  cuentaPorDivisa?: Readonly<Record<string, string>>;
  /** Los grupos de una tarjeta y sus líneas en otras divisas (ids). */
  tarjetas?: readonly (readonly string[])[];
  /** El nombre de cada necesidad en el idioma de la página. */
  necesidades?: Partial<Record<NecesidadImportada, string>>;
  esteAnio?: number;
}

/** Las monedas de las filas que no nombran una cuenta, en orden de aparición: con más de una, se elige una cuenta por moneda. */
export function divisasSinCuenta(tabla: Tabla, mapeo: Mapeo): string[] {
  if (mapeo.divisa === undefined) return [];
  const out = new Set<string>();
  for (const f of tabla.filas) {
    if (mapeo.cuenta !== undefined && (f[mapeo.cuenta] ?? "").trim()) continue;
    const d = (f[mapeo.divisa] ?? "").trim().toUpperCase();
    if (/^[A-Z]{3}$/.test(d)) out.add(d);
  }
  return [...out];
}

/**
 * Cada fila del archivo con lo que la nube necesita. El signo, el de `respetaElSigno`. La cuenta: la de la columna de cuenta
 * por su nombre (activa) o, sin columna o vacía, la elegida para esa moneda o `cuentaPorDefecto`. Si es de otra moneda, la fila
 * va a la línea de esa tarjeta en su moneda o no entra (`ImportAccountResolver`): guardarla ahí descuadraría la cuenta. Un nombre
 * que no tienes tampoco entra. Una categoría que no tienes sí: entra sin categoría y se avisa.
 */
export function prepararFilas(tabla: Tabla, mapeo: Mapeo, o: OpcionesDeFilas): FilaPreparada[] {
  const celda = (f: readonly string[], c: Campo) => (mapeo[c] === undefined ? "" : (f[mapeo[c]!] ?? "").trim());
  const activas = o.cuentas.filter((c) => !c.archivada);
  const porDefecto = activas.find((c) => c.id === o.cuentaPorDefecto);
  const conSuSigno = respetaElSigno(tabla, mapeo);
  const coma = comaDecimal(tabla.filas.map((f) => celda(f, "importe")));
  const es = (c: CuentaImportable | undefined, divisa: string) => !!c && (!c.divisa || c.divisa.toUpperCase() === divisa);
  /** La cuenta de la fila en su moneda: ella misma, otra con el mismo nombre o la línea de su tarjeta. */
  const enSuMoneda = (candidatas: readonly CuentaImportable[], divisa: string): CuentaImportable | undefined =>
    candidatas.find((c) => es(c, divisa)) ??
    activas.find((c) => es(c, divisa) && (o.tarjetas ?? []).some((t) => t.includes(c.id.toLowerCase()) && candidatas.some((x) => t.includes(x.id.toLowerCase()))));

  return tabla.filas.map((f, k) => {
    const n = k + 2;
    const crudoFecha = celda(f, "fecha");
    const crudoImporte = celda(f, "importe");
    const fecha = leerFecha(crudoFecha, o.orden, o.esteAnio);
    const numero = leerImporte(crudoImporte);
    const tipo = leerTipo(celda(f, "tipo"));
    const nombreSub = celda(f, "subcategoria");
    const clase: ClaseDeFila | undefined =
      tipo === "saldo" || tipo === "ajuste" || tipo === "transferencia" ? tipo : SUB_DE_TRANSFERENCIA.has(nombreSub) ? "transferencia" : SUB_DE_AJUSTE.has(nombreSub) ? "ajuste" : undefined;
    const nombreCuenta = celda(f, "cuenta");
    const crudaDivisa = celda(f, "divisa").toUpperCase();
    const candidatas = nombreCuenta
      ? activas.filter((c) => normal(c.nombre) === normal(nombreCuenta))
      : [activas.find((c) => c.id === o.cuentaPorDivisa?.[crudaDivisa]) ?? porDefecto].filter((c): c is CuentaImportable => !!c);
    const divisa = crudaDivisa || (candidatas[0]?.divisa ?? o.divisaPorDefecto).toUpperCase();
    const divisaVale = /^[A-Z]{3}$/.test(divisa);
    const cuenta = divisaVale ? enSuMoneda(candidatas, divisa) : candidatas[0];
    const conSigno = numero === null ? 0 : conSuSigno || clase ? numero : tipo === "gasto" ? -Math.abs(numero) : tipo === "ingreso" ? Math.abs(numero) : numero;
    const importe = Math.round(conSigno * 100) / 100;
    const cat = clase ? "" : celda(f, "categoria");
    const sub = clase ? "" : nombreSub;
    const subcategoria = cat || sub ? buscarSubcategoria(o.categorias, importe > 0, cat, sub) : null;
    const crudaHora = celda(f, "hora");
    // La hora de su columna o la que va detrás de la fecha en la misma celda.
    const hora = crudaHora ? leerHora(crudaHora) : leerHora(/^\S+?[T\s](.+)$/.exec(crudoFecha)?.[1] ?? "");
    const crudaTasa = celda(f, "tasa");
    const tasa = crudaTasa ? leerTasa(crudaTasa, coma) : null;
    const crudaNecesidad = celda(f, "necesidad");
    const necesidad = crudaNecesidad ? leerNecesidad(crudaNecesidad, o.necesidades) : null;
    const etiquetas = leerEtiquetas(celda(f, "etiquetas"));
    const pareja = clase === "transferencia" ? celda(f, "pareja") : "";
    const base: FilaPreparada = {
      n,
      fecha: fecha ?? "",
      importe,
      divisa,
      cuenta: cuenta?.id ?? "",
      subcategoria,
      nota: notaLimpia(celda(f, "nota")),
      ...((cat || sub) && !subcategoria ? { sinCategoria: true } : {}),
      ...(clase ? { clase } : {}),
      ...(hora ? { hora } : {}),
      ...(etiquetas.length > 0 ? { etiquetas } : {}),
      ...(tasa !== null ? { tasa: { valor: tasa, divisa: celda(f, "divisaTasa").toUpperCase() } } : {}),
      ...(necesidad ? { necesidad } : {}),
      ...(pareja ? { pareja } : {}),
    };
    let error: FilaPreparada["error"];
    if (tipo === "grupo") error = { motivo: "grupo", valor: celda(f, "tipo") };
    else if (!fecha) error = { motivo: "fecha", valor: crudoFecha };
    else if (crudaHora && !hora) error = { motivo: "hora", valor: crudaHora };
    else if (numero === null || importe === 0 || Math.abs(importe) > 1_000_000_000) error = { motivo: "importe", valor: crudoImporte };
    else if (!divisaVale) error = { motivo: "divisa", valor: crudaDivisa };
    else if (candidatas.length === 0) error = { motivo: "cuenta", valor: nombreCuenta };
    else if (!cuenta) error = { motivo: "moneda", valor: candidatas[0]!.nombre };
    else if (crudaTasa && tasa === null) error = { motivo: "tasa", valor: crudaTasa };
    else if (crudaNecesidad && !necesidad) error = { motivo: "necesidad", valor: crudaNecesidad };
    return error ? { ...base, error } : base;
  });
}

// ─── El saldo inicial, los ajustes y las transferencias ───────────────────────────────────────────────────────

/** Una pata de transferencia (`ImportTransferPairingLogic.Leg`). */
export interface Pata {
  id: number;
  dia: string;
  /** Con signo: negativo sale, positivo entra. */
  importe: number;
  divisa: string;
  cuenta: string;
  nota: string;
  pareja: string;
}

/**
 * Las parejas `[sale, entra]`, port de `ImportTransferPairingLogic.pairs`:
 *  0. por la pareja que trae el archivo (dos patas, una sale y otra entra, en cuentas distintas);
 *  1. mismo día, importe y moneda, en cuentas distintas: con varias entradas posibles, las de su misma nota; si quedan de cuentas
 *     distintas, no se sabe y se deja; y una entrada que disputan salidas de cuentas distintas, tampoco;
 *  2. con cambio de moneda: el día que queda exactamente una salida y una entrada, en cuentas y monedas distintas.
 */
export function emparejar(patas: readonly Pata[]): [number, number][] {
  const usadas = new Set<number>();
  const out: [number, number][] = [];
  const unir = (sale: Pata, entra: Pata) => {
    usadas.add(sale.id);
    usadas.add(entra.id);
    out.push([sale.id, entra.id]);
  };
  const agrupar = (xs: readonly Pata[], clave: (p: Pata) => string) => {
    const m = new Map<string, Pata[]>();
    for (const x of xs) m.set(clave(x), [...(m.get(clave(x)) ?? []), x]);
    return [...m].sort(([a], [b]) => (a < b ? -1 : 1)).map(([, g]) => g);
  };
  const cantidad = (p: Pata) => Math.round(p.importe * 10_000);
  const vivas = patas.filter((p) => cantidad(p) !== 0);

  for (const g of agrupar(vivas.filter((p) => p.pareja), (p) => p.pareja)) {
    const sale = g.find((p) => p.importe < 0);
    const entra = g.find((p) => p.importe > 0);
    if (g.length === 2 && sale && entra && sale.cuenta !== entra.cuenta) unir(sale, entra);
  }

  for (const g of agrupar(vivas.filter((p) => !usadas.has(p.id)), (p) => `${p.dia}|${p.divisa}|${String(Math.abs(cantidad(p))).padStart(16, "0")}`)) {
    const mejores = (sale: Pata): Pata[] => {
      const candidatas = g.filter((p) => p.importe > 0 && !usadas.has(p.id) && p.cuenta !== sale.cuenta);
      const conSuNota = sale.nota ? candidatas.filter((p) => p.nota === sale.nota) : [];
      return conSuNota.length > 0 ? conSuNota : candidatas;
    };
    for (let avanza = true; avanza; ) {
      avanza = false;
      for (const sale of g) {
        if (sale.importe >= 0 || usadas.has(sale.id)) continue;
        const opciones = mejores(sale);
        const entra = opciones[0];
        if (!entra || !opciones.every((p) => p.cuenta === entra.cuenta)) continue;
        // La cuenta tiene que alcanzar para todas las salidas que solo pueden ir a ella.
        const rivales = g.filter((p) => {
          if (p.importe >= 0 || usadas.has(p.id)) return false;
          const suyas = mejores(p);
          return suyas.length > 0 && suyas.every((x) => x.cuenta === entra.cuenta) && suyas.some((x) => x.id === entra.id);
        });
        if (rivales.length > opciones.length && new Set(rivales.map((p) => p.cuenta)).size !== 1) continue;
        unir(sale, entra);
        avanza = true;
      }
    }
  }

  for (const g of agrupar(vivas.filter((p) => !usadas.has(p.id)), (p) => p.dia)) {
    const salen = g.filter((p) => p.importe < 0);
    const entran = g.filter((p) => p.importe > 0);
    const [sale, entra] = [salen[0], entran[0]];
    if (salen.length === 1 && entran.length === 1 && sale && entra && sale.cuenta !== entra.cuenta && sale.divisa !== entra.divisa) unir(sale, entra);
  }
  return out;
}

const notaDeHuella = (nota: string | null) => (nota ?? "").split(/\s+/).filter(Boolean).join(" ").toLowerCase();

/** Las parejas de las filas de transferencia que entran, por su posición en `filas`. */
export function transferenciasDe(filas: readonly FilaPreparada[]): [number, number][] {
  return emparejar(
    filas.flatMap((f, id) =>
      f.clase === "transferencia" && !f.error ? [{ id, dia: f.fecha, importe: f.importe, divisa: f.divisa, cuenta: f.cuenta, nota: notaDeHuella(f.nota), pareja: f.pareja ?? "" }] : [],
    ),
  );
}

/**
 * Los saldos iniciales del archivo contra los que ya hay (`saldos`, por cuenta): uno por cuenta. El mismo ya está (`yaEstan`, por
 * posición) y otro distinto no se pisa: esa fila no entra y se dice.
 */
export function revisarSaldos<T extends FilaPreparada>(filas: readonly T[], saldos: Readonly<Record<string, number>>): { filas: T[]; yaEstan: Set<number> } {
  const puestos = new Set<string>();
  const yaEstan = new Set<number>();
  const out = filas.map((f, i) => {
    if (f.clase !== "saldo" || f.error) return f;
    const cuenta = f.cuenta.toLowerCase();
    const actual = saldos[cuenta];
    const repetida = puestos.has(cuenta);
    puestos.add(cuenta);
    if (!repetida && actual !== undefined && Math.abs(actual - f.importe) < 0.0001) {
      yaEstan.add(i);
      return f;
    }
    return repetida || actual !== undefined ? { ...f, error: { motivo: "saldo" as const, valor: "" } } : f;
  });
  return { filas: out, yaEstan };
}

// ─── Duplicados ─────────────────────────────────────────────────────────────────────────────────────────────────

/**
 * La huella de un movimiento (`ImportDuplicateLogic.Fingerprint`): día, importe en diezmilésimas con su signo, moneda,
 * cuenta y nota sin mayúsculas ni espacios de más. La categoría no entra: si se recategorizó, sigue siendo el mismo.
 */
export function huella(m: { dia: string; importe: number; divisa: string; cuenta: string; nota: string | null }): string {
  const nota = notaDeHuella(m.nota);
  return [m.dia, Math.round(m.importe * 10_000), m.divisa.toUpperCase(), m.cuenta.toLowerCase(), nota].join("|");
}

/** Los índices que parecen ya importados: por cada huella, tantos como iguales hay ya, en el orden del archivo. */
export function duplicados(filas: readonly string[], existentes: readonly string[]): Set<number> {
  const quedan = new Map<string, number>();
  for (const h of existentes) quedan.set(h, (quedan.get(h) ?? 0) + 1);
  const out = new Set<number>();
  filas.forEach((h, i) => {
    const n = quedan.get(h) ?? 0;
    if (n > 0) {
      quedan.set(h, n - 1);
      out.add(i);
    }
  });
  return out;
}

// ─── El envío ───────────────────────────────────────────────────────────────────────────────────────────────────

/** Lo que una fila lleva de más, con claves cortas porque el lote tiene tope: solo lo que el archivo trae. */
export interface ExtrasDeFila {
  /** Qué es: el saldo inicial, un ajuste o una transferencia sin pareja. */
  k?: "saldo" | "ajuste" | "suelta";
  /** La hora «HH:MM:SS» y su desfase en minutos, si el archivo lo dice. */
  h?: string;
  z?: number;
  /** Las etiquetas, por su posición en `etiquetas`. */
  e?: number[];
  /** La tasa fija y la moneda a la que es. */
  r?: number;
  m?: string;
  n?: NecesidadImportada;
}
/** Una fila del lote: `[id, fecha, importe con signo, índice de cuenta, índice de subcategoría o -1, nota, moneda, extras]`. */
export type FilaDeLote = [string, string, number, number, number, string, string] | [string, string, number, number, number, string, string, ExtrasDeFila];
export interface Lote {
  cuentas: string[];
  subs: string[];
  etiquetas?: string[];
  filas: FilaDeLote[];
  /** `[id de la pareja, la que sale, la que entra]`: se guardan juntas. */
  transferencias?: [string, FilaDeLote, FilaDeLote][];
}

export type FilaConId = FilaPreparada & { id: string };

const bytesDe = (x: unknown) => new TextEncoder().encode(JSON.stringify(x)).length;
/** Cuántos registros lleva un lote. */
export const registrosDe = (l: Lote) => l.filas.length + 2 * (l.transferencias?.length ?? 0);

/**
 * Las filas en lotes de hasta `LOTE_MAX_FILAS` y `LOTE_MAX_BYTES`. Cuentas, subcategorías y etiquetas van una vez por lote y las
 * filas las nombran por su posición. El id de cada fila lo pone quien llama y viaja con ella: si un lote se reintenta, el Worker
 * reconoce lo que ya guardó y no lo duplica. `parejas` son posiciones de `filas` (`transferenciasDe`), con el id de cada pareja en
 * `idDePareja`; una transferencia sin pareja va suelta. `idDeEtiqueta` da el id de cada etiqueta por su nombre.
 */
export function armarLotes(
  filas: readonly FilaConId[],
  parejas: readonly (readonly [number, number])[] = [],
  idDeEtiqueta: (nombre: string) => string | undefined = () => undefined,
  idDePareja: (sale: FilaConId) => string = () => crypto.randomUUID(),
): Lote[] {
  const lotes: Lote[] = [];
  const vacio = (): Lote => ({ cuentas: [], subs: [], filas: [] });
  const sumar = (xs: readonly string[], nuevos: readonly string[]) => [...new Set([...xs, ...nuevos])];
  const meter = (l: Lote, grupo: readonly FilaConId[], par: string | null): Lote => {
    const cuentas = sumar(l.cuentas, grupo.map((f) => f.cuenta));
    const subs = sumar(l.subs, grupo.flatMap((f) => (f.subcategoria ? [f.subcategoria] : [])));
    const susEtiquetas = (f: FilaConId) => (f.etiquetas ?? []).map(idDeEtiqueta).filter((x): x is string => !!x);
    const etiquetas = sumar(l.etiquetas ?? [], grupo.flatMap(susEtiquetas));
    const armada = grupo.map((f): FilaDeLote => {
      const e = susEtiquetas(f).map((x) => etiquetas.indexOf(x));
      const extras: ExtrasDeFila = {
        ...(f.clase === "saldo" || f.clase === "ajuste" ? { k: f.clase } : f.clase === "transferencia" && !par ? { k: "suelta" as const } : {}),
        ...(f.hora ? { h: f.hora.hora, ...(f.hora.zona !== undefined ? { z: f.hora.zona } : {}) } : {}),
        ...(e.length > 0 ? { e } : {}),
        ...(f.tasa ? { r: f.tasa.valor, ...(f.tasa.divisa ? { m: f.tasa.divisa } : {}) } : {}),
        ...(f.necesidad ? { n: f.necesidad } : {}),
      };
      const fila = [f.id, f.fecha, f.importe, cuentas.indexOf(f.cuenta), f.subcategoria ? subs.indexOf(f.subcategoria) : -1, f.nota, f.divisa] as const;
      return Object.keys(extras).length > 0 ? [...fila, extras] : [...fila];
    });
    return {
      cuentas,
      subs,
      ...(etiquetas.length > 0 ? { etiquetas } : {}),
      filas: par ? l.filas : [...l.filas, ...armada],
      ...(par ? { transferencias: [...(l.transferencias ?? []), [par, armada[0]!, armada[1]!]] } : l.transferencias ? { transferencias: l.transferencias } : {}),
    };
  };
  let actual = vacio();
  const agregar = (grupo: readonly FilaConId[], par: string | null) => {
    const con = meter(actual, grupo, par);
    if (registrosDe(actual) > 0 && (registrosDe(con) > LOTE_MAX_FILAS || bytesDe(con) > LOTE_MAX_BYTES)) {
      lotes.push(actual);
      actual = meter(vacio(), grupo, par);
    } else actual = con;
  };
  const emparejadas = new Set(parejas.flat());
  filas.forEach((f, i) => !emparejadas.has(i) && agregar([f], null));
  for (const [sale, entra] of parejas) agregar([filas[sale]!, filas[entra]!], idDePareja(filas[sale]!));
  if (registrosDe(actual) > 0) lotes.push(actual);
  return lotes;
}

/**
 * Lo que va a `/api/importar/previsualizar` para sugerir columnas: las cabeceras y unas filas de muestra, recortadas
 * hasta caber en el tope del Worker.
 */
export function muestraParaSugerir(t: Tabla): { cabeceras: string[]; muestra: string[][] } {
  const recorta = (s: string) => [...s].slice(0, 40).join("");
  const cabeceras = t.cabeceras.slice(0, 40).map(recorta);
  let muestra = t.filas.slice(0, 5).map((f) => f.slice(0, 40).map(recorta));
  while (muestra.length > 0 && bytesDe({ cabeceras, muestra }) > LOTE_MAX_BYTES) muestra = muestra.slice(0, -1);
  return { cabeceras, muestra };
}
