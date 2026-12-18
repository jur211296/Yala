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
export type Campo = (typeof CAMPOS)[number];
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
    for (const campo of CAMPOS) {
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

/**
 * «AAAA-MM-DD» de una celda: año-mes-día (con hora detrás o no), día/mes/año o mes/día/año según `orden` (con «/», «-» o
 * «.» y el año en 2 o 4 cifras) o el número de días de Excel. `null` si no se entiende.
 */
export function leerFecha(texto: string, orden: OrdenDeFecha): string | null {
  const s = texto.trim();
  let m = /^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[T\s].*)?$/.exec(s);
  if (m) return dia(Number(m[1]), Number(m[2]), Number(m[3]));
  m = /^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2}|\d{4})(?:\s.*)?$/.exec(s);
  if (m) {
    const a = Number(m[1]);
    const b = Number(m[2]);
    const y = m[3]!.length === 2 ? 2000 + Number(m[3]) : Number(m[3]);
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

export type TipoImportado = "gasto" | "ingreso" | "transferencia";

/** El tipo de una celda: los de la columna `kind` de «Exportar» y los nombres de los bancos. `null` si no lo dice. */
export function leerTipo(texto: string): TipoImportado | null {
  const s = normal(texto);
  if (!s) return null;
  if (/^(expense|gasto|egreso|cargo|debito|debit|despesa|ausgabe|depense|spesa|uitgave|wydatek|支出|出金)/.test(s)) return "gasto";
  if (/^(income|ingreso|abono|credito|credit|receita|einnahme|revenu|entrata|inkomst|przychod|収入|入金)/.test(s)) return "ingreso";
  if (/^(transfer|transferencia|uberweisung|virement|trasferimento|overschrijving|przelew|振替|转账)/.test(s)) return "transferencia";
  return null;
}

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

export type MotivoFila = "fecha" | "importe" | "cuenta" | "divisa" | "transferencia";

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
}

const CONTROLES = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
/** La nota como la guarda la web: sin controles, espacios juntos y hasta 120. */
export function notaLimpia(s: string): string {
  return [...s.replace(CONTROLES, " ").replace(/\s+/g, " ").trim()].slice(0, NOTA_IMPORTADA_MAX).join("").trim();
}

/** La subcategoría por su nombre (y el de su categoría si el archivo lo trae), del lado del importe. */
function buscarSubcategoria(cats: readonly CategoriaImportable[], esIngreso: boolean, categoria: string, subcategoria: string): string | null {
  const lado = cats.filter((c) => c.es_ingreso === esIngreso);
  const nc = normal(categoria);
  const ns = normal(subcategoria);
  const donde = nc ? lado.filter((c) => normal(c.nombre) === nc) : lado;
  const buscado = ns || nc;
  for (const c of donde) {
    // Solo la categoría: su subcategoría del mismo nombre, si la tiene («Sueldo» › «Sueldo»).
    const s = c.subcategorias.find((x) => normal(x.nombre) === buscado);
    if (s) return s.id;
  }
  return null;
}

/**
 * Cada fila del archivo con lo que la nube necesita. El signo: el de la columna de tipo si la hay; si no, el del importe
 * (gasto con signo menos, como «Exportar»). La cuenta: la de la columna de cuenta por su nombre (activa) o, sin
 * columna o vacía, `cuentaPorDefecto`; un nombre que no tienes no entra (mejor que guardar dinero en otra cuenta). La
 * moneda, la de la columna o la de la cuenta. Las transferencias no entran: llevan dos cuentas.
 */
export function prepararFilas(
  tabla: Tabla,
  mapeo: Mapeo,
  o: { orden: OrdenDeFecha; cuentaPorDefecto: string; cuentas: readonly CuentaImportable[]; categorias: readonly CategoriaImportable[]; divisaPorDefecto: string },
): FilaPreparada[] {
  const celda = (f: readonly string[], c: Campo) => (mapeo[c] === undefined ? "" : (f[mapeo[c]!] ?? "").trim());
  const activas = o.cuentas.filter((c) => !c.archivada);
  const porDefecto = activas.find((c) => c.id === o.cuentaPorDefecto);
  return tabla.filas.map((f, k) => {
    const n = k + 2;
    const crudoFecha = celda(f, "fecha");
    const crudoImporte = celda(f, "importe");
    const fecha = leerFecha(crudoFecha, o.orden);
    const numero = leerImporte(crudoImporte);
    const tipo = leerTipo(celda(f, "tipo"));
    const nombreCuenta = celda(f, "cuenta");
    const cuenta = nombreCuenta ? activas.find((c) => normal(c.nombre) === normal(nombreCuenta)) : porDefecto;
    const crudaDivisa = celda(f, "divisa").toUpperCase();
    const divisa = crudaDivisa || (cuenta?.divisa ?? o.divisaPorDefecto).toUpperCase();
    const conSigno = numero === null ? 0 : tipo === "gasto" ? -Math.abs(numero) : tipo === "ingreso" ? Math.abs(numero) : numero;
    const importe = Math.round(conSigno * 100) / 100;
    const cat = celda(f, "categoria");
    const sub = celda(f, "subcategoria");
    const subcategoria = cat || sub ? buscarSubcategoria(o.categorias, importe > 0, cat, sub) : null;
    const base: FilaPreparada = {
      n,
      fecha: fecha ?? "",
      importe,
      divisa,
      cuenta: cuenta?.id ?? "",
      subcategoria,
      nota: notaLimpia(celda(f, "nota")),
      ...((cat || sub) && !subcategoria ? { sinCategoria: true } : {}),
    };
    let error: FilaPreparada["error"];
    if (tipo === "transferencia") error = { motivo: "transferencia", valor: celda(f, "tipo") };
    else if (!fecha) error = { motivo: "fecha", valor: crudoFecha };
    else if (numero === null || importe === 0 || Math.abs(importe) > 1_000_000_000) error = { motivo: "importe", valor: crudoImporte };
    else if (!cuenta) error = { motivo: "cuenta", valor: nombreCuenta };
    else if (!/^[A-Z]{3}$/.test(divisa)) error = { motivo: "divisa", valor: crudaDivisa };
    return error ? { ...base, error } : base;
  });
}

// ─── Duplicados ─────────────────────────────────────────────────────────────────────────────────────────────────

/**
 * La huella de un movimiento (`ImportDuplicateLogic.Fingerprint`): día, importe en diezmilésimas con su signo, moneda,
 * cuenta y nota sin mayúsculas ni espacios de más. La categoría no entra: si se recategorizó, sigue siendo el mismo.
 */
export function huella(m: { dia: string; importe: number; divisa: string; cuenta: string; nota: string | null }): string {
  const nota = (m.nota ?? "").split(/\s+/).filter(Boolean).join(" ").toLowerCase();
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

/** Una fila del lote: `[id, fecha, importe con signo, índice de cuenta, índice de subcategoría o -1, nota, moneda]`. */
export type FilaDeLote = [string, string, number, number, number, string, string];
export interface Lote {
  cuentas: string[];
  subs: string[];
  filas: FilaDeLote[];
}

const bytesDe = (x: unknown) => new TextEncoder().encode(JSON.stringify(x)).length;

/**
 * Las filas en lotes de hasta `LOTE_MAX_FILAS` y `LOTE_MAX_BYTES`. Cuentas y subcategorías van una vez por lote y las
 * filas las nombran por su posición. El id de cada fila lo pone quien llama y viaja con ella: si un lote se reintenta,
 * el Worker reconoce lo que ya guardó y no lo duplica.
 */
export function armarLotes(filas: readonly (FilaPreparada & { id: string })[]): Lote[] {
  const lotes: Lote[] = [];
  let actual: Lote = { cuentas: [], subs: [], filas: [] };
  const meter = (l: Lote, f: FilaPreparada & { id: string }): Lote => {
    const cuentas = l.cuentas.includes(f.cuenta) ? l.cuentas : [...l.cuentas, f.cuenta];
    const subs = !f.subcategoria || l.subs.includes(f.subcategoria) ? l.subs : [...l.subs, f.subcategoria];
    const fila: FilaDeLote = [f.id, f.fecha, f.importe, cuentas.indexOf(f.cuenta), f.subcategoria ? subs.indexOf(f.subcategoria) : -1, f.nota, f.divisa];
    return { cuentas, subs, filas: [...l.filas, fila] };
  };
  for (const f of filas) {
    const con = meter(actual, f);
    if (actual.filas.length > 0 && (con.filas.length > LOTE_MAX_FILAS || bytesDe(con) > LOTE_MAX_BYTES)) {
      lotes.push(actual);
      actual = meter({ cuentas: [], subs: [], filas: [] }, f);
    } else actual = con;
  }
  if (actual.filas.length > 0) lotes.push(actual);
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
